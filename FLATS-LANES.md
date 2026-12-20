# FlatsDB staging and packed storage

[Durable staging](DATA.md#durable-staging-in-slang) now appends synced batches, replays them and packs on request. The Slang port uses one FLATSTG1 container for a checkpoint and log. This preserves a single compare-and-replace boundary and avoids coordinating two file paths during a pack. The recovered two-file implementation below remains the reference for semantics. [Background packing](DATA.md#background-packing) prepares one frozen prefix while the owner continues editing and committing. [Multi-pattern search](DATA.md#multi-pattern-search) now scans the visible workspace. [Guarded direct edits](DATA.md#direct-point-writes) still serve ordinary page files.

The [staging tests](core/tests/staging.rs) exercise repeated writes, deletion, empty and binary values, stale writers, torn frames and shared borrows. A local probe of the recovered `stage.rs` and `codec.rs` in isolation at `65fe3b6` wrote the same first batch as `staged_batches_are_raw_ordered_and_guarded`. The archived first record occupied 34 bytes and the delete occupied 12. All 12 short prefixes of the delete retained the earlier value. The new format has different framing and requires explicit repair. The archived log is not a valid FLATSTG1 file.

## First measurements

Run these checks with an optimized CLI from the repository root.

```sh
python3 tools/check_flats_stage.py target/release/s3
python3 tools/bench_flats_stage.py target/release/s3 --runs 7
python3 tools/bench_flats_background.py target/release/s3 --runs 7
```

The first check runs in synchronous, explicit background and scheduled modes. Each mode starts 12 processes, applies 120 deterministic edits, packs every third batch and compares sequence, packed watermark, ordered keys and complete values with a separate map after every reopen. Each trace independently counts complete frame bytes before and after every reopen. In explicit background mode a further batch lands between snapshot and collection on each packing cycle. Scheduled mode checks after every commit with a three-batch limit and waits for any job before process exit.

The staging benchmark rotates through four groups of 16 keys, overwriting 256-byte zero-padded values for 16 synced batches. Each mode starts with a fresh file. Timers exclude startup, initial creation and result verification. The runner alternates the two modes, discards a warmup and verifies all 64 final values via a CRC calculated independently. Reopen measures a reload in the same process before the explicit drain. It does not measure cold disk access.

Two local Linux runs gave these medians in milliseconds. The last column takes the median of paired times and excludes reopening.

| Run and mode | Foreground | Reopen | Final pack | Foreground + final pack |
| --- | ---: | ---: | ---: | ---: |
| 1 · pack every batch | 286 | 34 | 0 | 286 |
| 1 · stage | 52 | 70 | 14 | 66 |
| 2 · pack every batch | 277 | 33 | 0 | 277 |
| 2 · stage | 39 | 86 | 13 | 57 |

Repeated updates benefit because only the last value per key reaches the packer. A reader opening before the drain replays every earlier change. Longer logs also increase the full-file comparison cost on append. Measure append-only keys, other devices and cold starts separately before choosing automatic drain thresholds.

## Time to the next durable edit

The background benchmark commits 96 values of 512 bytes, requests a pack, then replaces the first value with two bytes and commits again. Both clocks start at the pack request. Total time includes collection and publication. Each run reopens the file and checks the packed watermark (1), sequence (2), row count and independently computed value CRC (3573921726).

Local Linux release medians over seven alternating trials after warmup, in milliseconds

| Mode | Next synced commit | Total |
| --- | ---: | ---: |
| Synchronous | 39 | 39 |
| Background before buffer reuse | 1 | 200 |
| Background with buffer reuse | 0 | 58 |

Zero means the timer stayed on the same millisecond tick. The worker replays the frozen log in a separate machine. A single variable substitution can now share immutable text, and repeated slices of the same eligible hex buffer reuse its validation. Bounds checks still run on every slice. The owner still compares the full file, replaces it and syncs during collection. Polling avoids waiting for unfinished work, but a ready result can still stall a frame. Measure publication separately before setting a frame budget.

### Cost of collecting a ready checkpoint

Run `python3 tools/bench_flats_background.py target/release/s3 --runs 7 --poll`. This variant loops until publication and measures the final poll separately. Two historical Linux release runs at `39ad2a3` gave medians of 16 and 14 ms for that poll, 112 and 82 ms through publication, and 0 and 1 ms to the next synced commit. The synchronous totals in those trials were 32 and 31 ms. Each run checked the same reopened snapshot as above.

Busy polling competes with the worker. Use one tick at a convenient point in the application loop. The final poll alone can consume most of a 60 Hz frame on this workload. It includes taking the reply, checking the snapshot, joining the suffix, replacing and syncing the file, and releasing the worker. Timing the individual steps identified the header and checksum preparation as work that could move to the isolated worker. The worker now sends a complete checkpoint. The owner checks the reply structure and sequence, adds any committed suffix and performs the guarded replacement. Synchronous and worker publication produce identical files on the same two-generation test.

Run `python3 tools/bench_flats_background.py target/release/s3 --previous /path/to/old/s3 --runs 15 --poll` to alternate builds. Two local comparisons with `39ad2a3` gave these medians. Use paired runs because the host and disk load vary. Both builds committed the next edit within the starting timer tick at the median.

| Trial | Old publishing poll | New publishing poll | Old total | New total |
| --- | ---: | ---: | ---: | ---: |
| 1 | 5 ms | 2 ms | 40 ms | 35 ms |
| 2 | 6 ms | 2 ms | 55 ms | 55 ms |

A new poll took up to 10 ms in the first trial. A foreground sync still has variable latency. The measurements support a shorter median publication pause. They do not establish a fixed frame budget.

### Incremental reader

Run `python3 tools/bench_flats_replay.py target/release/s3 --runs 7`. Python writes independently checksummed frames updating 32 keys with 256-byte values. The reader knows the first 128 batches. After eight more arrive, the benchmark alternates reopening all 136 with verifying the prefix and refreshing eight. Median times were 21 ms and 2 ms respectively. Both paths reported sequence 136, zero remaining bytes, 32 keys and value CRC 1610622615. The [Slang reader](DATA.md#incremental-replay) tracks a byte offset in memory. Cold opens still read the entire file.

### Testing multi-pattern borrow discovery

A constant XOR mask cancels between neighboring bytes. For a needle of at least two bytes, an exact match between adjacent-XOR streams identifies a candidate at the original offset. The two first bytes give the mask. This also works after reversing a needle or generating a square or cube stream. A one-byte needle needs separate handling.

The [Slang trie](core/std/flatsearch.s) builds a compact transition table. Each node records the starting index of its children in the breadth-first queue. A separate list gives the first output for each state. Slang takes a snapshot of the direct outputs and adds inherited matches while computing failure links. [The native byte loop](DATA.md#sparse-byte-loops) indexes the restart row on demand and walks to the next output. Slang then returns the matching pattern IDs and offsets in order.

Run `python3 tools/bench_flats_patterns.py target/release/s3 --runs 7 --scans 5` with the same driver on both builds. The probe gives the trie precomputed adjacent differences and compares it with `findxor` on the original bytes. Both found the same 16 unique hits among 64 patterns of 32 bytes against a 4096-byte arena. Each trial builds the trie once and searches the same arena five times. The driver checks results against an independent search and discards a warmup.

| Local release medians | Build trie | Five scans |
| --- | ---: | ---: |
| Previous CLI at `e48c40d` | 117 ms | 602 ms |
| Native byte loop | 80 ms | 5 ms |

Time excludes difference generation. The five-scan result measures reuse of a built trie. Construction dominates a short query. Repeating the new build with `--scans 100` took 103 ms for the scans and 67 ms for construction. The existing masked probes took 13 ms for those same 100 rounds, so packing keeps `findxor`. Revisit with larger pattern sets, repeated hits and growing arenas before changing the writer.

### Replay snapshot costs

Run `python3 tools/bench_flats_snapshots.py /path/to/previous/s3 target/release/s3 --runs 7`. One batch loads 256 keys. The timed section advances one batch at a time through 64 value replacements. Each step takes a rollback snapshot. The driver alternates builds and checks the final sequence, remaining bytes, key count, ordered value CRC (866800893) and unchanged input file.

The median fell from 39 ms at `e48c40d` to 15 ms with [list snapshots](DATA.md#list-snapshots). Each update shares the key column. The first value mutation still detaches the value column, copying its entries while sharing immutable strings. Insertion, deletion and larger live sets need separate measurements.

## Guarded file operations

Append and replacement compare the old file under the same sibling lock, using 8 KiB of input and 16 KiB of hex scratch space. Replacement previously allocated decoded copies of both the expected and observed file. The caller still holds the snapshot and replacement, and disk comparison remains linear. Equal size and timestamps alone cannot rule out a changed middle block.

Run `python3 tools/bench_flats_guard.py /path/to/previous/s3 target/release/s3 --runs 7` to compare release builds. Each trial starts with 1 MiB cycling through all byte values. It appends one byte eight times, then publishes the complete resulting image eight times. Each operation syncs. The runner alternates build order, discards a warmup and checks the final file byte for byte. Timings include Slang snapshot updates and exclude startup and initial reads.

| Local Linux median for eight operations | Append (ms) | Replace (ms) |
| --- | ---: | ---: |
| Before (`198eeea`) | 98 | 477 |
| Streaming comparison and revised hex conversion | 40 | 75 |

These timings cover the byte primitives. A full checkpoint also needs replay, page encoding and owner-side suffix handling. The [cooperative scheduler](DATA.md#background-packing) uses the recovered 300 ms and 256 batch triggers plus a 1 MiB frame threshold. Tune these independently of the file limit. Applications decide when to service a ready result.

## What survived

The recovered Flats checkout at `65fe3b6` contains both pieces. Paths below refer to that checkout, described in [the recovery audit](RECOVERY.md#december-17-archive-audit).

- `src/store/stage.rs` keeps each batch in call order for the log, plus a BTreeMap containing the final operation on each key. The ordered map is in memory. The durable side file is a sequential log named `<path>-stage`.
- A record starts with a little-endian u32 payload length and u32 CRC32 of that payload. A variable-length operation count follows. Tag 0 carries a length-prefixed key and value. Tag 1 carries a length-prefixed key alone. An empty value remains distinct from deletion.
- `src/store/mod.rs` implements `stage`, `stage_unsynced`, `sync_staged`, `integrate` and `integrate_bg`. Queued callers can share a write and sync. A normal stage waits for sync. Unsynced calls have a separate durability contract. The worker checks for a pause of roughly 300 ms or at least 256 batches. Integration takes an oldest prefix subject to a byte budget, coalesces changes and feeds the regular transaction machinery. User write transactions drain staging first.
- `src/store/mod.rs::search_many` filters empty patterns while retaining original indices, tries a DFA, then a smaller implementation. `src/store/flats.rs::search_many` reads the candidate values under a key prefix and collects overlapping hits. The snapshot layer replaces shadowed results with matches from staged values. Aho–Corasick served user queries. The current Slang sampled XOR search serves storage reuse.
- The archived SPEC describes the overlay behavior for counts, words, gematria, templates and ranges. Test it against the recovered executable. A correct point lookup alone does not establish snapshot compatibility.

## Remaining port work and design targets

Keep framing, ordering, merge logic, policy and page encoding in Slang. The narrow host operations needed are coordinated append, sync, atomic publication, lock ownership and worker wakeup. Do not advertise a durable mode built from an unchecked text append. Use the archived format for comparison fixtures and a new version for the live design.

1. **Freeze a reference trace.** Generate put A, put B, delete A, put A with empty bytes, repeated overwrites, binary keys and a range crossing staging and packed pages. Export original log bytes, read results and changes after integration and reopen. Cut a copy at every byte. Compare the recovered reader and Slang decoder. Distinguish a short final record from interior corruption. Report the failing offset and preserve suspect bytes.
2. **Commit a raw batch.** Start with one writer and a checksummed log header binding it to the database identity and log epoch. Each protected frame carries a monotonic sequence and bounded lengths. Validate before allocating. Group queued batches behind one sync and acknowledge only after durable success and atomic publication of their overlay. On uncertain sync failure stop accepting writes until replay. A separately named relaxed mode can come after power-loss tests.
3. **Read a snapshot.** Pin a packed root with its integrated sequence H and immutable staged batches through visible sequence V. Lookup searches newest to oldest in (H,V], then the packed tree. A tombstone stops lookup. Merge ordered iterators by key for forward and reverse ranges. Suppress older duplicates, deleted keys and stale index entries. Recompute affected word and gematria contributions from the original and final values once per snapshot. Keep direct and workspace writers coordinated with staging across processes. Initially drain before either writes, and recheck expected transaction and sequence under the same lock.
4. **Pack a frozen prefix.** Select H+1 through K by bytes and time. Collapse writes by key and run the existing Slang tree and arena encoder off the foreground path. Accept newer batches while computing. Recheck the root before publication. Sync new pages, index changes and borrow references, then commit the root and K together. Keep batches above K visible. If a publication races, discard the proposal and retry from a fresh snapshot.
5. **Bound recovery.** Replay complete valid frames above the chosen root's watermark. Retain log segments required by the older rollback root and active snapshots. A new root at K alone cannot retire records still needed to reconstruct K from the previous root. Sync segment rotation and directory changes before deleting obsolete segments. Pin live borrowed ranges independently of cache residency. Copy cache-only hits into durable storage before publishing a reference.
6. **Control backlog.** Measure staged bytes, oldest pending age, sync latency, packing throughput and spare disk space. Trigger on bytes or age even under continuous writes. Limit background CPU and I/O per interval. At the hard backlog limit apply explicit backpressure or return a retryable error. Surface progress and a manual drain for clean shutdown. Never silently drop a durable batch.

Example — a snapshot at sequence 42 sees a staged delete of key A. A new put at 43 arrives while the worker packs through 42. The old snapshot still sees absence. New readers see the put before and after publication. If power fails immediately after the new root is durable, replay starts at 43. Recovery from the preceding root still needs the delete at 42.

## Where multi-pattern search earns its memory

Slang now builds one automaton per pattern set and scans each visible logical value once. Reset at value boundaries, preserve state across segments of one value, and return byte offsets with original pattern IDs. For patterns `[aba, ba, empty, aba]` over `ababa`, expect two starts each for IDs 0 and 3 at 0 and 2, and ID 1 at 1 and 3. The example emitted IDs 0, 3, 1 at each matching end, matching an independent run with the recovered DFA configuration and aho-corasick 1.1.5. The cursor retains its position among duplicates and terminal suffixes across calls. A high match count can dominate scanning time.

For packing, test a separate batch strategy. Group pending values by size and scan immutable raw, reversed and expanded streams once per group. For constant XOR use adjacent-byte XOR differences as patterns. Recover the mask from the first byte and verify the full candidate. Handle single bytes separately. Include candidates crossing chunk boundaries, skip self references and require a strictly older source or a materialized literal. Tie-break by encoded cost, then stable source order. Compare to the sampled index and linear matcher. Keep the sampled index for isolated writes unless measurement favors a switch.

## Optional object and association layout

Compare the current tree with immutable blocks containing key and value bytes together, addressed by stable object IDs. Keep associations in a separate ordered file keyed by source ID, relation and destination ID. A reverse index can serve incoming edges. A shared byte range carries physical ownership independently of the logical links between objects. Deleting the last edge cannot free a range still borrowed by a texture, a key or an older root.

Use a room containing two doors that share a texture and each have their own hinges. Replace one texture, delete its first owner, then reopen both generations. Verify incoming and outgoing edges, byte-for-byte texture reads and the space retained by each root. Publish both file roots and the staging watermark in one generation manifest after syncing both files. A staged batch must expose object and edge changes together. Compare against ordinary key prefixes on the same trace before accepting the cost of a second file.

## Experiments with decision criteria

| Source | Slang experiment | Measure before adopting |
| --- | --- | --- |
| [WiscKey, FAST 2016](https://www.usenix.org/conference/fast16/technical-sessions/presentation/lu) and [FASTER, 2018](https://www.microsoft.com/en-us/research/publication/faster-an-embedded-concurrent-key-value-store-for-state-management/) | Compare copying staged values into sorted batches with keeping offsets into immutable log segments. Preserve ordered prefix scans. | Bytes copied per accepted byte, cold point and range reads, retained dead bytes and recovery time |
| [Holistic and Automated Task Scheduling, FAST 2026](https://www.usenix.org/conference/fast26/presentation/ren) | Test feedback from foreground latency against the archived fixed worker thresholds. The paper studies a distributed system. Validate the policy independently on one machine. | p50/p95/p99 sync and read latency, peak backlog and drain time during sustained editor saves |
| [VectorCDC, FAST 2025](https://www.usenix.org/conference/fast25/presentation/udayashankar) | Compare fixed blocks, content-defined boundaries and a scalar reference with optional vector kernels for shifted texture tiles, PCM and edited documents. | Net bytes including descriptors, boundary equivalence across CPUs, throughput and cache pressure |
| [Aho and Corasick, 1975](https://doi.org/10.1145/360825.360855) | Benchmark one pattern, 8, 64 and 512, including duplicates, suffixes, dense hits and misses. Separate construction and scan time. | Exact matches, peak memory, first-result latency and break-even batch size |

Run direct, staged and packed modes over identical traces with the same durability contract. Separate warm reads from cold reopen. Record work still outstanding at the last acknowledgment and total time through drain. Inject failure after each write, sync, publication and reclaim step. Reject a design on lost acknowledged data, resurrected deletes, inconsistent index counts or unbounded backlog under its stated load. No performance numbers from these papers are Slang measurements.
