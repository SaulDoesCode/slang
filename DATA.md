# Data words

These data words run under `s3 run`, `s3 build` and `s3 native`. The page machine also implements JSON, UTF-8 conversion and a subset of in-memory binary operations. Compression, archive reading and filesystem traversal use the CLI runtime. The Bend target does not implement these commands.

The last argument is a destination name. A successful call sets `ow` and writes the result. A failed call clears `ow` and writes a diagnostic to that same name. Test the flag before another comparison or data word changes it. Wrong argument counts are program errors. Use braces around names that already mean a command.

## Durable staging in Slang

Use [std/flatstage.s](core/std/flatstage.s) for a sequence of small commits between packed checkpoints. Run `s3 run examples/flatsdb-stage.s` in a writable directory with a fresh `room.stage` path. The [example](examples/flatsdb-stage.s) commits a door and lamp, changes the door and deletes the lamp, reopens, packs and reopens again. It prints `2 0 1 open` and `2 2 1 open`. The same one key is visible before and after packing. The second number counts batches covered by the packed root.

```
std/flatstage.s.
{room.stage} flatstageopen
{{door} {locked} flatput} when
{flatstagecommit} when
{flatstageseq >} {flaterror >} if
```

| Word | Behavior |
| --- | --- |
| `path flatstagecreate` | Exclusively create a fresh 24-byte file and start an empty workspace |
| `path flatstageopen` | Verify the checkpoint and replay complete batches into the ordered workspace. Success replaces the current workspace |
| `flatstagecommit` | Append all successful puts and deletes since the last commit as one raw batch. An empty commit does nothing |
| `flatstagerollback` | Discard drafts and replay the last locally accepted bytes. Use open to refresh from disk |
| `flatstagepack` | Build a shared v3 checkpoint and replace the file under an exact old-file comparison. Requires a clean workspace |
| `flatstageseq`, `flatstagepacked` | Latest committed batch number and sequence through which the file is packed |
| `flatstagepending`, `flatstagebytes` | Number of pending operations, including repeated keys, and size in bytes of the local file snapshot |
| `flatstagebacklog` | Bytes in complete committed frames above the packed watermark, including frame headers. Excludes drafts, the checkpoint and any short tail. Reads a counter in constant time |
| `flatstagetail`, `flatstagerepair` | Size of a short trailing frame and explicit guarded removal of that suffix |

Use ordinary `flatput`, `flatdel`, `flatget`, their binary counterparts and the existing ordered scans. Reads in the same workspace see drafts immediately. A new process sees complete batches on open. There is no automatic refresh of an existing reader. Check `ow` after each edit. A failed edit leaves earlier successful operations pending. Use rollback to abandon the whole batch. `flatdbcommit` and `flatdbrollback` reject attached staging sessions. `flatdbimage` describes only the embedded checkpoint, which can lag the log. Keep staged files separate from ordinary page files and direct point writes.

### Incremental replay

Use [flatsdb-replay.s](examples/flatsdb-replay.s) to step through a room save one committed batch at a time. The ordinary `flatstageopen` still validates the entire snapshot before replacing a workspace.

| Word | Effect |
| --- | --- |
| `path count flatstageopenstep` | Read and pin the file, decode its checkpoint and replay up to `count` complete batches |
| `count flatstageadvance` | Resume at the saved byte offset in that snapshot. Succeeds without work when caught up |
| `flatstageremaining` | Return the number of unexamined bytes in the pinned snapshot. A positive count can include a torn final frame |
| `count flatstagerefresh` | Read the attached file again, verify the entire previous prefix and apply up to `count` new batches using the current ordered workspace |

Use a positive unsigned 32-bit batch count. Invalid counts report `invalid-replay-budget`. Check `ow` after each operation. A failed step restores all keys and values visible before that call and leaves its resume offset unchanged. Treat earlier successful steps as historical views. Later frames may still be damaged. A short final frame moves from remaining bytes to `flatstagetail` when examined.

While bytes remain, reads see the last complete version reached. Writes, packing, rollback, repair and refresh return `replay-pending`. Continue with `flatstageadvance` or explicitly open another snapshot. Refresh requires no drafts and no torn tail. If a writer packed or replaced the prefix, refresh reports `stage-replaced` and keeps the old view. Reopen to accept the new checkpoint. Writers appending after a read remain invisible until the next refresh.

The budget limits batches. Opening still reads the full file and decodes the checkpoint. Each step takes [list snapshots](#list-snapshots) for rollback. On the native machine they initially share both columns. Replacing an existing value detaches only the value column. Inserting or deleting a key can detach both. The cost depends on the number of live keys, edits and bytes in each batch. An application needing a short frame time should also limit the size of its writes.

### Recovery and limits

The host compares the **entire** expected file under its sibling lock, writes just the suffix and calls `sync_all` before returning success. Two writers starting from the same bytes cannot both append different next batches through this protocol. Reopen and reconcile after a conflict. A read concurrent with append can observe a complete frame before its writer returns. There is no snapshot isolation between processes. After an I/O or sync error, reopen and check the sequence and values before retrying. A write might already be present.

Opening a short final frame keeps the preceding batches and reports the suffix length without modifying the file. Inspect the file and check for live writers before repair. Until repair, commits and packing fail with `repair-tail`. A damaged complete frame, invalid length checksum, sequence gap or bad checkpoint fails the open. The previous workspace stays available. An interrupted writer can leave a `.pending` sibling. See [binary publication](#byte-strings) before clearing a stale lock. Truncation exactly between frames cannot be detected from the file alone.

- Each batch allows 1…4095 operations and at most 1 MiB including sequence and count. Keys are at most 1000 bytes and values at most 65535 bytes. At most 4095 keys may be live.
- The log plus checkpoint must fit the 16 MiB byte buffer limit. Schedule packing while space remains. A successful raw commit can exceed the smaller packed tree capacity. A failed pack leaves the log in place. Reduce live data before retrying. An oversized pending batch needs rollback and smaller batches.
- This version holds the snapshot in memory and replays through the Slang ordered workspace. It reads the old file for every compare. Use synchronous packing or the background API below. Persistent seek indexes and group commit across callers remain future work.

### FLATSTG1 format

All integers are unsigned and little-endian. After ASCII `FLATSTG1`, each frame contains a u32 payload length, a u32 CRC32 of those four length bytes, a u32 CRC32 of the payload, then the payload. The mandatory first payload is a u32 packed sequence followed by a complete shared v3 image. At sequence zero the image is empty. Each later payload begins with the next consecutive u32 sequence and u32 operation count. Each operation contains a one-byte tag, u16 key and value lengths, then the key and value bytes. Tag 0 puts, including empty values. Tag 1 deletes and requires zero value length. Operations retain call order.

Packing replaces the container as one file. Its outer checksum covers the complete checkpoint. The prior log is no longer available after replacement. The current format detects checkpoint damage and cannot replay from a prior rollback root after such damage. Keep independent backups. See [the two-lane plan](FLATS-LANES.md) for the original format and future retention policy.

### Background packing

[std/flatpack.s](core/std/flatpack.s) includes the staging API. Run `s3 run examples/flatsdb-background.s` with a fresh `workshop.stage` path. The [example](examples/flatsdb-background.s) prints `1 2 1` after the worker finishes. The checkpoint covers batch 1, batch 2 is still in the log and one draft remains. Committing the draft and reopening prints `1 3 2 open pick`.

| Word | Behavior |
| --- | --- |
| `flatpacktick` | Poll an outstanding job, or start one after 300 ms of quiet, 256 queued batches or 1 MiB of queued frames |
| `idleMs batches bytes flatpackstep` | Run one tick using these thresholds. Use unsigned 32-bit integers. Zero idle time requests immediate packing of any backlog. Count and byte limits must be positive. Invalid settings report `invalid-pack-policy` |
| `flatpackstart` | Capture the locally committed bytes and sequence. Start one Slang worker if there are unpacked batches. A second start while active fails with `pack-in-progress` |
| `flatpackbusy` | Return 1 while the job is outstanding, including a result waiting for collection. Otherwise return 0 |
| `flatpackpoll` | Check once. If no reply is ready, leave the job active with `ow` set. A ready result is collected and published immediately |
| `flatpackwait` | Wait for an outstanding reply and publish. With no job, both wait and poll succeed without writing |
| `flatpackcancel` | Discard the job's reply. Computation already in flight can run to completion but has no publication path |

Call `flatpacktick` in the editor loop where a file write is acceptable, including during quiet frames. Each call either polls one job or considers starting one. The owner must keep calling it. The idle clock starts on open, rollback or a successful nonempty commit. Draft edits leave it alone. Under continuous writes either backlog threshold can trigger a pack. These thresholds control when work starts. A job captures the whole committed prefix.

Check `ow` and `flaterror` before reading the busy flag. At shutdown `flatpackwait` finishes an outstanding job and `flatpackcancel` leaves its input in the log. Neither drains later batches or commits drafts. To pack through the latest commit, finish the worker, resolve drafts, then call `flatstagepack`.

Run [flatsdb-schedule.s](examples/flatsdb-schedule.s) with a fresh `editor.stage`. The second save starts packing. The third updates the door while the worker owns a snapshot. After collection, `2 3 33` means the checkpoint covers two of three batches and 33 bytes remain queued. Reopening reads `open lit`.

The worker gets an immutable hex snapshot, with no database path. It replays, packs and builds the checksummed checkpoint header in an isolated workspace. The owner checks the reply tag, magic, size, alignment and sequence before publication. Only the owner publishes. If the path or committed prefix changed, the result is discarded. Otherwise the owner prepends the packed root to the exact bytes appended beyond the frozen prefix, then checks the full old file under the publication lock. A different process that advanced the file can cause `file changed`. Reopen and reconcile edits before starting another job. A successful publication retains the existing foreground keys, cursor, drafts and later committed operations.

The replay and packing cost moves to the worker. Snapshot transfer, prefix verification, suffix copying, replacement and sync still cost foreground time. Polling avoids waiting for a busy worker. Collecting a ready result can still stall a frame on disk I/O. Allow memory for both workspaces, temporary byte strings and the new image. The combined checkpoint and suffix must still fit the 16 MiB limit. Background packing requires the CLI's worker support.

The general thread command `worker wait destination t_read` receives a reply as text without executing it. Use 0 for a poll or 1 for a wait. Success sets `ow` even for an empty reply. Failure clears it with `worker-busy`, `invalid-worker`, `worker-closed` or the worker diagnostic in the destination. Only a busy poll leaves the expected reply outstanding. Existing `>t` still evaluates a reply as source. Reserve the packing worker's channel for the module.

## First match per value

Import [std/flatsearch.s](core/std/flatsearch.s) to search visible values by key prefix. [flatsdb-find.s](examples/flatsdb-find.s) includes a live edit between queries.

```s
std/flatsearch.s.
flatdbshared
{room/vault} {iron door and a brass door} flatput
{room/hall} {door ajar} flatput
{room/} door flatfind >
```

Output is `room/hall 0 room/vault 5`. Each key appears once, paired with its first zero-based byte offset. A query leaves the active range or multi-pattern cursor in place. It sees current edits and returns results in unsigned key order.

| Word | Behavior |
| --- | --- |
| `prefix needle flatfind` | UTF-8 input and keys. Offsets count bytes. A matching key with invalid UTF-8 fails the entire query. |
| `hexPrefix hexNeedle flatfindb` | Binary input and hex keys. Invalid patterns set `flaterror` to `invalid-needle`. |
| `prefix needle flatfindxor` | Search UTF-8 bytes with a constant XOR mask per occurrence. Prefix matching stays exact. |
| `hexPrefix hexNeedle flatfindxorb` | Binary equivalent returning hex keys and byte offsets. |
| `values first end hexNeedle offsets byte_xfind_rows` | Same range and output rules as `byte_find_rows`, allowing a constant XOR mask. |
| `values first end hexNeedle offsets byte_find_rows` | Machine command. Search the half-open list range and replace the destination list with one offset per row, including −1 for misses. Invalid hex or range clears `ow` and preserves the destination. |

An empty prefix selects every key. An empty needle matches every selected value at zero. A successful query with no matches leaves `ow` set and returns no pairs. Use `flatsearch` and `flathit` for overlapping matches or several patterns.

### Batched first matches

Supply a list of 1–64 hex needles. The binary FlatsDB words return triples in key order and then in zero-based pattern order. Each triple contains the hex key, pattern ID and earliest byte offset. Duplicate needles keep separate IDs. Missing matches contribute no triple.

```s
std/flatsearch.s. flatdbshared
61 00fefdfc flatputb
010203 0203 010203 patterns \l
61 patterns flatfindmanyxorb >
```

This prints `61 0 1 61 1 2 61 2 1`. Use `flatfindmanyb` for exact matches. Both words preserve the streaming cursor. For every occurrence in end-position order, use `flatsearchb` and `flathitb`.

The machine words `values first end patterns offsets byte_find_many_rows` and `byte_xfind_many_rows` produce one flat list of offsets in row order, with one column per pattern. A miss is -1. Empty needles match at zero. The limits are 64 KiB of decoded pattern bytes in total and 1,048,576 output slots. Invalid input clears `ow` and preserves the destination, even if it aliases an input. The FlatsDB wrappers report `invalid-batch`.

Each native machine keeps the two most recent prepared Aho–Corasick tries shared across workers. It keeps a third when all three together use at most 2 MiB of estimated heap storage. This threshold applies only to the extra entry. The ordered hex strings and exact or XOR mode form the key. A hit promotes that entry. Eviction removes the least recently used entry. Invalid patterns leave the cache intact. Each call reads current rows and starts with fresh hit bits and offsets, so edits are visible immediately. XOR mode searches adjacent byte differences. Worker scheduling follows the single-pattern policy. The browser uses serial searches with identical output. Compare `S3_SEARCH_THREADS=1` and `8` with `cargo test --release -p s3-core --lib time_batch_search -- --ignored --nocapture`.

Run `S3_SEARCH_THREADS=1 cargo test --release -p s3-core --lib batch -- --include-ignored --nocapture --test-threads=1`. Rotate 64 distinct 32-byte patterns through original, reversed and shifted order. The miss workload uses 63 short rows and one 4 KiB row. The dense workload uses eight 2 KiB rows containing all patterns. Every result is checked against a fresh search.

Median microseconds per machine search over 31 calls after two warmups on one host. These timings exclude database access. The dense XOR workload spent most of its time scanning even with preparation cached.

| Workload | Fresh preparation | Three rotating keys |
| --- | ---: | ---: |
| Exact misses | 34.1 | 10.9 |
| XOR misses | 35.5 | 11.6 |
| Exact dense | 105.0 | 58.4 |
| XOR dense | 108.5 | 102.5 |

Each node stores its incoming byte, first child and next sibling. A direct root table resolves fallback transitions. With 64 patterns of 256 bytes and 16,375 nodes, estimated retained storage per set fell from 1,737,144 to 430,136 bytes. The estimate includes vector capacities and string buffers, excludes allocator overhead and temporary queues, and measures a single trie. Median failure-link construction took 164.6 µs for random patterns and 91.0 µs for a shared 240-byte suffix. This measures the prepared batch implementation separately from the streaming pattern words and route cache.

The mixed XOR benchmark rotates 64-pattern sets of lengths 128, 256 and a third variable width. Each search checks every first offset in a masked concatenation. Prepared tries now release slack exceeding 25% of their live node count. At width 520, the three-set estimate fell from 2,290,856 to 1,515,032 bytes. All three fit again and the median of 33 searches fell from 365.7 to 48.8 microseconds on the test host. Width 1024 still retained two sets. Width 500 already fit and varied from 46.0 to 83.8 microseconds across runs. Use the batch command above to repeat the comparison.

### Reusable offset matrices

Use a matrix for dense results or repeated access to specific cells. A successful capture keeps one offset per pattern per selected key, including misses. A capture reads the current workspace. Later edits leave that snapshot intact. Capture again to refresh it. A failed capture leaves the previous matrix available.

```slang
std/flatsearch.s. flatdbshared
61 00fefdfc flatputb
010203 0203 010203 patterns l
61 patterns flatmatrixxorb
flatrows flatcolumns >
0 flatrowkey 0 1 flatoffset >
flatmatrixclear
```

The example prints `1 3` and `61 2`. Use `flatmatrixb` for exact matches. Rows follow key order, columns follow the original pattern order and both start at zero. A miss returns -1 with true status. Invalid indices return `outside-matrix` with false status. `flatmatrixclear` releases the saved keys and offsets. The matrix is separate from the streaming cursor and triple results.

The [component benchmark](core/src/data.rs) uses 64 exact patterns drawn from one 1 MiB row. Run `cargo test --release -p s3-core --lib time_batch_components -- --ignored --nocapture`. The probes run separately, so their times do not add up to the query time. Decoding includes a byte sum to keep the loop observable. The walk starts from decoded bytes and stops when all patterns have appeared.

| Median ms over 15 trials | Validation | Decode and sum | Decoded walk | Cached query |
|---|---:|---:|---:|---:|
| Hits spread across the row | 0.1312 | 1.5437 | 5.5191 | 7.2111 |
| All hits in the first 2 KiB | 0.0966 | 2.3013 | 0.0062 | 0.1341 |

The [Slang CLI benchmark](tools/bench_flats_matrix.py) measures preparing results for 32 keys and 16 patterns. On a local release build, materializing 512 triples took 9.3 ms per query and capturing the matrix took about 0.1 ms. With no hits the respective times were 0.5 and 0.1 ms. These are medians of nine groups of ten calls with a millisecond clock. The matrix avoids constructing a line of triples. Reading every matrix cell individually is additional work.

## Multi-pattern search

[std/flatsearch.s](core/std/flatsearch.s) implements an Aho–Corasick trie and failure links in Slang. It works with ordered workspace values, including current staged edits. Run `s3 run examples/flatsdb-search.s` for [a complete query](examples/flatsdb-search.s).

```
std/flatsearch.s.
flatdbshared
{room/a} {ababa} flatput
{aba} flatpattern
{ba} flatpattern
{room/} flatsearch
{flathit offset@ pattern@ key@} {{~key~} {~pattern~} {~offset~} >} while
```

| Word | Behavior |
| --- | --- |
| `flatsearchnew` | Clear the pattern set and stop a search. Import starts with an empty set |
| `text flatpattern`, `hex flatpatternb` | Append a literal UTF-8 or binary pattern. IDs start at zero. Empty patterns consume an ID and emit no hits. Duplicates have distinct IDs |
| `prefix flatsearch`, `hexPrefix flatsearchb` | Build links if needed and start at the first matching key. Use `{}` for all keys |
| `flathit`, `flathitb` | Return key, pattern ID and zero-based byte offset. The binary word returns the key as hex. Test `ow` before using the triple |

Hits are ordered by unsigned key bytes, then by increasing end offset. At a shared end the longest match comes first, with duplicate IDs in registration order. Matches can overlap. The [byte walker](#sparse-byte-loops) resumes after each hit and resets at each value. UTF-8 offsets count bytes. Use `flathitb` for non-UTF-8 keys.

The search shares the workspace's range cursor. A new range replaces a search, and vice versa. Editing the workspace or changing patterns invalidates a search. Exhaustion clears `ow`, returns `{} 0 0` and sets `flaterror` to `end`. A later call needs a new search. The cursor streams hits without collecting every result. Reuse the pattern set for multiple prefixes. Slang builds the failure links, reuses the breadth-first queue as the transition target list and computes the first output state for each node. The compiled byte loop returns to Slang only at a stop or the end of a value. Slang emits duplicate and suffix matches before resuming. The borrow encoder still uses `findxor`.

Insertion caches the previous nonempty pattern and one node ID per depth, using extra space proportional to the longest pattern. A bytewise prefix comparison resumes at the deepest shared node. Insertion follows existing edges until the first miss, then appends the entire fresh suffix without further edge searches. Prefixes and duplicates can end on existing nodes. No sorting is needed, so registration IDs stay stable. `flatsearchnew` clears the cache.

Benchmark with `python3 tools/bench_flats_patterns.py target/release/s3 --runs 9 --scans 6` and repeat with `--shared 25`. The second workload has 25 common bytes before the XOR difference transform and 24 after it. Each run checks candidate offsets and IDs against direct byte searches, timing registration, failure links and repeated scans separately.

## Multi-page FlatsDB in Slang

See [the staging and search recovery plan](FLATS-LANES.md) for the archived fast write path and multi-pattern queries. The current APIs below operate on workspaces and committed files.

Import [std/flatsdb.s](core/std/flatsdb.s) to use the multi-page store. It includes [std/flats.s](core/std/flats.s) and its ordered text and binary operations. Run `s3 run examples/flatsdb.s` for a complete example with overflow, rollback and a cursor. To start a new disk file, use a fresh path.

```s
std/flatsdb.s.
flatdbnew
{loot/coin} {gold} flatput
{loot/ring} {silver} flatput
{vault.flats} flatdbcreate
{flaterror >} unless
```

To update it in a later process, check each operation before continuing.

```s
std/flatsdb.s.
{vault.flats} flatdbopen
{{loot/coin} {spent} flatput {flatdbcommit} when} when
{flaterror >} unless
```

| Word | Behavior |
|---|---|
| `flatdbnew` | Reset the current workspace and start a detached tree at transaction zero |
| `path flatdbcreate` | Commit to a new file exclusively and attach to it |
| `path flatdbopen` | Validate and attach to the newest complete supported snapshot |
| `flatdbcommit` | Checkpoint the working set. Attached commits require the file to match the last read or write |
| `flatdbrollback` | Restore the last checkpoint, discarding uncommitted edits |
| `flatdbwritten`, `flatdbreused` | Disk blocks written and pages reused by the last successful commit. Earlier formats count reused leaves only. Detached commits write zero disk blocks |
| `flatdbtxn` | Return the selected transaction number |
| `flatdbimage`, `hex flatdbload` | Export the last committed image, or validate and import a detached one |
| `start stop flatrange`, `flatnext` | Open a cursor from start inclusive to stop exclusive, then return a key and value per call |
| `flatrangeb`, `flatnextb` | Use hex keys and values for a binary cursor |

A cursor spans leaf boundaries. A successful edit invalidates it. Each call to `flatnext` returns two values. At exhaustion both are empty and `ow` clears with `flaterror` equal to `end`. Cursors also work on the single-leaf store.

### Group values by size and share byte ranges

Use `flatdbpacked` to start an empty workspace with sharing enabled. To keep existing records, call `flatdbpack` in a multi-page workspace before committing. Reopening a snapshot with an arena enables packing automatically. A snapshot with only short literals has no arena, so call `flatdbpack` again after reopening it if you want to pack future values.

```s
std/flatsdb.s.
flatdbpacked
{drum/a} asbytes aabb 8200 padbytes flatputb
{drum/b} asbytes aabb 8200 padbytes flatputb
{silence} asbytes {} 300 padbytes flatputb
flatdbcommit
flatdbsaved >
```

This prints `8500`. The second sample reuses the first sample, and the silence reuses 300 zero bytes inside it. [The longer example](examples/flatsdb-packed.s) deletes the first key and commits again. The other records retain their bytes. `flatdbsaved` reports payload bytes reused in the selected checkpoint. File size also includes metadata, indexes, the previous generation and page padding.

| Value length in bytes | Placement |
|---|---|
| 4,080–65,535 | First pass through the shared arena |
| 1,000–4,079 | Second pass |
| 256–999 | Third pass |
| 0–255 | Inline literal in the key leaf |

The passes preserve key order within each size class. Slang searches earlier data for the complete value first, even across chunk boundaries. On a miss, values of at least 2,048 bytes can borrow several 1,024-byte blocks from earlier records. A 521-slot CRC-32 index points into previously appended data. Slang verifies the bytes before reuse, so a collision can only cost space. Adjacent ranges coalesce except at the transition from borrowed bytes to newly appended bytes. This keeps partial reuse distinguishable from older single-segment snapshots. A tag-1 record can hold up to 64 segments. [The segment example](examples/flatsdb-segments.s) rearranges three blocks and saves all 3,072 bytes of the second value.

The ARENA tree maps chunk numbers to kind-5 pages with 4,080 usable bytes. The REFS tree counts how many segments touch each chunk. Commit reconstructs both trees from live records, reclaiming unreferenced ranges in the new generation. The two directory trees consume two pages, so small workloads can be cheaper in the default literal mode. Searching the accumulated arena for each orientation can be expensive for many unique values.

In the CLI interpreter, equal immutable key and value strings can also share a reference in memory. List writes use a lazy 128-slot weak cache for owned strings from 32 through 2,048 bytes, comparing the full strings on a hash hit. A collision only evicts a reuse opportunity. The earlier on-disk profiles pool values. [FLATSDBX version 3](#shared-pages-and-key-borrows) also pools leaf keys.

### Transformed borrows

`flatdbpacked` automatically looks for forward, reversed, inverted and reversed-inverted copies. Inversion flips all eight bits of each byte. Reversal changes byte order. The writer stores the original range and the recovered v11 orientation flags. Reads apply each transform to its own segment before concatenation. Both whole values and indexed 1,024-byte blocks can borrow this way.

Start a fresh workspace with `flatdbxor` for arbitrary constant masks. This selects the experimental **FLATSDBX version 1** format. Use a separate path. Earlier Slang builds and the archived engine cannot read it. A commit never upgrades an existing v11 workspace automatically. FLATSDBX uses segment flags 08 and 09 followed by a single mask byte from 1 to 254 for forward and reversed borrows respectively. Masks 0 and 255 use the existing flags.

```
std/flatsdb.s.
flatdbxor
01ab2345ff01 4097 padbytes sample@
01 {~sample~} flatputb
02 {~sample~} 298 viewbytes flatputb
flatdbcommit flatdbsaved >
```

Mode 298 reverses the sample and XORs every byte with 42. The second record reuses all 4,097 bytes. [The full example](examples/flatsdb-views.s) stores five transformed copies and checks a read after reload. To find a constant mask, `findxor` searches the XOR differences between consecutive bytes. A match fixes the mask from the first byte pair. The block index in this profile normalizes each block by its first byte and verifies candidates byte for byte.

### Borrowing from expanded squares

`flatdbsquare` selects FLATSDBX version 2. For each source byte, `squarebytes` emits the full 16-bit square in little-endian order. For example, `10ff squarebytes` yields `000101fe`. The writer searches this expanded stream after checking ordinary views. A match can begin on the high byte of one product, cross any number of products or pages, and end on the low byte of another. The output can be reversed and XORed with any byte, including 255 for inversion.

```
std/flatsdb.s.
flatdbsquare
0102117f80feff 300 padbytes original@
01 {~original~} flatputb
{~original~} squarebytes expanded@
02 {~expanded~} flatputb
03 {~expanded~} 1 513 bytepart 298 viewbytes flatputb
flatdbcommit flatdbsaved >
```

[This example](examples/flatsdb-square.s) reuses 1,113 bytes from a 300-byte source. The writer caches the expanded stream in memory. Only source bytes and segment descriptors go to disk. Segment flags 0a and 0b indicate forward and reversed square ranges. Each carries a one-byte XOR mask. Offsets and lengths count expanded bytes. Reference counts cover the physical source pages. The reader expands just the covering span, trims the requested slice, then applies reversal and XOR.

This profile visits values of 256 bytes and up in unsigned key order so a short source can supply a longer value. Put the intended source under an earlier key. The original packed and XOR profiles retain descending size passes. Whole values get first choice. On a miss for a value of at least 2,048 bytes, individual 1,024-byte blocks and tails of at least 256 bytes can borrow squared ranges. The extra searches and up to two temporary bytes per arena byte favor workloads with transformed repetitions.

### Shared pages and key borrows

Start a fresh file with `flatdbshared` to use FLATSDBX version 3. This profile supports two kinds of sharing.

- Transactions share unchanged pages. Branches use stable logical child numbers. Each transaction has a map from logical pages to physical copies and their CRCs. A leaf can move without changing any parent.
- Keys and values share arena bytes. The writer visits records in unsigned key order, key first and then value. Either can borrow a range already in the arena. A descriptor refers directly to the source bytes. Deleting an earlier record and committing repacks the surviving data.

```
std/flatsdb.s.
flatdbshared
0102fe77 120 padbytes first@
901112 200 padbytes second@
{~first~} {~second~} flatputb
{~second~} {~first~} cubebytes 2 325 bytepart 298 viewbytes flatputb
flatdbcommit flatdbsaved >
```

[This example](examples/flatsdb-shared.s) saves 525 payload bytes. The second key reuses 200 bytes from the first value. The second value borrows 325 bytes from the cubed first key, starting on the third byte of the first cube. It reverses that slice and XORs it with 42. Savings count logical payload bytes, excluding document structure, page padding and space reserved for rollback.

Keys of at least 32 bytes use arena descriptors in the leaf. Branch separators retain their original bytes. If any key reaches that threshold, the writer also pools values of at least 32 bytes. With only short keys it keeps values through 999 bytes inline. This makes same-width direct edits available to ordinary short-key records. Adding or removing the last long key can change placement throughout the tree. Small stores can use less disk space in the literal profile.

The writer checks ordinary and squared views before cubes. Each cube produces three little-endian bytes, and a slice can start at any byte. Flags 0c and 0d encode cubed forward and reversed ranges with a one-byte XOR mask. Reads expand just the covering source span. Full encoding caches the square and cube streams as needed and can spend substantial time searching unique data. The general `powerbytes` word supports powers 1 through 8. Automatic database searches stop at cubes.

Metadata occupies blocks 0 and 1, and the two commit maps occupy blocks 2 and 3. Logical page 2 uses physical block 4 or 5, page 4 uses 6 or 7, and so on. The writer only overwrites a copy unreferenced by the active transaction. Both generations can depend on the same physical block, so corruption of a shared block can affect both. Keep independent backups. The 64-page limit still applies.

### Direct point reads

Import [std/flatread.s](core/std/flatread.s) in the CLI. Use `{music.db} {sample} flatpeek` for UTF-8 text or `{music.db} 02 flatpeekb` for a hex key and hex result. Check `ow` and `flaterror` to distinguish a missing key from an empty value. `flatpeektxn` reports the selected transaction. `flatpeekreads` counts 4 KiB reads including metadata.

Both words read committed data without changing the active workspace or its unsaved edits. They read two metadata slots, the commit list, one path through the key tree and any required overflow or arena pages. A final metadata check detects replacement of the selected generation. Each visited data page must match its CRC and its entry in the commit list. The reader caches one arena page and assembles the requested value in memory. A three-branch-level tree with 44 records took eight reads for an inline value.

A damaged page on the selected path fails the lookup. Damage elsewhere can go unnoticed. Use `flatdbopen` for complete verification and recovery of an earlier generation. Point reads share the writer's page numbering constraints and do not provide a snapshot across multiple calls.

### Direct point writes

[std/flatwrite.s](core/std/flatwrite.s) includes direct reads. Use `path key value expectedTransaction flatpoke` for text or `flatpokeb` for hex keys and values. Check `ow` before using `flatpoketxn` and `flatpokewritten` for the new transaction number and block count.

```
std/flatwrite.s.
flatdbnew
{door} {gold} flatput
{room.db} flatdbcreate
{room.db} {door} {wood} 1 flatpoke
flatpoketxn flatpokewritten >
```

With `flatdbshared`, a same-width replacement of an inline value reads its verified tree path, copies the leaf into its other physical slot and publishes the new map and metadata. Pooled keys are supported. Use `flatupdate` or a workspace commit to change a pooled value. `flatpokeshared` counts the other data pages retained by a successful direct update. In the [40-record test](core/tests/data.rs), the lookup used six page reads, and the update changed three blocks and shared ten pages. The read count covers the lookup. It excludes the host's guard and block comparisons.

`flatpoke` also accepts existing keys in default all-inline v11 trees. Stale transaction numbers, missing keys, width changes and unsupported layouts fail before publication. It leaves any open workspace untouched. Reopen that workspace to see the committed change. A later commit from an older attached workspace fails its usual file comparison.

For v11, Slang verifies the active pages and records a copy plan with edits for the value, branch pointers and checksums. The host checks both metadata pages under the publication lock, copies blocks through two block buffers, skips equal destinations and syncs before the final metadata write. It can append one block when switching generations. The plan grows with the page and pointer counts. This avoids assembling complete file images, but still scans the active generation. Use workspace commits for structural edits and complete semantic validation.

#### Resizing a shared value

Use `path key value expectedTransaction flatupdate` for text or `flatupdateb` for hex. Both replace an existing key in a v3 file, check the transaction and set the same status and counters as `flatpoke`. This example uses a fresh path.

```
std/flatwrite.s.
flatdbshared
{door} {gold} flatput
{room.db} flatdbcreate
{room.db} {door} {oak planks} 1 flatupdate
{flatpoketxn flatpokewritten >} {flaterror >} if
```

This prints `2 3`. The writer selects a path according to the existing layout.

- An inline value of unchanged width takes the direct path even with a pooled key.
- With an empty arena, a replacement under 1,000 bytes that fits the leaf rewrites the leaf, map and metadata. Verification preserves the recorded leaf boundaries, so shrinking a value can leave free space without moving the next leaf's keys.
- Splits, pooled replacements and other structural changes read and verify the full checkpoint. Slang rebuilds the tree, arena and reference counts from the logical records, preserving any remaining borrowers. Equal-length images use guarded block patches. A size change publishes the full replacement and counts every block written.

`flatpeekreads` measures only the initial lookup. `flatpokeshared` counts reused logical data pages. A direct update leaves the open workspace at its old checkpoint, including unsaved edits. Reopen to load the new version.

### Gematria ranges

Import [std/flatgem.s](core/std/flatgem.s) to query values in the current workspace, including uncommitted edits.

```
std/flatgem.s.
flatdbnew
{ring} {Ab} flatput
{door} {C!} flatput
{coin} {ba} flatput
os 3 3 flatgem >
```

This prints `3 door 3 coin 3 ring`. Both bounds are inclusive. Results contain alternating scores and keys, ordered by score, measured length and unsigned key bytes. Use `flatgemb` for hex keys when a key may contain invalid UTF-8. See [the rollback example](examples/flatsdb-gem.s).

| Measure | Contribution per byte | Length |
|---|---|---|
| `os`, `ordinal` | ASCII letters A through Z count 1 through 26, ignoring case | Letters |
| `rs`, `reverse` | ASCII letters A through Z count 26 through 1, ignoring case | Letters |
| `bs`, `bytesum` | Byte plus one | Bytes |
| `ibs`, `inverse` | 256 minus byte | Bytes |

The first query builds a stable sorted index in memory. Two binary searches locate subsequent ranges. Changing measures replaces the index. Edits, rollback and loading a workspace invalidate it. The index adds no pages to the file.

### Saving a gematria index

`{room-1.os} os flatgemsave` writes one sorted measure to a new file alongside a committed workspace. After reopening the same checkpoint, `{room-1.os} flatgemload` restores the index without scoring or sorting the values. `flatgemcached` returns 0 for no index, 1 for ordinal, 2 for reverse, 3 for byte sum or 4 for inverse. Use a new path per checkpoint and measure. Neither operation accepts uncommitted edits.

The file uses a 20-byte header and eight bytes per row for the row number, measured length and score. The loader checks the file CRC, snapshot CRC, transaction, row count, unique row IDs, score bounds and ordering. It requires a trusted index file. CRCs detect accidental changes and cannot authenticate scores. A normal query can rebuild the index after a failed load. The sidecar does not update automatically.

### File format and limits

The Slang writer packs the KEYS table into kind-10 leaves and as many kind-11 branch levels as needed. It first tries a single compressed parent. If that overflows, it groups up to four children per branch, keeps at least two children in each group and repeats at the next level. It splits on a conservative byte budget before prefix compression. The first key of each right child becomes a separator. The validated index routes equality to the right. Edits use the sorted working lists until the next commit rebuilds the index. Literal records use tag zero. In the default layout, records above 1,000 bytes including the tag use linked kind-4 pages with 4,072 data bytes each.

Same-width replacements in an all-inline default tree reuse clean leaf images and rebuild branch pages. Insertions, deletions, width changes, packed values and overflow use the full encoder. Workspace commits still assemble complete images in memory. See [direct point writes](#direct-point-writes) for the limited streaming path.

For an unchanged file length, Slang compares the previous file with the on-disk bytes under the writer lock, patches changed blocks in the inactive generation and syncs them before publishing its metadata. Creation and length changes use whole-file publication. In the [40-record regression](core/tests/data.rs), after both generations were populated, replacing one 950-byte value reused nine of ten leaves. The commit wrote three of 26 blocks (12 KiB out of 104 KiB). These counts measure application writes. Verification still reads the whole file.

Earlier layouts use alternating page IDs and separate kind-1 metadata slots. A kind-8 commit list records page IDs and CRCs. On open Slang reconstructs candidate pages and checks the complete image of each candidate generation byte for byte. It tries the previous generation if the latest is damaged. Check `flatdbtxn` on open if you expect a particular generation. Corruption of both generations fails without replacing the working set. File publication has the filesystem limitations described under [Byte strings](#byte-strings).

Use dedicated files created by this module. The reader supports its own bounded layouts of FLATSDB2 version 11 and FLATSDBX versions 1 through 3. It cannot import arbitrary recovered files with other segment layouts, other tables, different page allocation or front coding. Avoid concurrent use with other engines. A snapshot accepts up to 4,095 entries, 1,000 bytes per key, 65,535 bytes per value and 64 tree, arena and overflow pages combined. Packing accepts at most 4 MiB of logical pooled bytes and 248,880 unique arena bytes, subject to the combined page budget. Exceeding these limits leaves the previous checkpoint and current edits intact. The browser can use detached snapshots. Disk operations require the CLI.

## A FlatsDB leaf in Slang

Run `s3 run examples/flats.s` for a reversible edit. To persist the current contents on a filesystem that supports hard links, start with a fresh path.

```s
std/flats.s.
{loot/coin} {gold} flatput
{loot/ring} {silver} flatput
{loot.leaf} flatcreate
{{loot/coin} {spent} flatput flatcommit} when
{flaterror >} unless
```

A later process can read the committed data with `std/flats.s. {loot.leaf} flatopen {{loot/} flatkeys >} when`. Test `ow` immediately after each operation you depend on. `flaterror` returns the last diagnostic.

| Slang line | Effect |
|---|---|
| `flatnew`, `flatcount` | Reset to an empty detached workspace, or return its entry count |
| `key value flatput`, `key flatdel` | Insert or replace, or remove an existing entry |
| `key flatget` | Return the value. A missing key returns empty text with `ow` clear. A stored empty value sets `ow` |
| `prefix flatkeys` | Return matching keys in unsigned byte order. Use `{}` for all keys |
| `flatpage`, `hex flatload` | Export a sealed page or validate and load a detached checkpoint |
| `path flatcreate`, `path flatopen` | Exclusively create a file from the working page or load an existing page and attach to it |
| `flatcommit`, `flatrollback` | Checkpoint current changes or restore the previous checkpoint. Attached commits compare the file against the last checkpoint |

Use `flatputb`, `flatgetb`, `flatdelb` and `flatkeysb` with hex byte strings for arbitrary keys and values. Text reads reject invalid UTF-8. Each machine has one active workspace. A successful open, load or reset replaces it. A failed load leaves it intact. A failed commit keeps the working edits available for correction or rollback.

[flats.s](core/std/flats.s) implements the ordered index, lower-bound search, record encoding, validation and transaction state. The disk file holds **one 4,096-byte FLATSDB2 v11 kind-10 leaf**. It contains a CRC-32, a shared prefix of up to 255 bytes, little-endian slot offsets and inline records. Keys and values each have a 1,000-byte limit. The total must fit when sealed. Use a dedicated leaf file. Whole database files, branch pages, overflow values and the separate JSON snapshot format are unsupported. The browser supports detached pages. Use the CLI for disk operations. Strict native compilation of this module remains open.

## Exact word cubes

[std/integers.s](core/std/integers.s) treats a little-endian byte string as a single unsigned integer with `hex cubeint`. Use `hex width cubewords` for consecutive integers of a fixed width in bytes. Each result occupies exactly three times the input width, including high zero bytes. For example, `0101 cubeint` cubes 257 and yields `010303010000`. Cubing the two bytes separately with `0101 cubebytes` yields `010000010000`.

Widths run from 1 to 64 bytes, with at most 4,096 input bytes per batch. Invalid hex, partial words and out-of-range widths clear `ow` and return `integer-width-error`. Slang multiplies byte limbs and propagates carries without rounding a wide operand to a single numeric cell. [Try the example](examples/word-cubes.s). The database currently searches byte-wise cubes only.

## List snapshots

`source destination lcopy` replaces the destination list with a snapshot. Later edits through either name are independent. Copying a missing list clears the destination. Copying onto the same name preserves the list. The command leaves `ow` unchanged.

The Rust machine shares packed numeric and mixed list storage until a write. The first write to a shared list copies the entries, retaining shared immutable strings. The browser copies the array on snapshot. These choices have the same visible list semantics. The [standalone example](examples/standalone-snapshot.s) shows a snapshot that disappears during compilation.

## Sparse byte loops

[byte-walk.s](examples/byte-walk.s) recognizes overlapping occurrences of `aba` in `ababa`. The two calls stop at byte positions 3 and 5. [byte-stream.s](examples/byte-stream.s) repeats until the offset stops advancing and supports [freestanding compilation](BACKENDS.md#freestanding-byte-scans). [byte-count.s](examples/byte-count.s) counts only selected stops and supports [native arithmetic on the result](BACKENDS.md#counting-matches-in-native-code). [byte-score.s](examples/byte-score.s) adds an independent signed score in the same scan. Use the escaped form for a fixed command even when a program replaces ordinary words.

```
hex offset state labels bases targets fallback stops posDest stateDest \byte_walk
```

The five table arguments name lists. State zero is the restart state. Labels, bases, fallback and stops have one entry per state. Positions, states, bases and stop flags use unsigned 32-bit integers. Supply two different numeric destination names.

1. Read the next byte from the zero-based offset. Each labels entry holds up to 256 bytes as hex. The first matching byte chooses a slot in that row.
2. On a match, add the slot to the row's base and read the next state from targets at that index. On a miss outside state zero, follow the fallback and retry the same byte. A miss at zero stays at zero.
3. Consume the byte. If the new state's stop flag is nonzero or input has ended, write the next offset and current state and set `ow`. A call at the end returns its input position and state. A stop on entry does not block resumption.

Invalid hex, invalid offsets, an out-of-range transition, or a fallback cycle on the current byte clears `ow` and leaves both destinations unchanged. The walker validates the full input and checks table entries as it uses them. It can leave unused rows unchecked. On the native machine a scan indexes the restart row on first use and shares the validation of eligible immutable buffers across calls.

## Archives and books

Load `std/archive.s.` or `std/all.s.` to combine the formats. Each module also loads independently. All builders use the hex byte strings from [std/bytes.s](#byte-strings), so an in-memory result can feed another format. The [book example](examples/book.s) creates a two-chapter EPUB and adds it to a gzipped tarball with a reading note.

```
std/archive.s.
{urn:example:field-guide} {en} {Field Guide} {M. Reed} epubnew
{At the shore} {Look for tracks above the tide line.} epubchapter
epubbytes {book@} {epuberror > 1 <--} if
tarnew {guide.epub} {~book~} taradd
{field-guide.tar.gz} tgzsave {tarcount >} {tarerror > 1 <--} if
```

The writers create files exclusively. A builder keeps its first error until reset. Check `ow` after a write and read the corresponding error word for diagnostics. Builders hold data in memory and the byte operations have a 16 MiB limit. Run `python3 tools/check_archives.py` after a release build to check the generated files with independent Python readers.

### Reading archives

```
std/all.s.
{guide.epub} archivefile {>} {> 1 <--} if
{guide.epub} {META-INF/container.xml} readmember {astext >} {> 1 <--} if
```

| Input and word | Result |
|---|---|
| `hex inflatebytes` | Raw DEFLATE to bytes, including stored, fixed and dynamic blocks |
| `hex gunzip` or `path gunzipfile` | Concatenated gzip members to bytes, checking CRC and length per member |
| `hex archiveinfo` or `path archivefile` | JSON with `format` and an ordered `entries` array |
| `hex name archiveget` or `path name readmember` | Named file as hex, including empty files |

Each entry has a UTF-8 `name`, a `directory` flag, byte counts `size` and `packed`, and a `method` of `store` or `deflate`. For tar.gz these counts describe the inner tar. A failed operation clears `ow` and returns a diagnostic. Inspection and lookup verify the whole archive on each call. They never write member paths to disk. The hex-input readers keep the 16 MiB limit. File readers open the binary source directly. `archivefile`, `readmember` and `gunzipfile` allow 64 MiB each for input and cumulative expansion. To set another budget, pass the byte count last. For `archivefile` and `readmember`, the ZIP budget covers all members, even when looking up a single file. The gzip budget spans all concatenated members.

[File lookup](core/std/archive.s) walks classic ZIP, ustar and gzip-compressed tar files in Slang. Directory names retain a trailing slash in the cursor. The manifest removes it and sets `directory` to true. Looking up a directory returns a miss. It drains skipped ZIP members through the same decoder, checks each CRC, and withholds the requested bytes until the final entry passes. For tar, it checks header sums, conflicting paths, padding and all trailing blocks. Tar has no payload CRC. Inspection keeps metadata and lookup retains only the selected file's windows. A complete returned member still occupies memory as hex.

For tar.gz, a forward cursor joins gzip windows across member boundaries. It consumes the entire zero tail and verifies every trailer. The extended host reader handles local PAX headers over 65,535 bytes, wider budgets, some ZIP layouts outside the cursor profile and calls made with a live cursor. A failed payload check ends the operation. Run `STRICT=1 python3 tools/check_archive_lookup.py` to compare the public words with Python fixtures and check corruption after a selected file in the interpreter and strict native programs.

```
std/archive.s.
{photos.zip} 268435456 archivefilelimit >
{photos.zip} {cover.jpg} 268435456 readmemberlimit {crc32 >} {> 1 <--} if
{render.raw.gz} 268435456 gunzipfilelimit {bytelen >} {> 1 <--} if
```

These calls operate in memory. Allow room for the input, expanded bytes and two hex characters per returned byte. Use `bytelen`, `crc32` or `bytepart` directly on larger results. A slice can begin beyond 16 MiB and returns at most 16 MiB per call. The general byte writers and `readbytes` retain their original limits. Run `python3 tools/check_large_archives.py` to exercise large files and boundary errors. Run `python3 tools/check_native_archives.py` to compare ZIP and gzip writer round trips under strict native compilation and the interpreter.

Supported formats include single-disk ZIP with stored or DEFLATE entries and data descriptors, regular tar files and directories with ustar prefixes or common local pax path and timestamp records, and gzip-compressed tar. ZIP64, encryption, links and special files are outside this subset. Absolute paths, dot components, duplicate names and file/directory conflicts fail validation. Tar checksums cover headers only. Run `python3 tools/check_readers.py` after a release build for cross-format checks.

### Reading ZIP members in windows

```slang
std/zip.s.
{bundle.zip} zipopen {>} {> 1 <--} if
{assets/terrain.raw} zipseek {>} {> 1 <--} if
zipsize >
16777216 4096 zippart {>} {> 1 <--} if
```

The Slang index uses exact file reads. It locates the end of a classic ZIP with 32 one-byte probes, checks the directory against the local headers and retains member metadata. Keep the file unchanged during use. The writer can remain active.

| Word | Result |
|---|---|
| `path zipopen` | First UTF-8 name, or empty for an empty archive |
| `zipnext` | Next name, or empty at the end |
| `name zipseek` | Select by exact name. A miss clears the selection |
| `zipsize` | Current uncompressed length |
| `offset count zippart` | Exact hex slice of a stored member. A zero count reads nothing |
| `zipread` | Read the selected stored or DEFLATE member and verify its length and CRC. The default expansion limit is 64 MiB |
| `bytes zipreadlimit` | Read the selected member with an explicit expansion limit |

A failure returns a diagnostic with false status. Range reads check boundaries. They cannot verify the whole payload CRC. Use `archivefile` for whole-archive validation. Each `zippart` slice is limited to 16 MiB. The whole-member words assemble verified windows and can exceed that size. File offsets can exceed that limit. The index accepts single-disk files below 4,294,967,295 bytes with regular files and explicit directories in ascending local record order, and optional UTF-8 and data descriptor flags. For a ZIP created on a nonseekable stream, the cursor checks the CRC and both lengths following the payload against the central record, with or without the descriptor signature. ZIP64 and encrypted records are unsupported. The directory and cumulative pairwise name comparison budgets are each 16 MiB. The [cursor checks](tools/check_zip_cursor.py) exercise a 20 MiB stored file, compressed data, comments, unsafe paths, conflicts, checksums and corrupted headers.

### Reading a tar file in windows

Use the [Slang cursor](core/std/tar.s) for uncompressed POSIX ustar archives of regular files and directories. The cursor accepts a local PAX header up to 65,535 bytes. Its UTF-8 `path` applies to exactly one member. It also accepts user, group and timestamp metadata. It reads one 512-byte header at a time and skips payloads by seeking. Keep the source file unchanged while reading. The cursor stores a path and offsets, and each read reopens that path.

```slang
std/tar.s.
{bundle.tar} taropen {>} {> 1 <--} if
tarsize >
0 tarsize 4096 min tarpart {>} {> 1 <--} if
tarnext {>} {> 1 <--} if
```

`taropen` selects the first member. `tarnext` advances one member. Both return its UTF-8 name, an empty string with true status at the two zero end blocks, or a diagnostic with false status. `tarsize` reports the current length in bytes. `offset count tarpart` returns exactly that range as hex. The starting offset is an unsigned 32-bit integer relative to the payload. A zero count returns empty data. A single read can return at most 16 MiB.

The cursor checks the header checksum, octal size, type and path of each visited member. It preserves repeated names in order. It does not check later headers, cross-entry name conflicts or skipped payloads. Use `archivefile` for whole-archive validation. The cursor and writer have independent state. Run [the range tests](tools/check_tar_cursor.py) with an 80 MiB sparse fixture.

### Paths and recursive search

```
std/path.s.
{assets} {**/*.png} walkfiles >
{assets/models} {../sky.png} pathjoin >
{assets/models} {assets/sky.png} pathrelative >
```

Load `std/path.s.` before using the path words. Programs that called the former raw `path_*` instructions or `fs_walk` directly need to switch to the words below. Slang handles lexical operations, pattern matching and result formatting. The host instruction `fs_names` enumerates files and returns NUL-separated relative paths.

Paths use slash separators. `pathclean`, `base path pathjoin`, `base path pathrelative` and `pathparent` operate lexically. An absolute second path replaces the base when joining. Relative conversion needs compatible roots. Use `pathbase`, `pathstem` and `pathext` for the last component, stem and extension without a dot. These operations do not check filesystem containment.

`path glob pathmatch` returns 1 or 0. A question mark matches one Unicode character and a star matches zero or more characters within a component. A whole `**` component matches zero or more levels. `root glob walkfiles` returns a sorted JSON array of matching regular files relative to the root, including hidden names. It rejects a symlink root and skips symlink entries. Use a stable directory tree during a walk. Unreadable directories, invalid UTF-8, over 100,000 entries, more than 16 MiB of cumulative relative paths or exhaustion of the glob work budget clear `ow`.

### DEFLATE and gzip

[std/gzip.s](core/std/gzip.s) wraps the same fixed-Huffman DEFLATE encoder used by PNG. The encoder uses a 32 KiB history window. The gzip header uses timestamp zero and carries no filename. Slang adds the CRC-32 and uncompressed byte count.

| Call | Result |
| --- | --- |
| `hex deflatebytes` | Raw DEFLATE stream as hex |
| `hex gzipbytes` | One gzip member as hex |
| `text gziptext` | Compress UTF-8 text |
| `source destination gzipfile` | Compress the entire file and create the destination |

Each call returns a result and sets `ow` on success. File creation returns empty text. Failure returns a diagnostic and clears `ow`.

### Tarballs

[std/tar.s](core/std/tar.s) produces POSIX ustar regular files in insertion order. Names follow the ZIP path checks. A relative UTF-8 path fits in the 100-byte name field or splits at a slash into a prefix of at most 155 bytes and a suffix of at most 100 bytes. Each entry uses mode 0644, numeric owner and group zero, and a fixed timestamp at the Unix epoch. It pads entries to 512 bytes and ends the archive with two zero blocks.

| Call | Result |
| --- | --- |
| `tarnew` | Reset entries and errors |
| `name hex taradd`, `name text tartext`, `name path tarfile` | Add a binary, text or local file entry |
| `tarbytes`, `tgzbytes` | Render plain tar or gzip-compressed tar as hex |
| `path tarsave`, `path tgzsave` | Create a tar or tar.gz file |
| `tarcount`, `tarerror` | Inspect the builder |

### EPUB books

[std/epub.s](core/std/epub.s) writes reflowable EPUB 3 books. The first ZIP entry is the uncompressed mimetype. The book includes the container, package metadata, a navigation document, the spine and one XHTML file per chapter. Other entries use DEFLATE when smaller. Repeated rendering preserves a separate ZIP builder and produces identical bytes.

| Call | Result |
| --- | --- |
| `identifier language title author epubnew` | Start a book with a unique identifier and language tag |
| `heading text epubchapter` | Append a plain-text chapter. Line breaks start new paragraphs |
| `css epubstyle` | Set the shared stylesheet. Pass trusted CSS |
| `pngHex epubcover` | Attach a PNG cover. The module checks the signature only |
| `epubbytes`, `path epubsave` | Render in memory or create an EPUB file |
| `epubcount`, `epuberror` | Inspect the chapter count or error |

Provide valid XML characters and a valid language tag. The module escapes markup in names, headings and prose. A book needs at least one chapter. The package uses a fixed modification date for reproducible output. The independent checks parse XML, resolve references, compare navigation with reading order and check ZIP headers and CRCs. They do not certify EPUB conformance.

## ZIP archives

[std/zip.s](core/std/zip.s) writes an ordinary ZIP file from Slang. Use it to distribute a generated image with metadata, save a set of reports, or bundle a database export with its schema. The [asset example](examples/archive.s) creates a small PPM image and a UTF-8 title in one archive.

```
std/zip.s.
zipnew
{notes/title.txt} {Café at dawn} ziptext
{palette.rgb} {ff8030102040} zipadd
{source/input.csv} {input.csv} zipfile
{bundle.zip} zipsave
{zipcount >} {ziperror > 1 <--} if
```

| Call | Result |
| --- | --- |
| `zipnew` | Clear the current builder, entries and error |
| `zipcompress`, `zipstore` | Choose DEFLATE when smaller or store subsequent entries verbatim. Default is store |
| `name text ziptext` | Add a UTF-8 text file |
| `name hex zipadd` | Add raw bytes, including an empty file with `{}` |
| `name path zipfile` | Read a local file now and store its contents under the archive name |
| `zipcount` | Return the number of accepted entries |
| `zipbytes` | Return the complete archive as hex, leaving the builder available for further additions |
| `path zipsave` | Create a new file using exclusive byte publication. An existing destination is preserved |
| `ziperror` | Return the builder’s error text, empty on success |

Additions and publication report success through `ow`. A failure blocks later additions and publication until `zipnew`. On failure `zipbytes` returns empty text and clears `ow`. Names must be relative UTF-8 file paths separated by forward slashes. The builder rejects empty components, dot and parent components, backslashes, colons, NUL bytes, duplicate names and file/directory conflicts. Comparisons are byte exact.

The writer supports ZIP store and DEFLATE, CRC-32, UTF-8 filenames and a fixed 1980-01-01 timestamp. The same ordered entries produce the same bytes. Limits are 16 MiB for the finished archive, 65,534 entries and 65,535 bytes per name. The builder keeps hex data in memory and scans prior names on insertion. ZIP64 is unsupported. Run `python3 tools/check_zip.py` after a release build to verify the output with Python’s ZIP reader.

## Byte strings

Import `std/bytes.s.` independently for binary formats and file services. Offsets and sizes count bytes. The underlying commands take a final destination. The library words return the result on the line.

| Word | Underlying command | Result |
|---|---|---|
| `asbytes`, `astext` | `to_hex`, `from_hex` | Convert between UTF-8 text and hex |
| `deflatebytes` | `byte_deflate` | Raw DEFLATE output in hex |
| `bytelen`, `crc32` | `byte_len`, `byte_crc` | Byte count or IEEE CRC-32 |
| `hex offset count bytepart`, `hex size padbytes` | `byte_slice`, `byte_pad` | Exact slice or right zero padding |
| `a b byteorder`, `a b commonbytes` | `byte_cmp`, `byte_common` | −1, 0 or 1, or shared prefix length |
| `haystack needle findbytes` | `byte_find` | First byte offset, −1 if absent, zero for an empty needle. Invalid hex clears `ow` |
| `le8`, `le16`, `le32`, `levalue` | `byte_le`, `byte_uint` | Encode an unsigned integer at a checked width, or decode one to four bytes |
| `var14`, `unvar14` | Slang | Encode or decode canonical unsigned LEB128 from 0 through 16,383 |
| `tag15`, `untag15` | Slang | Pack a 15-bit index and one flag into two little-endian bytes, or restore both operands |
| `var21`, `unvar21` | Slang | Encode or decode canonical unsigned LEB128 from 0 through 2,097,151 |
| `hex power powerbytes` | `byte_power` | Raise each byte to an integer power from 1 to 8 and emit that many little-endian bytes per result. Output limit 16 MiB |
| `hex cubebytes` | Slang | Three bytes per input byte, full unsigned cubes |
| `hex squarebytes` | `byte_square` | Two bytes per input byte, unsigned little-endian squares. Accepts up to 8 MiB |
| `hex mode viewbytes` | `byte_view` | XOR with a decimal mask from 0 to 255. Add 256 to reverse the bytes too |
| `hex reversebytes`, `hex invertbytes` | Slang | Apply modes 256 and 255 respectively |
| `haystack needle findxor` | `byte_xfind` | First offset matching under one constant XOR mask, −1 if absent, zero for an empty needle |
| `hex bytehist` | `byte_hist` | Space-separated decimal byte and count pairs in byte order, skipping zero counts |
| `path prefix width plan batchbytes` | `byte_batch` | Guard the file prefix and execute a sequence of block copies with byte patches. Return the count of blocks written |
| `path expected replacement width last patchbytes` | `byte_patch` | Count changed blocks written, with zero-based block `last` written last |
| `path offset count readbytes` | `byte_read` | Exact binary read. Zero count reads through EOF |
| `path expected suffix appendbytes` | `byte_append` | Compare all bytes, append and sync under the publication lock. Returns the new byte count |
| `path expected replacement publishbytes` | `byte_publish` | Write if the current contents match. Use `{-}` for exclusive creation |

`batchbytes` takes a nonempty expected hex prefix and a nonempty hex plan. Each command starts with source block, destination block and patch count as unsigned little-endian 16-bit fields. Each patch gives a 16-bit byte offset and length followed by literal bytes. Blocks are zero-based with widths of 1 through 65,535. A plan can contain up to 4,096 commands, write a destination once and append one block. A later command cannot source an earlier destination. The host validates the plan before writing and syncs before the last command. I/O failure can leave partial writes. The caller supplies recovery.

The CLI caches up to three source streams for `findbytes` and `findxor` with 4 KiB to 1 MiB of source bytes and needles at least 23 bytes long. It checks the exact hex prefix before indexing appended data. One eight-byte window per 16 bytes covers every eligible alignment. Normalizing each window by XOR with its first byte allows a shared index for all constant masks. Full comparisons select the earliest match. Long collision chains switch to linear search over the decoded bytes. Each stream retains the hex prefix, decoded bytes, a four-byte link per sampled window and a 64 KiB bucket table. Cache eviction has no effect on stored references.

A tagged index fits a stop marker, tombstone or link flag into the high bit of a two-byte offset. The lower 15 bits hold an index from 0 through 32767. The flag is either 0 or 1.

```s
std/bytes.s.
32 1 tag15 >
2080 untag15 >
```

The first line of output is `2080`. The second is `32 1`. Both words preserve earlier operands. Invalid fields or a malformed two-byte word return `tag-error` with `ow` clear.

### Adaptive multicore byte search

The Rust-backed machine uses this policy for linear `findbytes` and `findxor` searches, including a sampled index that exceeds its collision budget. Index hits, small queries, WebAssembly and stateful `byte_walk` loops keep their existing execution paths.

Starting at 524,288 candidate positions, the caller searches the first 32,768 starts and times that work. An early match returns immediately. For the remaining starts the scheduler estimates the cost of the longest chunk, including the extra bytes needed to cover boundary matches, plus the measured cost of starting and joining each additional thread. The first eligible query measures one empty thread launch per process. Dispatch requires a predicted time saving above 25%. The caller participates and only one search at a time can recruit helpers. Results are checked in source order and later chunks can stop after an earlier hit.

A single unknown XOR byte must transform the entire candidate into the needle. For example, `cat` matches `CAT` with mask 32. Adjacent byte XORs cancel that mask, so workers share one transformed needle and restart matching at each value. An empty needle matches at zero, and a one-byte needle matches any nonempty value at zero. These queries preserve an active `flathit` cursor.

For all four first-match words, Slang locates both bounds of the key prefix. The Rust-backed machine shares one KMP table across all selected values. At 512 KiB or more, it times whole rows covering at least 32 KiB, then uses the same dispatch policy to divide the remaining bytes at row boundaries. A sample consisting entirely of hits before byte 64 stays serial. One large value can also cap the worker count. The web machine executes the same query serially.

Set `S3_SEARCH_THREADS=1` to force serial search. The default ceiling is eight participants including the caller, limited by available CPUs. Compare repeated misses locally with the following commands. The benchmark includes hex validation and excludes process startup.

```sh
S3_SEARCH_THREADS=1 cargo test --release -p s3-core --lib time_large_search -- --ignored --nocapture
S3_SEARCH_THREADS=8 cargo test --release -p s3-core --lib time_large_search -- --ignored --nocapture
S3_SEARCH_THREADS=1 cargo test --release -p s3-core --lib time_row_search -- --ignored --nocapture
S3_SEARCH_THREADS=8 cargo test --release -p s3-core --lib time_row_search -- --ignored --nocapture
```

Run `python3 tools/bench_flats_search.py OLD_CLI NEW_CLI --runs 7` with two optimized binaries. The runner alternates process order, discards a warmup, compares outputs including database image CRCs and reports median elapsed time including startup. Both CLIs use the same on-disk Slang library. Two local runs against `3cbc90c` gave these ratios of old to new median time.

| Work per process | Run 1 | Run 2 |
| --- | ---: | ---: |
| 100 masked misses in 64 KiB | 7.36× | 6.37× |
| 100 masked hits near the end of 64 KiB | 8.09× | 8.73× |
| Commit 100 distinct 500-byte values | 4.57× | 3.58× |
| Commit 100 copies of a 500-byte value | 1.41× | 1.20× |
| Commit 100 zero-padded 500-byte values | 1.75× | 2.03× |

These workloads reuse growing buffers. A one-off search pays index construction costs. The repeated-value case has little distinct data to index and the small timing difference is sensitive to process and system load.

`patchbytes` requires equal-length buffers made of whole blocks and checks the entire expected file before writing. It shares the publication lock, syncs earlier changes before the designated block and syncs the file at completion. It writes in place. An I/O failure may leave partial changes. Callers must provide recovery, as FlatsDB does with alternating generations. Reopen after a failed patch to check which transaction survived.

Binary reads and publication accept at most 16 MiB per buffer. Cooperating writers use the same path and reserve its `.pending` sibling exclusively. For `publishbytes` the host syncs the new file before linking or replacing it. A crash can leave the sibling behind. Inspect it and verify there are no active writers before removing it. On Unix, publication also syncs the containing directory after the link or rename. Directory persistence on other platforms is filesystem-dependent. This protocol does not preserve replacement metadata, guard against uncoordinated writers or supply database recovery by itself.

## JSON

```
'{"ships":[{"hp":404,"cargo":[]}],"dock":null}' save@
save~ /ships/0/hp hp json_get    hp~ >?
save~ /dock dock json_type       dock~ >?
save~ /unknown value json_get    value~ >!
save~ /ships/0/cargo/- '"ore"' next json_set
next~ /ships/0/cargo/0 item json_text  item~ >
```

This prints `404`, `null`, `missing` and `ore`. The original save is unchanged.

| Line | Result |
| --- | --- |
| `text dest json_quote` | JSON string, including quotes and escapes |
| `doc path dest json_get` | Compact JSON value. A string keeps its quotes |
| `doc path dest json_text` | Decoded string, or an error for any other type |
| `doc path dest json_type` | `null`, `boolean`, `number`, `string`, `object` or `array` |
| `doc path dest json_keys` | Sorted JSON array of an object's keys |
| `doc path value dest json_set` | New document with one JSON value inserted or replaced |

Paths use JSON Pointer. An empty text `{}` selects the root. The path `/a/0` selects array element zero under key a. Write `~0` for a literal tilde and `~1` for slash. Use single quotes around pointers with tildes to suppress s interpolation. A final `/-` appends to an existing array. Parents must exist. The final object key may be new.

Object keys are sorted by Unicode scalar value. The last occurrence of a duplicate key wins. Numbers use finite f64. Quote large identifiers to preserve digits beyond the integer precision of f64. JSON words use a stricter parser than the legacy world loader. See [the shared corpus fixture](core/tests/cases/json.s).

## Framed TCP

[framed.s](examples/framed.s) exchanges length-prefixed UTF-8 messages. These words use a separate table of endpoint names. Pair them with each other. Existing line-based `tcp`, `_f` and `f_` keep their original behavior.

| Line | Result |
|---|---|
| `address listener dest tcp_listen` | Bound IP address and port, including the port chosen for port zero |
| `address stream ms dest tcp_connect` | Connected peer address |
| `listener stream ms dest tcp_accept` | Accepted peer address. A timed-out listener can accept again |
| `stream text ms dest tcp_send` | Payload length in bytes |
| `stream maxBytes ms dest tcp_recv` | One decoded frame, including an empty string for a zero-byte frame |
| `endpoint dest tcp_close` | Empty string on success |

Addresses use numeric IPs, for example `127.0.0.1:0` or `[::1]:8080`. Connect and accept enable TCP_NODELAY. Accept polls a nonblocking listener at intervals up to one millisecond. Timeouts use positive whole milliseconds. The frame starts with a four-byte unsigned big-endian byte count. The maximum payload is 1 MiB. A receiver checks its own limit before allocating the body.

Send and receive each use one deadline across the header and body. A transfer error, timeout, invalid UTF-8, oversized incoming frame or EOF closes that stream. Check `ow` immediately. The destination contains a diagnostic such as `timeout`, `eof` or `frame too large` on failure. Argument validation happens before transfer and leaves the stream open. For an HTTP application, use [s3-web](HTTP.md).

## TCP for small messages

The existing `tcp` word accepts two additional modes on the machine and Rust targets. Use `addr link cn tcp` to connect or `listener link an tcp` to accept with `TCP_NODELAY`. Both request immediate transmission of small writes. The existing `c` and `a` modes retain system defaults. The listener still uses `s`. The accepted peer address and optional error script work as before.

Use these modes for short exchanges where each side waits for a reply. Bulk traffic may benefit from grouping writes. See [persistent Echo Court peers](ECHO.md#persistent-slang-peers).

## UDP

Run `target/release/s3 run examples/datagram.s` to exchange binary and empty packets over loopback. Both endpoints ask the OS for a free port.

| Line | Result |
| --- | --- |
| `addr socket dest udp_bind` | Bound local address including the port |
| `socket addr hex dest udp_send` | Number of bytes sent in one datagram |
| `socket ms dest udp_recv` | One JSON object with `peer`, `len` in bytes and `hex`, or `timeout` with ow clear |
| `socket dest udp_close` | Close the named socket |
| `text dest to_hex` | Lowercase hex of UTF-8 bytes |
| `hex dest from_hex` | UTF-8 text, or a diagnostic for bad hex or invalid UTF-8 |

Timeouts are positive whole milliseconds. Receive waits on the calling thread. A zero-length packet succeeds. Hex keeps arbitrary bytes intact, including NUL and invalid UTF-8. Address examples are `127.0.0.1:0` and `[::1]:9000`. A bind address with port zero returns the actual address for sending. Each machine owns its socket handles.

## Text snapshots

[The save example](examples/save.s) reads one player name on stdin and writes two keys together. Run it in a scratch folder. Each successful run updates `game.s3db`.

| Line | Operation |
| --- | --- |
| `path store dest db_open` | Open a snapshot or create an empty one |
| `store key dest db_get` | Read text, including a stored empty string. Missing clears ow |
| `store key value dest db_put` | Write text |
| `store key dest db_del` | Remove an existing key |
| `store dest db_keys` | Sorted keys as a JSON array |
| `store dest db_begin` | Stage a batch. Reads on this handle see staged writes |
| `store dest db_commit` | Publish the batch |
| `store dest db_rollback` | Discard the batch |
| `store dest db_close` | Close the handle and discard uncommitted writes |

Use a new `.s3db` path. The first line is `s3-snapshot-v1` and the remaining text is a JSON object of strings. This is an experimental implementation of the documented FlatsDB words. The [recovered FlatsDB engine](RECOVERY.md#december-17-archive-audit) uses binary FLATSDB2 pages. Keep those files separate. This snapshot implementation refuses unrecognized files and performs no migration.

Each open handle keeps its own snapshot. Writes outside a transaction commit immediately. A commit checks the on-disk contents against the base snapshot. On `store changed`, close, reopen and reconcile the changes. Successful mutations return empty text. An unsuccessful commit leaves the transaction available for rollback.

This design suits small saves. It rewrites the whole map to a sibling `.pending` file, syncs it and renames it into place. A leftover sidecar blocks publication. Preserve both files and check for an active writer before recovering a stale sidecar. There is no journal, directory sync, independent access policy or guarantee against power loss. File access uses the host process's permissions.

## Checks

```sh
cargo build --release --locked
cargo test --release --locked -p s3-core --test data
python3 tools/check_data.py
node studio/web/test/corpus.mjs
```

The Python check compares expected output in separate temporary folders for all three execution modes. It rejects native fallback and checks that compilation did not create a store. Rust tests cover malformed JSON, pointer escapes, packet bounds, stale writers, rollback and unknown files.

## Query programs

```sh
s3 query visitors.s3db lobby examples/visits.s
s3 query --dry visitors.s3db lobby examples/visits.s
s3 query visitors.s3db lobby examples/visits.s
```

Starting from a missing file, [visits.s](examples/visits.s) prints Visit 1, Visit 2, Visit 2. A query loads the selected space's persistent names and stages ordinary keys and names in the same transaction. Completion or exit zero publishes changes. An error, nonzero exit or dry run discards them. A dry run also skips initial file creation. Use trusted programs. This is a database rollback only. File, network, shell and printed effects remain observable.

Query mode uses the recovered implicit stack interface. Ordinary `s3 run` keeps the explicit handle and destination syntax. The query owns its transaction. Opening, closing or committing a handle from that query fails.

| Query expression | Result on the line |
| --- | --- |
| `p/a alpha db_put` | Stores alpha and pops the two operands |
| `p/a db_get` | Pushes the value when present, otherwise leaves no result |
| `p/a db_del` | Pushes 1 if present and 0 otherwise |
| `p/ db_keys` | Pushes matching keys in ascending order |

Use `key value cols` followed by `p/ db_keys emit_kvs` to stream a JSON column record and one row per key. `emit` consumes the line as one row, `emit_each` emits a row per value and `emit_kv` pops one key. Nonfinite numeric cells serialize as JSON null.

The recovered name convention uses `s/<space>/` followed by slot m, n or l and the full caret name, such as `s/lobby/n^visits`. Text and numeric values carry t and n tags. Lists use N for packed numbers or V for byte-length-prefixed mixed values. Keys outside that prefix are shared. The s/ prefix is reserved against direct writes in query mode. Spaces organize names and do not enforce access control.

This first implementation uses the existing snapshot file format. Binary FLATSDB2 import, per-key permissions, query limits, stored programs, explicit mid-run sync and native query compilation remain open.

## CSV documents

[std/csv.s](core/std/csv.s) keeps one decoded document in memory. [The frame report](examples/frame-report.s) turns a CSV column into summary statistics. Both modules are included in `std/all.s.`.

```s
std/csv.s.
{name,price
"tea, green",12
coffee,14} csvload
{csvcount > 1 csvat csvrow >} {csverror >} if
```

| Word | Behavior |
| --- | --- |
| `text csvload` | Replace the document, reset the cursor and set `ow` on success. Malformed input clears the document and `ow`. |
| `csverror` | Return the last load error, or empty text on success. Errors are `unclosed-quote`, `unexpected-quote` and `after-quote`. |
| `csvcount` | Return the number of rows, including any header. |
| `csvnext` | Push the next row's fields in order. At end, push nothing and clear `ow`. |
| `index csvat` | Read a zero-based row without moving the cursor. An invalid index clears `ow`. |
| `csvrewind` | Return to the first row. |
| `value csvfield` | Quote a field and double embedded double quotes. |
| `fields… csvrow` | Encode the whole line as one comma-separated row without a terminator. Use `csvrow say` to print it with a newline. |

The reader accepts LF, CRLF and CR. Inside quoted fields it preserves line breaks, spaces and commas. Empty input has zero rows. A blank record contains one empty field. A final line break does not add another row. Rows can have different widths. Headers and numeric conversions are up to the program.

## Streaming statistics

[std/stats.s](core/std/stats.s) maintains one running accumulator. It updates the mean and squared deviations with Welford's method and scales the sum of squares by the largest magnitude for RMS.

```s
std/stats.s.
2 4 4 4 5 5 7 9 stats >
variance stddev peak >
```

The first line prints `8 2 5 9` for count, minimum, mean and maximum. The second prints `4 2 9`.

| Word | Behavior |
| --- | --- |
| `values… stats`, `listName lstats` | Reset, consume the line or read a named list, then return count, minimum, mean and maximum. The named list stays intact. |
| `statsreset`, `value statsadd`, `listName statsappend` | Start over, add a sample or append a batch. Streaming uses constant extra storage. |
| `statscount`, `statssummary` | Read count alone or all four summary fields. |
| `variance`, `stddev` | Population variance and population standard deviation. |
| `samplevariance` | Sample variance with the count minus one as divisor. Requires two samples. |
| `rms`, `peak` | Root mean square and largest absolute sample. |

Use finite numeric samples. Summary and measurement words return zero placeholders with `ow` clear when there are too few samples. The count is always available.

### Sequential compressed reads in Slang

Load `std/archive.s.` for both formats. After `zipopen` and optional `zipseek`, use `maximum zipstream`. For a gzip file use `path maximum gzipstream`. The maximum is an unsigned 32-bit count of expanded bytes across all members. A successful open returns empty text with true status. Both openers replace the current stream.

```slang
std/archive.s.
{ inflatechunk {window@} {> 1 <--} if
  {~window~} {} same <-? //
  {~window~} bytelen >
  consume.. } consume$
{render.gz} 67108864 gzipstream {drop consume.} {> 1 <--} if
```

Each successful `inflatechunk` returns up to 65,535 bytes in hex. A successful empty window marks verified completion, including empty and concatenated members. A failure returns a diagnostic and clears the status. Earlier bytes are provisional until completion. Keep the file unchanged and wait for the final success before publishing output. The gzip trailer is checked for each member and the expansion allowance carries across member boundaries. Gzip files must be shorter than 4,294,967,295 bytes. Header CRC verification reads the optional header in one byte operation.

[The Slang decoder](core/std/inflate.s) implements stored, fixed and dynamic blocks, canonical Huffman codes, overlapping matches and a 32 KiB history. It reads 512-byte compressed windows and copies stored runs directly. [The wrappers](core/std/streams.s) retain state between pulls. File reads, byte slices and `hex previous crc32extend` use existing host byte operations and the shared CRC table. The in-memory hex words `gunzip`, `inflatebytes`, `archiveinfo` and `archiveget` still use the host inflater.

Run `LARGE=1 S3=target/release/s3 python3 tools/check_inflate_stream.py`. Two local release runs with 17 MiB of expanded data and a second rolling CRC took 144–176 ms for ZIP and 139–207 ms for gzip using stored DEFLATE blocks. Both input files exceeded 16 MiB. A small dynamic gzip file expanding to the same data took 2,283–2,734 ms.

#### Collecting verified windows

`inflateall` consumes the remaining windows of the current stream. It joins them once after the final validation and discards the list on failure. Call it immediately after opening for a complete result. Streaming with `inflatechunk` uses less memory when a whole value is unnecessary.

```slang
std/archive.s.
{render.gz} 67108864 gzipstream {drop inflateall} when
{crc32 >} {> 1 <--} if

{book.zip} zipopen {drop {chapter.xhtml} zipseek} when
{drop 67108864 zipstream} when
{drop inflateall} when
{bytelen >} {> 1 <--} if
```

The public `zipread` and `gunzipfile` words now use the same Slang decoder and trailer checks as these examples. `zipreadlimit` budgets the selected member’s expansion. `gunzipfilelimit` checks both compressed length and total expansion against the supplied positive 32-bit byte limit. The stream openers limit expansion alone. Use a streaming reader for bounded memory. Whole reads retain the windows and allocate the joined hex result.

Run `STRICT=1 python3 tools/check_whole_stream.py` to compare the interpreter and strict native compilation on independent ZIP and concatenated gzip fixtures. The tests cover empty payloads, short files, multiple windows and corrupt CRCs. Strict native emits Rust and requires rustc to build the test programs. Add `LARGE=1` to generate stored DEFLATE streams with 17 MiB of output and input files larger than 16 MiB. A single local run including launch and an extra output CRC took 222.96 ms for ZIP and 214.81 ms for gzip in the release interpreter. The strict test compiles with rustc at its default optimization level. Those executables took 3,840.14 ms and 3,650.76 ms respectively. These are correctness fixtures with single timings. Run `python3 tools/check_large_archives.py` for whole reads on both sides of the 16 MiB boundary, including exact limits and one-byte overruns.

Run `python3 tools/bench_inflate.py` with a release CLI. Set `INFLATE` to an earlier decoder source for comparison. Each median includes launch over five runs. On this machine, 8,192 fixed symbols took 368.15 ms before and 124.20 ms after removing general field arithmetic from single-bit reads. For 8,192 matches wholly within the current output window, slicing just that window took 17.53 ms versus 685.53 ms with a temporary concatenation of the entire history. The complete 4 MiB dynamic gzip fixture with a second rolling checksum went from 836.98 ms to 565.21 ms. The separate 17 MiB dynamic check took 2,733.73 ms.

### Prepared search and adjacent bytes

The full-scan fixture visited 1,032,224 bytes before all 64 patterns matched. It had 787,866 root misses, 241,541 failure transitions and 3,031 non-root edge matches. A non-root edge, even after following a failure link, requires the last two symbols to occur consecutively in some pattern. Each prepared host trie records these exact pairs in 8 KiB charged to the cache. An absent pair can go directly to the root table. Masked queries use consecutive XOR deltas. Every row is still validated before scanning.

Run `cargo test --release -p s3-core --lib time_batch_components -- --ignored --nocapture` to reproduce the component measurements. In local before and after runs, the median decoded walk went from 3.434 to 2.350 ms and the full cached query from 4.781 to 3.485 ms. Early matches finished after 2,048 bytes and took 0.111 and 0.112 ms including validation. These are prepared first-match queries. The independent Slang streaming trie is unchanged.

The host selects one walk for the entire prepared batch. With at least 12,288 distinct pairs, it skips the filter. When a repeated byte has no direct edge and a suffix retry leads back to the same node, the trie records that transition during preparation. This avoids rechecking all siblings on every byte.

Run `cargo test --release -p s3-core --lib time_pair_filter -- --ignored --nocapture` for nine alternating measurements after warmup. The medians below time the walk over decoded symbols and include a checksum of visited states. Preparation, hex validation and result construction are outside this measurement.

| Input | Plain walk (ms) | Pair filter (ms) |
| --- | ---: | ---: |
| 1 MiB, sparse pairs | 3.954 | 2.145 |
| Same data in 32-byte rows | 3.571 | 1.579 |
| About one quarter of possible pairs | 3.036 | 4.070 |
| About half | 3.091 | 5.632 |
| Nearly all | 3.451 | 3.973 |
| 64 KiB of zeros, 64 patterns sharing 31 zeros | 0.053 | 0.082 |

Before caching repeated transitions, the last case took 7.872 and 8.596 ms respectively. The density threshold is a measured heuristic. It does not depend on the input rows or change how they are validated.


#### Complete cached queries near the cutoff

Run `cargo test --offline --release -p s3-core --lib time_skewed_batches -- --ignored --nocapture`. Each trial reuses the same prepared plan, toggling the walk in alternating order. The reported median covers nine queries for each walk. Each query compares the cache key, validates the hex input and builds a matrix of 512 first offsets. The check compares all entries with independent single-pattern searches. Eight rows supply 262,144 symbols. Masked trials encode the same symbols as adjacent XOR differences. One pattern comes from the first row at offset 137.

| Distribution of 80% of symbols | Distinct pairs | Masked | Direct (ms) | Filter (ms) |
| --- | ---: | --- | ---: | ---: |
| 0–7 | 12,552 | no | 2.689 | 3.155 |
| 0–7 | 12,552 | yes | 2.723 | 3.127 |
| 224–231 | 12,662 | no | 1.868 | 2.336 |
| 224–231 | 12,662 | yes | 1.847 | 2.427 |
| Uniform control | 12,681 | no | 2.256 | 2.729 |
| Uniform control | 12,681 | yes | 1.599 | 1.663 |

The cutoff moved from 16,384 to 12,288 based on complete queries. Gains varied with the distribution. At 15,218 pairs the uniform unmasked control was slightly faster with the filter (1.726 versus 1.749 ms). At 15,075 pairs the low-byte skew took 2.527 versus 2.958 ms in favor of direct search. The cutoff applies to prepared host queries only.

#### Alternating prepared sets and streaming matches

Run `python3 tools/bench_flats_alternating.py` after building the release CLI. The Slang fixture alternates two sets of four patterns across eight rows of about 8 KiB each. Each pattern occurs once per row. This makes all streaming hits comparable to the first offsets in the matrix. Before timing, the fixture checks every key, pattern ID and offset against an independent search. Each reported median covers nine groups of ten queries with the database already populated.

| Matches | Alternating matrices | Alternating stream with rebuild | Same streaming trie reused |
| --- | ---: | ---: | ---: |
| Early | 0.10 ms | 2.20 ms | 2.00 ms |
| Late | 0.40 ms | 2.10 ms | 1.90 ms |

The matrix can stop once every first offset is known. The stream must continue to the end and materialize triples. A repeat under compiler load raised the streaming times to 2.50–4.90 ms with the two matrix medians unchanged. These figures include result formation and are specific to a single occurrence per pattern. Use the streaming API to enumerate overlapping or repeated hits.
