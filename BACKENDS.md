# Checking which backend s³ used

Use `--report` on `s3 native` or `s3 llvm` to get one JSON object on **compiler stdout**. Use `--strict` to reject fallback before the compiler writes the requested artifact. The switches work independently. Neither adds output to the compiled program.

```sh
cargo build --release --locked
target/release/s3 native --strict --report tools/llvm/lane-word.s -o target/gain.rs
target/release/s3 llvm --strict --report tools/llvm/lane-word.s -o target/gain.ll
target/release/s3 llvm --report tools/llvm/mixed.s -o target/mixed.ll
```

In [mixed.s](tools/llvm/mixed.s), the addition on line 3 becomes an LLVM kernel. The power operation on line 4 needs a Rust kernel. The third command emits the eligible LLVM part and reports `mixed`. Adding `--strict` rejects the whole request with exit code 2 and leaves any previous output intact.

| Request | Default | With `--strict` |
| --- | --- | --- |
| `native` | Compile specialized Rust, or embed the machine if specialization fails | Reject embedding the machine. Generic Rust maps remain valid |
| `llvm` binary | Use LLVM for eligible maps and Rust for the rest | Require at least one LLVM kernel and zero Rust maps of either kind |
| `llvm` module ending in `.ll` | Emit only the eligible kernels. At least one is required | Also reject any map left in Rust |

LLVM always uses a Rust host for executable output. A scalar program without maps can pass strict native compilation and fail strict LLVM compilation. A strict native binary keeps its strict policy when a changed source triggers an automatic rebuild. Rebuilds do not replay `--report`.

## Reading a report

The report describes **backend selection**. Check the process exit code as well. Selection happens before writing, compiling or linking the artifact, so an accepted decision can still be followed by an I/O or toolchain error. Invalid options, missing files and other failures before backend selection can produce no JSON. Diagnostics stay on stderr.

| Field in `s3.backend.v1` | Meaning |
| --- | --- |
| `schema`, `source`, `requested` | Format identifier, source path as supplied and requested backend |
| `strict`, `accepted`, `reason` | Requested policy, whether it permits the selection and a human-readable explanation or null |
| `mode` | `llvm` for all maps lowered to LLVM, `mixed` for both kinds of code, `native` for a Rust-only host, `machine` for native fallback, or `unavailable` if host generation failed under LLVM |
| `llvm_kernels`, `rust_kernels`, `rust_maps` | Separate counts of emitted LLVM kernels, Rust kernels and generic Rust maps. The human-readable LLVM summary combines the last two |
| `fusions` | Number of map fusions performed by the compiler |
| `maps` | Emitted sites after optimization. Each entry has a build-local `function`, `backend` (`llvm`, `rust_kernel` or `rust_map`), a `position` and a `fallback` explanation when LLVM declined the site |
| `dependencies` | Components of the selected execution path. These can include the Rust host, embedded data support, linked LLVM kernels, the embedded machine and conditional rebuild tools. For IR-only output these describe the corresponding host plan |

Positions count Unicode scalar values. `offset` starts at zero and `line` and `column` start at one. A position is null when no location in the main file survives, for example in a nested script. Several specialized sites may share one position. Emission order may differ from source order. For a machine fallback the diagnostic is in `reason`, and there are no specialized map sites. Use the modes and counts in automation. Diagnostic wording and function IDs can change.

For a runtime check, compile [two alternative loops](tools/llvm/lane-choice.s) and select one.

```sh
target/release/s3 llvm --report --strict tools/llvm/lane-choice.s -o target/choice
S_FORKS=1 target/choice scale
```

The report counts both candidate kernels. The runtime trace on stderr records one dispatch. Generic Rust maps have no kernel trace. A kernel count alone cannot establish vector width or speed. Inspect emitted instructions and compare complete results with the machine before timing. See the [LLVM integration checks](tools/llvm/integration.py) and [Rust comparison](tools/parity/compare.py).

## Scalar JavaScript

```sh
target/release/s3 lane-js examples/gloam-watch.s -o target/watch.mjs
node --input-type=module -e "import {s3Lane} from './target/watch.mjs'; console.log(s3Lane(310, 2, 0, 1, 1, 90))"
```

The example returns a pursuit stride of 0.076. The compiler extracts exactly one live numeric map from the same scalar operations used for WGSL. The generated module exports `s3Lane(value, ...captures)`. Pass numeric arguments in live capture order. Unused or folded bindings have no argument. The host supplies inputs and handles effects outside the map.

JavaScript Number arithmetic preserves signed and fractional results without pixel packing or float32 rounding. Check capture order and finite input ranges against the interpreter when editing maps. [Gloam's replay](tools/check_gloam.mjs) demonstrates this check.

## Standalone Linux x86-64

```sh
cargo build --release --locked -p s3-cli
target/release/s3 standalone examples/standalone.s -o target/choice
target/choice a b
echo $?
target/release/s3 standalone tools/llvm/correlated.s -o target/print-choice
target/print-choice flip
readelf -l target/choice
objdump -D -b binary -m i386:x86-64 --start-address=120 target/choice
```

The [numeric example](examples/standalone.s) returns 6 with two arguments. Its nested script selects multiplication by three for that case and addition of three otherwise. The [printing example](tools/llvm/correlated.s) prints 6 with one argument and 14 otherwise.

This experimental profile accepts closed scalar programs, [integer list pipelines](#integer-list-pipelines) and [byte scans](#freestanding-byte-scans) after partial evaluation. Runtime inputs include a single hex line for byte scans, the argument count and the [system queries](#system-queries) below. Supported cases include comparisons with nonnegative integer constants, constant output per path (up to 4,096 bytes), constant exits, and exit-only integer expressions starting with `argc~ 256 % =~` followed by bounded additions, subtractions or multiplications by integer literals. The compiler checks intermediate bounds before reducing the exit to a byte. Linux includes the executable name in its count, so the emitter adjusts both comparisons and affine offsets.

The compiler follows each condition through the remaining statements, reuses known decisions and merges identical alternatives. It stops after 127 tree nodes or 32 nested decisions. Unresolved script text, dynamic argument strings, unrecognized calls and maps, general input and unsupported effects fail compilation. There is no interpreter fallback. The output gets replaced only after a successful build.

[elf.s](core/src/bend/elf.s) encodes x86-64 instructions, resolves forward branches and emits a final ELF image directly. There are no relocatable objects, external linker, dynamic loader, Rust runtime or rebuild hooks in that path. The image contains one read/execute segment and uses Linux write and exit syscalls, plus clock_gettime or getpid for system queries. Scalar printing uses one write to blocking stdout. The list and byte scan writers retry interrupted or short writes. The fixed-address image has no section or symbol table.

The compiler itself still uses Rust for partial evaluation, path analysis, stage orchestration and writing the decoded bytes. By default it runs the Slang assembler in process. To use the compiled Slang scanner, byte planner and assembler, run `s3 stages --standalone -o target/stages` then `s3 standalone --stages target/stages examples/standalone.s -o target/choice`. Both modes produce the same 153-byte example here. On Linux x86-64 the standalone bootstrap builds the scanner and ELF assembler with one code generation unit and optimization disabled. Four freestanding helpers handle byte planning and refinement. Other hosts retain the compiled `walk` stage. The [bootstrap pass](core/src/bend/outline.rs) moves large branch bodies into separate functions after specialization. For native Rust emission this pass considers programs with at least 4,096 allocated IR variables and no fork or map sites. It passes their free variables as parameters and leaves the surrounding loop in place. Use `s3 stages -o target/stages` for all six optimized stages. Both bootstraps still use rustc. The native emitter shares identical typed list initializers across generated functions. The standalone compiler shares literal source arrays across alternatives and copies them on mutation. Full compiler self-hosting remains open.

### Conditional updates and indexed rows

A conditional store can leave an operand on the skipped path. When the next instruction is the built-in `//`, both paths discard their current line. The partial evaluator can join compatible bindings there and compile the remaining instructions once. It preserves the condition flag, outer frames and effects. A visible replacement for `//` can observe the operands, so it prevents this shortcut.

The [compiler regression](core/src/bend/pe.rs) uses eight conditional list stores. The previous compiler emitted 256 copies of the final write in its intermediate representation. The updated compiler emits one. This also keeps the byte-encoding loops in the Slang assembler from being specialized repeatedly for the same continuation.

The [row inheritance example](examples/standalone-inherit.s) selects a packed parent row, splits it, changes a cell and installs the joined row. The compiler resolves the index separately on each branch and emits the corresponding result. This applies to materialized lists with known contents and indices, including negative indices. A missed read preserves the destination and a missed write preserves the list. Copies retain their original contents. The compiler still rejects unresolved list accesses.

The [live row example](examples/standalone-fill.s) counts words, fills one cell per word, then writes a marker at the next index. The Slang ELF stage copies the literal data to writable stack space. It normalizes negative indices once and checks each access with an unsigned comparison. A read outside the row retains the previous integer destination or prints `404` for a fresh name. A write outside the row has no effect.

Standalone accepts signed 32-bit cells and fixed-width packed rows. A lookup can supply a later write, a source index or a destination index. The compiler retains the source snapshot at the time of the read. Updating that list afterward leaves the saved value intact. Indices can also come from `argc~`, a field count or a checked decimal input. Scanned indices can include a constant offset.

The [transfer example](examples/standalone-transfer.s) follows the same read, split, update, join and install sequence as `inherit` in [walk.s](core/src/bend/walk.s). It counts words on three input lines to choose the child, column and destination. The first lookup maps child 1 to parent 0. The program copies `0000 0100`, replaces column 0 with `0680`, installs the result at state 2 and prints that state.

```sh
s3 standalone examples/standalone-transfer.s -o /tmp/transfer
printf 'a\n\na b\n' | /tmp/transfer
# 0680 0100
```

Each packed cell is four ASCII hexadecimal characters. A single space separates cells in a record. All records in the table must have the same width, including the saved destination on a possible miss. Initialize that destination explicitly, as in `{0000 0000} base@`. The usual `404` fallback has the wrong width. Lists of canonical integers use the numeric layout. A numeric result can be printed or used as an index. Packed results preserve case and leading zeros.

The compiler lays out up to 4,096 words per list and 128 recorded updates per snapshot, with 64 KiB of total word storage. The Slang ELF stage emits checked selections and copies over that storage. It streams the final row in batches of 128. A counted loop records its body once. Rebuild existing standalone stages before using `rowloops`.

The [nested loop example](examples/standalone-row-loops.s) takes two counts from stdin. The first line controls how many states inherit their parent's current row. The second controls how many pairs from a shared edge list apply to each state. Each iteration starts with a fresh copy of the selected parent. The reverse cursor starts at twice the pair count and moves back two positions per iteration. This gives the first occurrence of a repeated label the final write.

```sh
s3 standalone examples/standalone-row-loops.s -o /tmp/rows
printf 'a b c\n\n' | /tmp/rows
# 0000 0100 0200
printf 'a b c\nx y z\n' | /tmp/rows
# 0700 0880 0200
cargo test -p s3-cli --test standalone native_nested_row_loops
```

Here the third cell comes from state zero through state one. Pairs one and three target column zero. Pair one installs `0700` over `0680`. Save the outer index before entering the inner loop, since `n~` can change. The compiler checks the count, cursor, recursive arguments, returned row and unchanged captures. It rejects extra output or an unproven cursor. The example uses fixed tables and one shared edge list. The [native sparse planner](#native-sparse-planner) handles different input lines through a dedicated Slang emitter.

For a loop like `{ -7 xs n~ l= } mark$` with an argument or field count, the compiler checks the whole loop including the recursive arguments and returned list. The assembler fills the smaller of the count and row length with one `rep stosd`. A shifted index or extra output fails this check.

```sh
target/release/s3 standalone examples/standalone-fill.s -o /tmp/row-fill
printf 'a b\n' | /tmp/row-fill
# -7 -7 99 40
cargo test -p s3-cli --test standalone live_list_indices
```

```sh
cargo build --release -p s3-cli
dir=$(mktemp -d)
time target/release/s3 stages --standalone -o "$dir"
target/release/s3 standalone examples/standalone-inherit.s -o "$dir/seed"
target/release/s3 standalone --stages "$dir" examples/standalone-inherit.s -o "$dir/staged"
cmp "$dir/seed" "$dir/staged"
"$dir/staged"
"$dir/staged" parent
```

The two outputs are `0200 0480` and `0480 0100`. The timed command starts from an existing release seed and builds all six standalone stages on Linux x86-64.

### Variable-length signed input

Use `--i32-input` when every field on the input lines is a canonical signed 32-bit decimal integer. This explicit input contract lets the compiler store a split field in one word without changing the spelling of text cells. The [example](examples/standalone-columns.s) reads destination indices, values and an initial row. Its loop runs once per index. A missing value keeps the initialized zero, a negative index counts from the end and an out-of-range write leaves the row alone.

```sh
target/release/s3 standalone --i32-input examples/standalone-columns.s -o target/columns
printf '1 3 -1 0\n-4 7 11 -20\n1 2 3 4 5\n' | target/columns
# -20 -4 3 7 11
cargo test -p s3-cli --test standalone signed_input_rows
target/release/s3 stages --standalone -o target/column-stages
WALK_STAGES=target/column-stages python3 tools/llvm/native_columns.py
```

The [shared reader](tools/llvm/fields.S) accepts Unicode whitespace, empty lines and an unterminated final line. A leading plus, leading zeros, negative zero, malformed UTF-8, nonnumeric fields, integer overflow or a 32,769th field on one line exits with status 2 before row output. The program can read up to eight leading lines. Their lengths are independent. Rebuild older stage directories before using `--stages DIR --i32-input`.

The [row compiler](core/src/bend/standalone/indexed.rs) keeps leading rows immutable. It copies their live cells into independent snapshots before entering loops. Up to eight snapshots can be live together. The [Slang assembler](core/src/bend/elf.s) loads their lengths from the frame for reads, writes, fills and joined output. The input frame and workspace reserve about 2.1 MiB of stack together. The existing limits on literal storage still apply separately. Appending to an input row remains unsupported.

The [checker](tools/llvm/native_columns.py) compares 256 deterministic updates against both Slang and an independent calculation, exercises all eight slots and compares seed and staged bytes. The [CLI regression](cli/tests/standalone.rs) also supplies parent IDs and reverse edge pairs to the nested fallback example, tests the 32,768-field boundary and checks invalid inputs.

### Streaming successor rows

The [successor example](examples/standalone-successors.s) uses one index per state on the first line. Each iteration reads a new row, selects a successor and stores it in the output list. Missing columns retain the example’s default of −1. Rebuild compiled stages after updating the reader.

```sh
target/release/s3 standalone --i32-input examples/standalone-successors.s -o target/successors
printf '0 1 -1 2\n4 3\n6 5\n7\n0\n' | target/successors
# 4 5 7 -1
cargo test -p s3-cli --test standalone streaming_rows
```

A streaming program can have one to seven leading lines. One counted outer row loop owns the reader and consumes one line per iteration. The eighth slot holds the current row. The decoder saves its position and unread bytes between calls, so the final newline suffices even if the writer keeps the pipe open. At EOF further reads yield empty rows. The current row is copied after each read, before any nested edge loop. Memory for the reader stays fixed as the number of states grows.

The compiler rejects a second read in the loop, a later top-level read or a plan that drops or duplicates the streaming operation. The [checker](tools/llvm/native_columns.py) runs the original `readrow$` from [walk.s](core/src/bend/walk.s) in the interpreter and compares the selected successors for all widths from 1 through 256. The native example projects one value from each row. For random access after input, use the retained form below.

### Retained successor rows

The [graph example](examples/standalone-graph.s) uses the `readrow$` body from [walk.s](core/src/bend/walk.s) unchanged. It fixes the row width at three, reads a list of state IDs and a list of columns, then reads one successor row per column request. Once all rows are available, it answers queries in the requested order. Negative indices count from the end. A missing state uses the example’s zero row and a missing column keeps −1.

```sh
target/release/s3 standalone --i32-input examples/standalone-graph.s -o target/graph
printf '2 -2 0\n1 1 2\n1 2 3\n4 5 6\n7 8 9\n' | target/graph
# 8 5 3
cargo test -p s3-cli --test standalone retained_input_rows
```

The compiler checks that the loop starts with an empty list, measures and appends the same input line, and preserves its captures. A failed width comparison prints the program’s literal diagnostic and uses its exit code. The [Slang assembler](core/src/bend/elf.s) reuses the streaming decoder and checked list operations. It reserves an additional 2 MiB on the stack for one immutable table. A table exceeding 524,288 signed cells exits with status 2 before the first row read. The existing limit of 32,768 fields per leading line also bounds the number of rows.

For the constant-width form, widths range from 1 to 256. A lookup requires a fallback row of the same width followed by a whitespace split. The compiler retains numeric cells only. Reading raw line text back and carrying additional live lists through the append loop remain unsupported. Rebuild older stage directories with `s3 stages --standalone`. The [column checker](tools/llvm/native_columns.py) compares 33 generated tables at 11 widths with the interpreter and independent indexed reads, then queries a full 2,048-by-256 table in reverse order.

### Graph heads

[The heads example](examples/standalone-heads.s) uses the reader from [walk.s](core/src/bend/walk.s). Each state selects one successor. Its index replaces the previous head at that successor, leaving unseen heads at -1. For the input below, states 0, 1 and 3 all select successor 1. State 3 wins.

```sh
target/debug/s3 standalone --i32-input examples/standalone-heads.s -o target/heads
printf '2\n0 1 0 1\n1 3\n0 1\n3 2\n0 1\n' | target/heads
# -1 3 -1 2
cargo test -p s3-cli --test standalone retained_input_rows
```

The checked reader may append the loop index or a signed 32-bit integer literal to independent, initially empty lists after the row append. Each live snapshot uses one of eight 32,768-word slices. The Slang assembler writes each seed inside the same read loop. Copies share the input read and have separate storage for subsequent updates. The successor table stays immutable. A later loop can update one destination list.

Rebuild older stages for the new `seed` operation. Run `target/debug/s3 stages --standalone -o target/column-stages` and then `S3=target/debug/s3 WALK_STAGES=target/column-stages python3 tools/llvm/native_columns.py` to compare both builds and exercise all widths.

### Graph chains

[The chain example](examples/standalone-chains.s) uses the same input as the heads example. The first store saves the previous head at the current state. The second store replaces the selected head. On the example above the sibling links are `-1 0 -1 1`, so the chain for successor 1 runs from 3 to 1 to 0. Both writable lists start from the same empty seed and use independent storage.

[The links example](examples/standalone-links.s) retains both outputs and reads them in a later loop. The 2,467-byte image builds both lists once, then follows the latest head to its predecessor. The sibling destination stays write-only during construction. Both outputs are immutable afterward.

[The key probe](examples/standalone-probe.s) inserts an integer key line between the width and column lines. It checks the two newest candidates for each bucket and returns the newest equal key’s state or -1. A match deeper in the chain is outside this probe. The Slang assembler selects between numeric values only when both arms are free of statements. This preserves side effects by rejecting unsupported branches.

```sh
target/debug/s3 standalone --i32-input examples/standalone-probe.s -o target/probe
printf '2\n7 8 9 8\n0 1 0 1\n1 3\n0 1\n3 2\n0 1\n' | target/probe
# -1 3 2 3
```

The 3,268-byte probe matched the interpreter and independent indexing across widths 1 through 256. A separate 32,768-state case checked alternating keys in a single bucket. Rebuild external stages with `s3 stages --standalone` for seeded lists, key selection and computed diagnostic exits. These operations require an `elf2` acknowledgment before the compiler accepts the image. Set `PREVIOUS_STAGES` to a pre-acknowledgment stage directory alongside `WALK_STAGES` in the column checker to exercise stale-stage rejection and output preservation.

### Complete partition lookup

[The complete search](examples/standalone-groups.s) shares `lookupgroup$` with [walk.s](core/src/bend/walk.s). Supply the width, stored integer keys, requested keys, column indices and successor rows. Each selected successor identifies a bucket. The search returns the newest matching state or -1. Here the four states all select bucket zero. The first request must pass three other keys and the last exhausts the chain.

```sh
target/debug/s3 standalone --i32-input examples/standalone-groups.s -o target/groups
printf '1\n5 6 7 8\n5 6 8 9\n0 0 0 0\n0\n0\n0\n0\n' | target/groups
# 0 1 3 -1
```

At iteration `n` the head is -1 or an earlier state. The compiler checks that the sibling at `n` receives the previous head from the same bucket before that head becomes `n`. It requires a shared count, identity indices, unchanged captures and the same chain for both projections. Each traversal step therefore decreases a nonnegative index or reaches -1. The Slang assembler emits a backward jump with constant stack space. Missing key cells retain the script’s zero default.

[Composite lookup](examples/standalone-signatures.s) uses entire signed rows as keys. Supply a width, query row indices, bucket column indices and one row per column index. Use canonical decimal fields separated by single spaces. Each query compares its row against candidates in the selected bucket. Width two supports signed weight pairs. Longer rows distinguish ordered successor classes, including rows differing only in the final component. The assembler requires the `elf4` response for this operation.

```sh
target/debug/s3 standalone --i32-input examples/standalone-signatures.s -o target/signatures
printf '2\n0 1 2 3\n0 0 0 0\n0 -1\n0 -2\n0 -1\n0 -3\n' | target/signatures
# 2 1 2 3
```


The 2,568-byte Linux x86-64 executable matched Slang and an independent reverse search across widths 1 through 256. A separate native check reached the oldest key and exhausted a 32,768-state chain. Rebuild external stages with `s3 stages --standalone` for the `elf3` acknowledgment. The integer specialization covers the search itself. The hosted partitioner uses the same Slang routine with composite keys, inserts only on a miss and reuses the returned group otherwise. The freestanding refinement helper still handles full weighted partitions separately.

### Ordinary Slang partitioning

[The partition program](examples/standalone-partition.s) accepts a width, a line with one signed integer per state, then one row of signed integers per state. The second line determines the row count. Use canonical decimal input with one space between cells. Output IDs start at zero and follow first occurrence order.

```sh
target/debug/s3 standalone --i32-input examples/standalone-partition.s -o target/partition
printf '2\n0 1 2 3 4\n0 -1\n0 -2\n0 -1\n0 -3\n0 -2\n' | target/partition
# 0 1 0 2 1
S3=target/debug/s3 python3 tools/check_partition.py
```

The first loop saves the old head of each bucket before inserting the row. The second starts from that saved link, so a row cannot match itself. A match reuses the earlier ID. A miss reads the still-empty final cell through index -1 and consumes the next ordinal. The compiler checks that both branches update the same destination at the same index. The counter starts at zero, increments once on equality with the sentinel and stays unchanged on the other branch. The Slang assembler returns a snapshot of the old counter.

The bucket is the Euclidean remainder of `257 × first + second + last` by the state count. A missing second cell defaults to zero. A two-cell row uses its last value twice. This is a filter. The search compares every cell, including the interior of a wide row. Many distinct rows with the same three sampled cells can still cause quadratic search work. The compiler accepts up to 15 added signed cells and an integer multiplier with magnitude up to 65,535. It proves the divisor is the enclosing loop's positive trip count before emitting a signed 64-bit divide. Rebuild external stages for `elf5` conditional counters and `elf6` wrapped indices.

The [checker](tools/check_partition.py) verifies bucket heads directly and compares group IDs with independent first occurrences. It also feeds each refinement round to the general executable, checks ordered transitions against interpreted [walk.s](core/src/bend/walk.s) and the specialized stage, and exercises the exact fallback on two 1,024-state chains. Python supplies the next round's signatures during this test. The specialized stage still runs the entire algorithm in production.

Local median milliseconds including launch and I/O for 4,096 three-cell rows with 2,048 distinct keys, one warmup and 11 alternating trials. Both programs use the same compiler. Every trial checks all output IDs.

| Rows | First cell only | Three sampled cells |
|---|---:|---:|
| Distinct first cells for distinct keys | 0.930 | 1.006 |
| Shared first cell | 132.252 | 0.994 |
| Shared first and last cells | 131.027 | 1.125 |

### Runtime graph widths

The [runtime example](examples/standalone-width.s) accepts the width as a single canonical integer on the first line, then the state indices, column indices and rows. The width is an unchanged loop capture. A width outside 1 through 256 or more than 524,288 total cells returns status 2 before reading the table. A row with the wrong number of cells uses the program’s own failure path.

```sh
target/release/s3 standalone --i32-input examples/standalone-width.s -o target/width
printf '3\n2 -2 0\n1 1 2\n1 2 3\n4 5 6\n7 8 9\n' | target/width
# 8 5 3
cargo test -p s3-cli --test standalone runtime_width
```

A missing row must default to empty text. The compiler combines the subsequent split and cell lookup, so either a missing row or a missing column keeps the scalar fallback. Both indices are normalized and checked before calculating the offset. The runtime form supports indexed reads from an immutable matrix. Rebuild the stages before running `WALK_STAGES=target/column-stages python3 tools/llvm/native_columns.py`. The checker compares one executable against Slang and independent indexing for all 256 widths.

### Measuring bootstrap memory

Run `python3 tools/llvm/bench_memory.py` on Linux after a release build. Set `S3` to a second compiler executable and repeat on the same checkout. The benchmark measures peak resident memory separately for strict Slang generation of the ELF assembler and for rustc compiling the result with one codegen unit. Compare each process independently.

Branch joins reuse successful merge probes and move unique statements. Cached function exit states retain bindings and release the emitted statements. The fusion pass counts reads only for eligible maps. For large scalar programs the compiler can extract closed branch bodies of at least 48 statements into helpers, with at most 96 parameters and 96 outputs. This trades more small functions for smaller individual functions during Rust compilation.

### Byte walks through slangc

The Linux x86-64 compiler accepts all six `examples/byte-*.s` sources directly. Starting with a working Slang builder, compile and run a weighted scan from the repository root.

```sh
sh tools/rebuild.sh target/front/slang-build target/final --builder
target/final/slangc < examples/byte-rating.s > target/rating &&
    chmod +x target/rating
printf '6162616261\n' | target/rating
```

The line represents `ababa`. [byte-stream.s](examples/byte-stream.s) prints the successive cursor and state pairs `3 3` and `5 3`. [byte-score.s](examples/byte-score.s) reports two matches and a score of −4. [byte-rating.s](examples/byte-rating.s) prints 14. A malformed line prints `invalid hex` and exits 65 in the rating program.

[The reader](core/src/bend/walk-tables.s) takes five literal lists in order for hex labels, base offsets, destinations, fallback parents and stop bits. The names are chosen by the program. Optional numeric lists such as weights go through the ordinary list emitter. The input is a literal binding or one hex line. Inside a script, `\byte_walk` reads and updates the same two distinct numeric bindings. A failure preserves both. The source may ignore the status, exit with a constant code or call a previously defined handler. [byte-resume.s](examples/byte-resume.s) uses the status of `byte_hist` to distinguish malformed hex from an invalid offset. The compiler uses the same validation for both operations and rejects a reference to the histogram result. General histogram text production remains outside this profile.

The [emitter](core/src/bend/loop-emit.s) shares one decoded input and one read-only table across calls. It reserves eight of the 32 list banks for a line of up to 16 MiB decoded. Literal input stays in the image. Each state has 256 cells. The high bit marks a stop and the low seven bits identify the destination, limiting this representation to 128 states. Cyclic parents and out-of-range destinations fail during compilation. Explicit edges override inherited edges, with the first duplicate winning. The sparse planner described below remains separate.

For a whole-process comparison at `cad3fd1`, feed [byte-count.s](examples/byte-count.s) either `00` repeated 262,144 times or `6162` repeated 131,072 times, then a newline. The first input has no hits and the second has 131,071. Median elapsed times on CPU 2 were 4.683 and 4.098 ms for Slang versus 5.390 and 5.286 ms for a Rust 1.90 reference built with `-C opt-level=3`. The reference read one line, checked and decoded hex pairs into a vector and counted overlapping `aba` windows. LLVM unrolled the 24-bit comparisons four ways. Its x86-64 code combined word and byte loads for each comparison. Slang used a byte lookup and stop-bit test. Each median covers 11 alternating runs after three warmups, including launch, pipes, decoding and output. The timing ranges overlap. These results do not isolate the scan loop.

### Freestanding byte scans

[walk.s](core/src/bend/walk.s) assigns columns to the used bytes, reserves column zero for missing bytes when needed and orders states so each fallback row precedes its descendants. A cycle leaves the queue incomplete and stops compilation. Slang builds each row from its parent and applies explicit transitions backwards so the first duplicate label wins. It emits each target as a little-endian word with the stop flag in bit 15. Rust verifies dimensions, class separation, dependency order, target bounds and stop flags before appending the input. For counted scans, a second call to `walk.s` selects row offsets or state IDs, encodes one replacement word per state and packs signed weight pairs. Rust checks those results against the source updates and substitutes the words in the table. The compiler caches the plan per loop across branches and verifies each starting cursor separately. Both `walk` and `elf` have new input modes. Rebuild older stage directories with `s3 stages --standalone -o target/stages` before using `--stages`. The planner runs at compile time only.

```sh
target/release/s3 standalone examples/byte-walk.s -o target/walk
target/walk
rustc -O tools/llvm/bench_walk.rs -o target/bench-walk
target/bench-walk target/walk
```

[The example](examples/byte-walk.s) finds both occurrences of `aba` in `ababa`. It prints offset and state pairs `3 3` and `5 3`. Each scan resumes from the preceding pair. End of input leaves the cursor unchanged on subsequent calls. The executable shares one copy of the input, a 256-byte byte-to-column map and the transition rows across all calls.

[byte-stream.s](examples/byte-stream.s) reads one hex line from standard input. Compile it once and supply a different sequence on each run.

```sh
target/release/s3 standalone examples/byte-stream.s -o target/stream
printf '6162616261\n' | target/stream
printf '616261ff\n' | target/stream
```

The first line produces `3 3` and `5 3`. The second produces `3 3` and `4 0`. The program prints **each advancing cursor**, including the final miss or partial match. An empty or invalid line prints nothing. The compiler recognizes the strict `pos~ prev~ >>` guard, the pair print and the tail call with the updated cursor. It emits a loop with constant stack use. The same form also works with embedded input. A fixed sequence of calls instead prints one pair per call, even at end of input.

The [input decoder](tools/llvm/walk_input.S) reads in 4 KiB chunks and validates the entire line before scanning. It accepts either hex case, strips trailing carriage returns and stops at the first newline or EOF. Linux `mmap` reserves space for up to 16 MiB of decoded bytes. This is a single buffered line, so do not rely on subsequent lines remaining unread. Invalid hex, an odd digit count, oversize data or an offset beyond the line leaves the cursor unchanged. Initialize both numeric destinations with the starting cursor and resume in place. The [counting loop](#counting-matches-in-native-code) supports an immediate failure exit on live `ow`.

The standalone profile accepts five constant lists, distinct numeric destinations, a constant starting offset and a valid starting state. Embedded input is limited to 1 MiB. The compiler retains up to 32,768 entries per constant column and limits the packed table to 524,288 cells. Invalid rows, cyclic fallback links, changing tables, unresolved starts and unsupported output forms fail compilation. The [machine](DATA.md#sparse-byte-loops) can also handle dynamic tables and validate individual rows as it reaches them.

The compiler visits children after their fallback row, copies its transitions, then applies explicit labels. Earlier duplicates win. All absent bytes share a column. Each little-endian 16-bit entry contains a state ID and a stop bit. The [Slang assembler](core/src/bend/elf.s) selects a four-byte effective-address instruction for strides 2, 3, 5 and 9, and a multiply otherwise. The [reference assembly](tools/llvm/walk.S) also supplies the benchmark loop.

The [benchmark](tools/llvm/bench_walk.rs) checks the loop bytes against the fixed byte-walk.s ELF and compares the cursor against optimized Rust. Both read the same packed table and a 1 MiB repeated prefix followed by a match. It alternates run order, omits a warmup and reports median nanoseconds per byte excluding startup and output. This measures one small transition table. Measure FlatsDB construction and repeated queries separately with `python3 tools/bench_flats_patterns.py target/release/s3 --scans 5 --runs 7`.

### Counting matches in native code

[byte-count.s](examples/byte-count.s) counts overlapping occurrences of `aba` and prints once. Build it on Linux x86-64 and send a hex line to stdin.

```sh
target/release/s3 standalone examples/byte-count.s -o target/hits
printf '6162616261\n' | target/hits
printf '61626161\n' | target/hits
```

The first line contains two hits. The second contains one hit and ends on a partial match. An empty line returns zero. The source checks `ow` immediately after the walk using `1 <--! //`. An invalid line or an offset beyond its end exits with status 1 before printing. Omit that guard to keep the walker's unchanged cursor on failure, which terminates this loop with zero hits.

To give hits a score, replace the final `hits~ >` with `hits~ 3 * =~ 7 - =~ >`. The same count can select a script and feed its arithmetic, with one read and one pass over the input.

```s
{hits~ 7 * =~ >} high$
{hits~ 1 + =~ >} low$
hits~ 2 >>= high.? low.! //
```

To count several accepting states, use a numeric column with positive entries for the selected stops. Replace the example's `record$` definition with the following.

```s
{0 hit@ stops state~ hit \[l] {~hit~} 0 >> hits;? //
 scan..} record$
```

The verifier requires zero initial totals, a strict progress test and a tail call carrying the updated cursor. Each update must be independent. A state equality or positive mask entry can select an integer increment. A predicate selecting a reachable non-stop fails compilation because an unfinished suffix can reach it. A failure guard immediately after `\byte_walk` can exit with a constant status from 0 through 255. It may first print one literal message (up to 4,096 bytes including output formatting). Malformed hex and a starting offset beyond the decoded line take this same branch. For a computed status with or without a literal message, use `argc~ <--! //` or calculate an invariant before reading input. For example, put `argc~ 256 % =~ 3 * =~ 17 + =~ status#` before `input <_` and `status~ <--! //` after the walk. The failure path uses the low exit byte. Only range-checked integer scaling and offsets of the argument count modulo 256 are supported here. A handler can also return the pre-scan cursor, as in `prev~ <--`. Input validation precedes the first transition and the advancing cursor stays in bounds thereafter. Changing accumulators and per-hit I/O remain unsupported.

For one unit counter the compiler marks selected transitions with the top bit of each cell. For tables whose last row starts below 32,768 cells it stores the row offset in the remaining bits, removing a multiply or address calculation from each iteration. Larger tables retain state IDs. The Slang assembler emits `btr` and `adc` to add the bit directly to the count. At most one hit can occur per consumed byte. This bound feeds the same arithmetic checks as list reductions.

```sh
rustc -O --cfg tally tools/llvm/bench_walk.rs -o target/bench-count
target/bench-count target/hits
```

This benchmark checks the emitted loop against the reference assembly and compares it with optimized Rust on identical packed rows. Its sparse input has one final hit, and its dense input has 524,288 overlaps. It excludes hex decoding, process startup and output.

Run `python3 tools/llvm/bench_wide.py` from the repository root after a release build on Linux x86-64. It compiles unit and weighted chains at 4, 17 and 256 columns, including 128 and 129 states at width 256, where the last row crosses the offset limit. It reports table bytes and median end-to-end compilation time separately from loop timing. Set `S3` to select another compiler executable.

The runner validates the emitted loop bytes and checks sparse and dense totals against known answers. Both Slang and optimized Rust know the row width. Slang uses a four-byte shift for power-of-two widths from 4 through 256 when the table holds state IDs. This preserves the two-byte cells and all branch distances. The chain test repeatedly visits the final state on dense input. It measures dependent lookups with hot rows, not random access across the whole table.

### Weighted stops and two independent totals

[byte-score.s](examples/byte-score.s) counts overlapping matches and computes a signed score from the same input. Each entry into state 1 earns two points. Each entry into state 3 counts one match and costs three points. The last three letters of `ababa` reuse the middle `a`, so the visited stops are 1, 3 and 3.

```sh
target/release/s3 standalone examples/byte-score.s -o target/score
printf '6162616261\n' | target/score  # 2 -4
rustc -O --cfg weights tools/llvm/bench_walk.rs -o target/bench-score
target/bench-score target/score
```

The example uses a numeric list with one signed 32-bit weight per state. Set non-stop weights to zero because a partial match can leave the cursor at a non-stop at end of input. The compiler verifies zero pairs for inactive states. It accumulates both weights on every transition to avoid unpredictable branches. This adds loads on sparse scans. The wide benchmark includes mixed transitions over all 256 byte values. Set `WALK_BASELINE=1` when comparing an older compiler that always used conditional loads. Both 64-bit totals must stay in the machine's exact integer range even if every remaining byte contributes the largest absolute weight. Live input uses the 16 MiB decoded limit for this check.

For weighted loops with more than 256 states and over 32 KiB of classes, transitions and weights, the planner checks for equivalent states. The [Slang walk stage](core/src/bend/walk.s) groups states by both signed counter deltas, then splits each group by its ordered successor groups until stable. This handles cycles and inherited fallback transitions. Hashes select buckets and full signatures determine equality. After a budget of 1,048,576 transition visits, one final pass can split by raw target IDs. That fallback preserves correctness but may keep extra states.

The seed checks first-occurrence numbering, both deltas, every mapped target and every stop bit before packing representatives. A rejected partition leaves the table intact. The compiler remaps the initial state too. Scans exposing state IDs retain their original layout.

### Native walk stride

The standalone compiler accepts up to eight leading input lines. It keeps a field count per line and enough text for exact equality against literals of up to eight UTF-8 bytes. Longer lines cannot match a short literal, even if the prefix matches. Read the lines before branching on them. A program can compare counts, combine two counts with checked arithmetic, or print a pair in either order.

```s
mode <_ left <_ right <_
{~left~} aa /l aa a #l
{~right~} bb /l bb b #l
{~mode~} unit = a~ b~ >? // b~ a~ >! //
```

The [Linux x86-64 reader](tools/llvm/fields.S) retains unread bytes across newlines in a shared 4 KiB buffer. It carries UTF-8 decoding across reads and recognizes Unicode whitespace. Missing or invalid UTF-8 lines yield empty values. An input error or more than 4,294,967,295 fields per line exits with status 1. The reader stores summaries only. Arbitrary text retrieval and indexing into live input fields remain open.

[The stride check](tools/llvm/native_stride.py) extracts the actual `choose$` definition and mask handling from `walk.s`. One executable reads three lines containing the mode, width and stop mask. It recognizes `unit` and `weighted` and widths 1–256. The reader accumulates ASCII digits across buffer boundaries, allowing leading zeros and one optional leading plus. Slang checks the range after decoding the line.

```s
width <_
{~width~} 2 packed byte_le 2 <--! //
{~packed~} decoded byte_uint {~decoded~} links#
links~ 256 >> 2 <--? //
links~ 0 == 2 <--? //
links~ >
```

The compiler supports the checked `byte_le` and `byte_uint` pair for one or two bytes. Conversion must succeed on every path reaching the decode. The reader retains the integer and a failure marker, so the executable skips the intermediate hex string. Invalid stride headers exit with status 2. The executable prints the first field of the stage response. Zero denotes a compact offset stride. The native unit and weighted stages below also write the replacement cells.

```sh
cargo build -p s3-cli
python3 tools/llvm/native_stride.py
printf 'weighted\n32\n0 1 0\n' | target/native-stride/stride-live
```

The check compares the first output field with the full stage for all 256 widths in both modes and 40 larger regression cases. It also checks 1,024 cases around the stride cutoff, rejects 14 invalid headers and verifies the assembled reader bytes. It uses GNU as and objcopy for verification. The seed builds the image with an empty PATH. For comparison with separately compiled stages, run `target/debug/s3 stages --standalone -o target/fields-stages` and then `WALK_STAGES=target/fields-stages python3 tools/llvm/native_stride.py`. Building those stages still requires rustc.

### Native sparse planner

On Linux x86-64, `s3 stages --plan -o DIR` builds just `walk-plan`. The [Slang emitter](core/src/bend/plan.s) assembles x86-64 instructions with symbolic branches and passes one block to the [Slang ELF linker](core/src/bend/elf.s). The seed needs no external assembler or Rust compiler for this helper. It implements the planning protocol of [walk.s](core/src/bend/walk.s) separately. This does not compile arbitrary input loops from Slang source.

```sh
cargo build --release -p s3-cli
target/release/s3 stages --standalone -o target/stages
target/release/s3 standalone --stages target/stages examples/byte-walk.s -o target/scan-aba
target/scan-aba
WALK_STAGES=target/stages python3 -B tools/llvm/native_plan.py
```

The compiler selects `walk-plan` when present and otherwise sends the request to `walk`. The seed uses the interpreter. All routes use the same checks on the response. The native reader expects the compiler's internal format of unsigned decimal fields separated by single spaces, one LF per line, with EOF also accepted after the final number.

1. Read 256 presence bits, the parent IDs starting with root parent zero, and one stop bit per state.
2. Assign byte classes and build a parent-first queue from reverse sibling links. Reject cycles and graphs larger than 32,768 states or 524,288 dense cells.
3. Read each state's degree and up to 256 label/target pairs. Store the first explicit value per cell. Temporary bit 16 distinguishes an explicit transition to state zero from a missing transition, leaving bit 15 for the stop flag.
4. Visit states in queue order and fill only absent cells from their parent. Emit the class map, width, queue and little-endian rows in state order. No table bytes are written until validation finishes.

The [checker](tools/llvm/native_plan.py) compares 258 complete responses against Slang, independently checks every cell at the maximum layout and verifies invocation during staged compilation. On the development host a 12-state input with 256 edges per state took a median 0.499 ms through `walk-plan`, 6.128 ms through the compiled `walk` stage and 6.501 ms through the interpreter. These are nine rotating measurements after warmup including process startup and pipes. They measure compile-time planning only.

### Native unit walk

On Linux x86-64, the seed can build the unit specialization without invoking rustc, an assembler or a linker. The new file is a 1,603-byte freestanding ELF. Pass the directory containing the other stages to install it alongside them.

```sh
cargo build --release -p s3-cli
target/release/s3 stages --unit -o target/unit-stage
printf 'unit\n32\n0 1 1\n' | target/unit-stage/walk-unit
python3 tools/llvm/native_unit.py
```

The response contains `0`, `0000`, `2080` and `4080` on successive lines. The zero stride selects offsets of 0, 32 and 64. The last two have their high stop bit set. Decode a cell with `untag15` from [std/bytes.s](core/std/bytes.s).

The compiler specializes the Slang `choose$` definition from [walk.s](core/src/bend/walk.s) with the [unit input checks](core/src/bend/unit.s). It links the two successful stride outputs to a [bounded writer](tools/llvm/unit_cells.S) through [elf.s](core/src/bend/elf.s). The reader retains one byte per mask entry in this mode. Widths are 1–256, masks contain 1–32,768 fields, and every field must be exactly `0` or `1`. Bad headers and masks exit with status 2 before writing output. The writer handles short writes and interrupted system calls.

With `walk-unit` present, `s3 standalone --stages DIR` uses it for single-counter unit layouts. The compiler checks the stride and every returned cell before substitution. Set `WALK_STAGES=DIR` when running the Python check to verify the actual invocation and compare compiled images using the existing stage directory. The checker uses GNU as and objcopy to verify the embedded instructions.

### Native weighted walk

On Linux x86-64, `s3 stages --standalone -o DIR` installs four native helpers alongside the scan and elf stages. To add just the weighted helper to an existing directory, use the following commands. Building this helper from the seed requires no external tools.

```sh
target/release/s3 stages --weighted -o target/stages
printf 'weighted\n32\n0 1\n0 -3\n0 2\n' | target/stages/walk-weighted
```

The first three lines give the mode, width and binary mask. The last two lines are signed decimal columns with one value per state. The example returns stride `32`, cells `0000` and `0180`, then pairs `0000000000000000` and `fdffffff02000000`. Each pair stores the first signed 32-bit value followed by the second, both little-endian. The reader accepts optional signs and leading zeros. It checks overflow while accumulating each digit, including the asymmetric lower bound of −2,147,483,648. Invalid numbers or column lengths exit with status 2 before output.

The Slang selector in [walk.s](core/src/bend/walk.s) chooses the stride. The [reader](tools/llvm/fields.S) interleaves both columns into a bounded array, and the [writer](tools/llvm/unit_cells.S) emits the validated pairs after the cells. The Slang linker selects the weighted forms only for this stage. The compiler checks every returned value against the original weights. Directories without the helper continue to use `walk`.

```sh
python3 tools/llvm/walk_bytes.py
WALK_STAGES=target/stages python3 tools/llvm/native_weighted.py
WALK_STAGES=target/stages python3 tools/llvm/native_unit.py
```

The byte check compares both variants with GNU as and objcopy. Run it with `--write` after editing the assembly sources. The weighted check compares complete responses with the interpreter and an independent binary encoding. It also times nine alternating runs of each executable on the same 32,768-state request, including startup and pipe traffic, and checks that the staged compiler invoked the helper for both scoring and rating.

### Native weighted refinement

On Linux x86-64, `s3 stages --refine -o DIR` builds the `walk-refine` ELF from [refine.s](core/src/bend/refine.s). It shares [branch fixups and memory setup](core/src/bend/walk-start.s) and [decimal I/O and linking](core/src/bend/walk-finish.s) with the sparse planner. This is a specialized Slang emitter. The seed interprets [walk.s](core/src/bend/walk.s) and older stage directories can still use the hosted `walk` executable.

The compiler sends `refine`, the width, two signed 32-bit weight columns and a row of successor IDs for each state. The helper checks widths from 1 through 256, up to 32,768 states and up to 524,288 cells. It assigns IDs in first-seen order, comparing both weights initially and then each prior class and its ordered successor classes. Hash matches require a full key comparison. Each changing pass costs one visit per cell. When the remaining 1,048,576-cell budget cannot cover another pass, the last split uses raw successors and the prior class. The compiler independently checks both weights and every mapped transition before packing rows.

```sh
target/release/s3 stages --standalone -o target/refine-stages
WALK_STAGES=target/refine-stages python3 tools/llvm/native_refine.py
```

The [checker](tools/llvm/native_refine.py) compares all widths with Slang, exercises two chains that exhaust the budget after 64 splits and checks a maximum-size graph. A staged build must invoke the helper and match the seed image. A deliberately invalid merge must preserve the original 993 rows. Set `LEGACY_WALK` to a full build’s `walk` executable to include it in the timing comparison. On this host, 512 states in eight-state chains with 16 columns took 1.032 ms natively, 45.455 ms with the hosted helper and 52.174 ms through the interpreter. These are medians of nine rotating trials after warmup including startup and pipes. They measure refinement during compilation.

### Refinement timing

When every state has the same signed weight pair, every successor maps to the sole group. Both `walk.s` and the freestanding emitter stop after the weight pass in that case. The native partitioner also sizes its bucket mask from the state count. The clear loop and the index calculation share that mask. Every collision still requires an exact comparison.

Build the previous stage in a separate checkout with `s3 stages --refine -o OLD`. Set `REFINE_BASELINE` to the absolute path of its `walk-refine` when running the checker above. It alternates the two executables, checks every output ID and reports the median of 31 timed calls after warmup. The following local measurements include launch and pipe I/O.

| States × width | Weight layout | Previous ms | Updated ms |
|---|---|---:|---:|
| 4,096 × 64 | One common pair | 13.478 | 11.301 |
| 512 × 16 | Repeated chains of eight | 1.189 | 1.044 |
| 32,768 × 1 | Distinct pairs | 8.981 | 8.182 |

### Weighted scan timing

For the separate runtime comparison, build the six-state quotient of the 993-state weighted trie. The [loop benchmark](tools/llvm/bench_walk.rs) checks both totals against an independent result on every scan. It alternates order, warms up once and takes the median of 11 rounds of eight scans. Each scan reads 1 MiB. This times the assembly loop checked against Slang output and an optimized Rust loop on the same table, excluding compilation, process launch and file I/O.

```sh
S3=target/debug/s3 PYTHONPATH=tools/llvm python3 -c 'import bench_compact as b; b.build(b.ROOT/"target/compact.s", b.ROOT/"target/packed", 6, False)'
WALK_WIDTH=32 rustc -O --cfg wide --cfg weights --cfg compact tools/llvm/bench_walk.rs -o target/bench-compact
target/bench-compact target/packed 32 6
```

Multiply the reported nanoseconds per byte by 1.048576 for milliseconds per scan. Two local runs measured 3.889 and 3.852 ms for the Slang loop and 4.405 and 5.065 ms for Rust. The refinement changes affect compilation. These scan measurements describe one workload and do not measure the effect of those changes.

### Reproduce weighted minimization

Run on Linux x86-64 from the repository root. The optional compiled stages still use rustc during bootstrap.

```sh
cargo build -p s3-cli
target/debug/s3 stages --standalone -o target/refine-stages
S3=target/debug/s3 WALK_STAGES=target/refine-stages python3 tools/llvm/bench_compact.py
```

The benchmark checks every original state and byte against each emitted table, compares embedded and compiled stage output, checks the assembly loop against a 1 MiB recurrence and tests four starting states against the interpreter. For the prior exact-row compiler use `WALK_ROWS=34 S3=path/to/previous/s3 python3 tools/llvm/bench_compact.py`. For the original uncompressed compiler use `WALK_BASELINE=1`.

| 993 reachable states | Prior rows | Refined rows | Prior ELF | Refined ELF | Prior build | Refined build |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Inherited fallback rows | 34 | 6 | 3,397 B | 1,381 B | 448 ms | 838 ms |
| Distinct transition rows | 993 | 993 | 72,445 B | 72,445 B | 542 ms | 669 ms |

Build times are local medians of three debug-compiler invocations using embedded stages. The fallback scan measured 3.401 and 3.483 ns/byte respectively in this run. The demonstrated gain is image size. The distinct-row control uses 31 weight values. The additional control with 993 different numeric weights now passes. Beyond 64 distinct values the evaluator retains a missing-value check between the lookup and addition. The standalone compiler recognizes that exact check when the state indexes a complete numeric column and every delta fits a signed 32-bit word. A short column or fractional delta still fails compilation.

In the current run the fallback example emitted 1,387 bytes for six rows. Both distinct controls retained all 993 rows and emitted 72,451 bytes each. The checker inspected every transition and both weights, compared seed and staged images, and checked three input streams against Slang for the distinct-weight case.

Print either total, print both in either order, or replace the final line with `hits~ score~ - =~ >` or `hits~ score~ >> {win} >? {loss} >! //`. These continuations reuse the saved totals. The benchmark checks both results, verifies the loop bytes against [walk.S](tools/llvm/walk.S) and times the scan alone against optimized Rust on the same tables.

[byte-rating.s](examples/byte-rating.s) reads one line and computes a rating from both saved totals. It defines `{{invalid hex} > 65 <--} bad$` and calls `bad.! //` immediately after the walk. On success the final calculation is

```
hits~ 3 * =~ bonus#
score~ 2 * =~ penalty#
bonus~ penalty~ - =~ >
```

```sh
s3 standalone examples/byte-rating.s -o target/rating
printf '6162616261\n' | target/rating  # 3 * 2 - 2 * (-4) = 14
printf '61gg\n' | target/rating        # invalid hex, status 65
```

Each operand can have its own exact arithmetic before addition, subtraction or multiplication. Sums and differences align binary fractions to a common denominator. Products multiply the denominators. The compiler rejects a calculation if it cannot prove the intermediate numerators fit the exact range. A result can feed further arithmetic or a branch without another scan.

### System queries

```sh
s3 standalone examples/standalone-clock.s -o target/clock
target/clock
```

The [Slang ELF stage](core/src/bend/elf.s) emits Linux x86-64 `clock_gettime` for `unixnow`, `unixms` and `monoms`, and `getpid` for `processid`. It checks the clock result before accessing the timespec and exits with status 1 on failure. The direct profile accepts up to eight ordered reads per path and one printed sum or difference. Each read can contribute −1, 0 or +1 times its value at each step. A canceled read still executes. The assembler accumulates contributions in R8 across syscalls. General file operations still require a hosted build. Full UTC calendar calculations on live time work with `s3 native --strict examples/time.s -o target/time`.

[standalone-elapsed.s](examples/standalone-elapsed.s) measures milliseconds. Back-to-back calls often print zero. Both calls run in the emitted program.

```s
std/sys.s.
monoms start#
monoms start~ - =~ >
```

The underlying commands `sys_unix`, `sys_unix_ms`, `sys_mono_ms` and `sys_pid` take an optional destination name and otherwise write to `=~`. [std/sys.s](core/std/sys.s) exposes stack-preserving wrappers. Rebuild compiled stages after updating the system query protocol.

### Native list and byte commands

The ordinary `s3 build` emitter generates direct machine helper calls for escaped list push, pop, read, write, length, deletion, snapshot and [byte walking](DATA.md#sparse-byte-loops). Unescaped commands keep replacement dispatch. The scan follows data tables without executing a Slang script per byte. This path still links the Rust machine.

Bend tracks `lcopy` as a snapshot of a known list or an existing list variable. In [standalone-snapshot.s](examples/standalone-snapshot.s) the source is discarded after copying and only the sum is used. The Linux x86-64 standalone emitter produces the same 283-byte ELF as [standalone-sum.s](examples/standalone-sum.s). The test compares every byte and runs both programs for several argument counts. General byte walking still requires the machine or browser. Freestanding table emission remains open.

### Integer list pipelines

[standalone-loop.s](examples/standalone-loop.s) takes the argument count as its length. The first map produces odd numbers and the second subtracts three.

```sh
target/release/s3 standalone examples/standalone-loop.s -o target/series
target/series a b c d
readelf -l target/series
objdump -D -b binary -m i386:x86-64 -Mintel --start-address=120 target/series
```

The four arguments produce `-2 0 2 4`. With zero arguments the printed line is empty. The same executable handles both cases.

```s
{n~ xs l} fill$ argc~ fill &&&
⟪xs…⟫ 2 * =~ 1 + =~ ⨝ odds into
⟪odds…⟫ 3 - =~ ⨝ shifted into
shifted line l/ {~line~} >
```

The [standalone lowerer](core/src/bend/standalone/series.rs) checks the generated loop's initial index, bound, appended item, increment, forwarded arguments and return paths. A regular zero-based range needs only a counter. Irregular numeric lists use signed 32-bit values embedded in the read-only segment. For example, replace the first line with `-7 2 -3 11 0 xs l`. Small constant programs may fold completely.

Supported streaming programs have one printed list per path. The input can be a constant list of up to 4,096 signed 32-bit integers or a recognized index fill with a fixed length or `argc~`. Each map must return one value per lane. The accumulator supports addition, subtraction and multiplication with a signed 32-bit literal or argument count on the right. The compiler proves a conservative magnitude bound of 2⁵³ for each intermediate so integer instructions preserve Slang's double arithmetic. An unproven bound, more than 128 arithmetic steps, an unsupported divisor or an unrecognized loop stops compilation. Fully folded small programs keep their existing scalar behavior.

The two maps above emit the same bytes as a single map computing `2 * =~ 2 - =~`. The [Slang assembler](core/src/bend/elf.s) emits one backward jump for the item loop and combines the multiply and displacement in `lea rax,[rax+rax-2]`. The complete image is 323 bytes with the current encoder. [Correlated operators](tools/llvm/lane-correlated.s) select one of two loops before iteration. Neither path builds temporary result lists.

The list writer uses a 4 KiB stack buffer, flushes every 128 items and retries interrupted and partial writes. Other write failures exit with status 1. Rebuild your stage directory with `s3 stages` before using `--stages` with this profile.

### A script choice per item

[standalone-selector.s](examples/standalone-selector.s) selects an operator for each index. A nested script applies it twice, first with 2 and then with 3. The compiler specializes both uses together. An index below three produces `i + 5` and any other index produces `i * 6`. The Slang ELF stage emits a single signed conditional move per iteration. The loop sums the selected values and divides by four. Five arguments print `15`.

```sh
s3 standalone examples/standalone-selector.s -o target/selector
target/selector a b c d e
```

[standalone-independent.s](examples/standalone-independent.s) tests the original index twice in one map. At index 3 the first script switches from addition to multiplication. At index 6 the second switches from addition to subtraction. The second test reloads the source index while the arithmetic uses the first result. Seven arguments give 70. Each additional compatible choice adds one selection to the same loop.

The conditional move evaluates both arithmetic alternatives. Each must be pure, bounded and derived from the same input lane. A single comparison can control multiple uses. [standalone-decisions.s](examples/standalone-decisions.s) feeds a first choice into a second comparison with a different threshold. The assembler emits two conditional moves in one loop. Five arguments give 38. Successive decisions share a linear sequence of prior results, with a 128-operation limit. Effects and unresolved script bodies remain outside this profile. Fixed reductions can still fold through the choice when the work fits the compiler budget.

[standalone-divergent.s](examples/standalone-divergent.s) chooses between two scripts with different inner selectors. The shared compiler pass replaces comparisons against their two known spellings with the original boolean tests. LLVM emits three numeric selects. The ELF assembler saves the enclosing selection registers while it computes each inner result. Both paths meet at one addition and the loop has one backward jump. Six arguments give 40.

### Fractional lists

[standalone-lanes.s](examples/standalone-lanes.s) prints signed quarter steps shifted by one eighth. Five arguments print `-0.625 -0.375 -0.125 0.125 0.375`. Lanes support exact binary offsets, scales and division by signed powers of two, including reciprocals such as `0.5`. A common power-of-two denominator up to 65,536 lets the loop keep integer numerators. The same proof applies to signed comparisons, sums, minima and maxima. A fractional product would need a changing denominator and remains unsupported. The list writer converts each result using SSE2 and checks the same decimal bound as scalar output.

### Numeric list reductions

[standalone-sum.s](examples/standalone-sum.s) sums the first n odd numbers. Try four arguments for 16, or none for 0.

```sh
s3 standalone examples/standalone-sum.s -o target/odd
target/odd a b c d
objdump -D -b binary -m i386:x86-64 -Mintel --start-address=120 target/odd
rustc -O --emit=link,asm,llvm-ir --out-dir target tools/parity/odd_sum.rs
```

[std/line.s](core/std/line.s) defines four words in Slang. Each consumes one list name, preserves the list and earlier stack values, and returns one number. An empty list gives 0 for `lsum`, `lmin` and `lmax`, or 1 for `lproduct`. On nonempty lists the first item initializes either extremum. The existing line words and arbitrary quotation `reduce` retain their original behavior.

The standalone backend accepts one final printed reduction over a supported numeric pipeline. Before printing, the result can feed addition, subtraction and multiplication with a signed 32-bit literal or `argc~` on the right. Each intermediate must remain exact. The map and result share the 128-operation budget. Rebuild compiled stages after updating the assembler.

[standalone-score.s](examples/standalone-score.s) ends with `odds lsum 3 * =~ 7 - =~ >`. Three arguments give 20 and zero arguments give −7. The extra arithmetic runs once in a single `lea` after the sum, adding five bytes to the executable.

The [recognizer](core/src/bend/standalone/fold.rs) checks the residual loop, including the length source, index, recursive arguments and result. It verifies the first and later iterations for each ordering of item and accumulator. It never selects an optimization from the spelling of a word. The embedded [Slang proof program](core/src/bend/proof.s) checks absolute addition and multiplication bounds before fusion, sum and product limits, and the decimal printing limit. It checks divisibility at the binary64 rounding boundary so 2⁵³ + 1 cannot pass as 2⁵³. Slang infers bounds from literal magnitudes and range lengths, applies the Linux argument limit, searches for the smallest exact grid and aligns two binary scales. Slang replays the assembler’s lane instructions to bound nested branches, checking each predicate and taking the larger arm magnitude before continuing. The Rust seed still lowers the expression tree and checks target instruction widths. The magnitude proof bounds the sum by count times maximum absolute item and the product by that maximum raised to the count. A conservative ceiling of 2²⁰ argument pointers covers the Linux x86-64 exec argument budget. Products that might exceed 2⁵³ are rejected even if a particular invocation would fit.

Irregular data streams through one register accumulator. For an arithmetic progression the compiler uses the endpoints and count, checking the empty case before computing the last index. The Slang assembler now derives slope and intercept directly from the checked operations. For integer coefficients it rewrites the sum of `2k*i + b` for indices 0 through n−1 as `n*(k*n + b-k)` when the coefficients fit. This removes the loop and division. Odd slopes, dynamic coefficients and coefficients outside signed 32-bit range use the endpoint calculation. Irregular sources and item-dependent choices use a loop.

On x86-64 with rustc 1.100.1 and `-O`, [the iterator](tools/parity/odd_sum.rs) also lost its loop but retained a zero test, two address calculations, a multiply, masking and additions. Slang's 283-byte ELF computes the result with a register move and multiply after setup. The handwritten Rust square uses the same arithmetic. This compares instruction sequences only. The [integration check](tools/llvm/integration.py) retains optimized Rust IR and assembly and compares output across five execution paths.

Run the [isolated microbenchmark](tools/parity/standalone.rs) from the repository root on Linux x86-64. It verifies the seven emitted bytes at compile time and compares every input from 0 through 2²⁰ before timing. All paths include the same indirect call. Startup and decimal formatting are excluded.

```sh
s3 standalone examples/standalone-sum.s -o target/odd-bench
rustc --edition=2021 -O tools/parity/standalone.rs -o target/compare-odd
target/compare-odd
```

### Decisions after a reduction

[standalone-choice.s](examples/standalone-choice.s) sums the first n odd numbers, subtracts seven and uses the score to choose the operator inside a nested script. Try the threshold and both neighbors.

```sh
s3 standalone examples/standalone-choice.s -o target/choice
target/choice a b       # score -3, add 3, print 0
target/choice a b c     # score  2, multiply by 3, print 6
target/choice a b c d   # score  9, multiply by 3, print 27
```

Use `==`, `<<`, `>>`, `<<=` or `>>=` with a checked reduction and a signed 32-bit integer or `argc~` in either order. Comparisons use the full signed result. Addition and multiplication also accept the scalar on the left. Subtraction still requires the reduction on the left. Two live reductions can also be compared directly. Exact binary fractional thresholds also work in either order.

[standalone-pair.s](examples/standalone-pair.s) compares the sum and maximum of the same mapped list. The assembler preserves the left result and its tested value in R10 and R11 while computing the right side. Each branch can reuse either result without rerunning its loop. The Slang stage selects the inverse jump from the signed comparison.

[standalone-float-guard.s](examples/standalone-float-guard.s) divides the live integer score by 3 and compares the rounded binary64 result with 2.1. The assembler emits SSE2 division followed by a floating-point comparison and keeps the integer score for the selected script. This path accepts a finite nonzero literal divisor on an integer reduction and a finite comparison literal on either side. The ordered SSE2 comparison rejects unordered pairs for all five predicates.

[standalone-real.s](examples/standalone-real.s) prints a live reduction after division by three, addition of 0.1 and a script choice. Try three arguments for `0.9199999999999999`.

```sh
s3 standalone examples/standalone-real.s -o target/real
target/real a b c
```

A fractional operand outside the exact grid starts a binary64 calculation. The assembler preserves source order and rounds after each addition, subtraction, multiplication or division by a finite literal. The divisor must be nonzero. A comparison can use a finite literal on either side.

[standalone-ordered.s](examples/standalone-ordered.s) divides each index by three, adds 0.1 and accumulates the rounded results in source order. The Slang assembler emits an SSE2 loop with a dedicated accumulator and no intermediate list. Empty sums start at zero and empty products at one. A rounded map must end in `lsum` or `lproduct`. Streaming rounded lists and comparing rounded items inside a map remain open.

[standalone-balance.s](examples/standalone-balance.s) combines two live reductions, then branches on the result. At least one input must already use rounded binary64 arithmetic. The assembler keeps the first value in xmm3 while computing the second, then adds, subtracts, multiplies or divides in operand order. Literal arithmetic and comparisons can consume this result. Both arms can reuse the value. Further nested pairs remain unsupported.

Strict native builds can predict a script above a runtime-sized line when its body is available in the known suffix. The same applies to `check` and `guard` with three available operands. The [byte library](core/std/bytes.s) uses these controls for canonical variable-length integers. Strict compilation of the complete database still encounters conditional operations with an unresolved stack shape.

The [decimal conversion code](tools/llvm/decimal.S) uses exact integer remainders and unequal rounding margins at powers of two. It emits the shortest round-tripping digits in ordinary decimal notation, prefers the closer candidate and rounds a decimal tie upward in magnitude. Both zeros print as `0`. Nonfinite results print as `inf`, `-inf` or `NaN`. The Slang assembler embeds the instructions directly. The [independent check](tools/llvm/decimal-check.rs) verifies those bytes and compares 50,000 inputs with the seed formatter. Only the test requires a separate assembly step.

[standalone-fraction.s](examples/standalone-fraction.s) divides a checked integer score by eight. For a final division by a positive power of two up to 65,536, the compiler can emit SSE2 binary64 division and decimal printing. For a divisor of 2ᵏ the compact conversion requires the numerator bound times 5ᵏ to stay below 2⁵³. Larger scalar bounds use the full decimal converter. The empty input prints `-0.875` and three arguments print `0.25`. General floating-point lanes remain open.

[standalone-dyadic.s](examples/standalone-dyadic.s) carries a runtime fraction through addition, comparison and two alternative calculations. The compiler keeps the numerator in a register and tracks the denominator at compile time. Addition, subtraction and comparisons use a common power-of-two denominator. Multiplication by an exact binary literal and repeated division by powers of two can increase the denominator up to 65,536. Scaled literal coefficients must fit a signed 32-bit integer. Scalar constants such as `0.1` switch to ordered binary64 operations. Use [money](README.md#money-in-minor-units) for decimal amounts in hosted Slang.

The compiler resolves the script alternatives before execution and removes branches whose continuations are equal. The Slang assembler keeps the raw reduction in RBX and the tested expression in RAX. Either arm can reuse the tested value or resume from the raw result. When both results fit a common exact printing scale, the arms share decimal conversion, output and exit. The integer choice example occupies 319 bytes on Linux x86-64. Its one signed branch chooses between compiled arithmetic sequences. An unsupported alternative fails the build even if a particular invocation would skip it.

Rebuild `s3 stages` after updating. The [integration checks](tools/llvm/integration.py) compare embedded and compiled assembler bytes and run the example in the interpreter, strict native, strict LLVM and standalone profiles. [Browser tests](studio/web/test/library.mjs) use the same source in Studio and the site. LLVM strict mode covers the map. The reduction and control flow in that profile still run in its Rust host.


## Folding after input

The [native scalar pass](core/src/bend/constants.rs) tracks immutable numbers and booleans across input, bindings, straight-line calls of up to 32 statements, and matching branch results. It compares floating-point bit patterns at joins to preserve signed zero. Effectful statements remain subject to the ordinary liveness rules. Strict native, LLVM host generation and standalone share the pass.

`s3 build` and `s3 rs` save the initial deterministic state and keep looking for independent literal arithmetic after runtime operations. A chain such as `3 4 + =~ 2 * =~` can use a precomputed 14. The compiler checks up to 64 operations per chain. If arguments are pending, names or commands have been replaced, or the result slot is shadowed, the generated code uses the original operations. Use `--no-fold` to disable both the snapshot and this optimization.

Standalone compilation can also evaluate a fixed reduction inside a runtime branch when its inputs are known and the work fits the compile-time budget. Dynamic reductions still compile to native arithmetic or loops.

### Numeric loops and complete refinement

```sh
target/debug/s3 standalone --loops examples/standalone-refine.s -o target/refine
printf 'refine\n1\n2 2 2\n3 3 4\n1 \n2 \n2 \n' | target/refine
S3=target/debug/s3 python3 tools/check_refinement.py
```

[The ordinary program](examples/standalone-refine.s) reads the production walk protocol. Supply the line `refine`, width, two signed weight columns and one row of ordered successor indices per state. The example prints 0, 1, 2. Equal weights initially group the first two states. Their successors have different weights, so the next round splits them. The program retains the previous class separately and projects up to 524,288 edges. After spending its 1,048,576-cell budget it splits by raw successor indices once. No intermediate rows cross the process boundary.

The [Slang compiler](core/src/bend/loops.s) combines the [scanner](core/src/bend/spans.s), [operand reader](core/src/bend/operands.s), [emitter](core/src/bend/loop-emit.s), [Linux runtime](core/src/bend/loop-runtime.s) and [linker](core/src/bend/loop-link.s). The reader interns the outer scope before script bodies and compares every byte on a name hash collision. Signed tag and value pairs stay in a list. Text operands refer back to the UTF-8 input. The emitter checks command eligibility, script order, tail calls, slot initialization and input aliases. The linker patches relative branches before publishing a single executable segment.

Use plain names, brace literals and single-quoted text for this profile. For example, `'λ ~name~' >` prints the tildes literally. A quoted script can precede its definition name. The reader rejects ambiguous tildes in script names and nested quoted text, where outer interpolation could change the source before the script runs. The diagnostic `--loops` reader shares [the program reader](core/src/bend/program.s) with `slangc`, including private declarations and unresolved-name checks. The installed `loops` stage has the packaged libraries. The earliest hosted diagnostic build only has the reader and vocabulary. Use `--stages target/front --loops` for programs with the library prelude. The source is data throughout scanning and never runs during compilation.

### Direct source to ELF

On Linux x86-64 the [Slang driver](core/src/bend/slangc.s) reads UTF-8 source from stdin and writes an executable to stdout. Start with an existing compiler or use the hosted CLI once to create one with `s3 stages --compiler -o target/seed`.

```sh
sh tools/rebuild.sh target/seed/slangc target/front
sh tools/rebuild.sh target/front/slangc target/second
sh tools/rebuild.sh target/second/slangc target/third
cmp target/second/slangc target/third/slangc
cmp target/second/check-imports target/third/check-imports
python3 tools/check_rebuild.py target/third/slangc --match-seed
```

From the repository root, an installed [Slang manifest compiler](tools/build.s) can build an executable in a single process. It accepts the manifest on stdin. A successful build writes the entire linked ELF to stdout. Use a temporary output so a failed shell redirection cannot truncate the working compiler.

```sh
target/front/slang-build < tools/compiler.sources > target/front/next.new &&
    chmod +x target/front/next.new && mv target/front/next.new target/front/next
cmp target/front/next target/front/slangc
target/front/slang-build < tools/build.sources > target/front/builder.new &&
    cmp target/front/builder.new target/front/slang-build
target/front/package < tools/compiler.sources > target/front/export.s &&
    cmp target/front/export.s target/front/slangc.s
```

Both executables use [the manifest reader](tools/package.s). Its output occupies the compiler's source list. The parser releases its scratch lists before the ordinary compiler reads that source. The source-only entry is now [a separate tail](tools/source-output.s). To build that tool by hand, feed the concatenation of `tools/package.s` and `tools/source-output.s` to `slangc`.

The launcher starts the tools and installs completed files. [Slang](tools/package.s) reads the [compiler](tools/compiler.sources) and [checker](tools/imports.sources) manifests. A lone `!` closes the source lists for [scan](tools/scan.sources) and [operands](tools/operands.sources). The [diagnostic emitter](tools/loops.sources) shares [the scope reader group](tools/scopes.parts) with the compiler. It takes command numbers and vocabulary from its input rows. An `&` entry reads an ordered group of plain source paths. The [reader](tools/reader.parts), [emitter](tools/emitter.parts) and [module](tools/modules.parts) groups keep the shared sections in the same order. Groups cannot contain directives or include other groups. Ordinary lines include source, `@` indexes the [vocabulary](core/src/bend/vocabulary.txt), `+` packs library bytes and `!` supplies the final entry call. The first vocabulary line lists reserved names, the second orders the emitter operations, and the remaining lines assign command numbers by position.

### Upgrading from the builder alone

```sh
sh tools/rebuild.sh target/front/slang-build target/next --builder
```

The previous builder reads [build.sources](tools/build.sources) and emits its successor. The successor builds itself. If those images differ, the installer uses the second image to make a third and requires the last two to match. The converged builder compiles `slangc`, the [source exporter](tools/package.sources), the import checker and three diagnostics from manifests. The exporter produces `slangc.s` for inspection and rebuilding. The installer publishes the files after every build succeeds.

[The installation test](tools/check_rebuild.py) inserts a harmless instruction into the emitter in a temporary checkout. Both upgrade routes must produce identical files after convergence. A missing source in the final diagnostic leaves the old installation intact. On CPU 2 at `113de89` the builder route took 182.682 ms against 221.570 ms from `slangc`, with two warmups and eight alternating timed installations per route. All eight output files matched.

On a default rebuild, the installer exports the source and compiles the first compiler and manifest driver from source. It compares a direct manifest build with the converged compiler and builds the checker and diagnostics directly. The [isolated rebuild](tools/check_rebuild.py) also rebuilds the manifest driver twice with an empty `PATH` and checks rejection of malformed input before any ELF bytes appear.

All five stage manifests select the scoped reader with [the core import](tools/core-prelude.s). The Slang builder includes it exactly once. The shell installer no longer edits generated source. The new compiler must reproduce itself before installation. If the seed emits a different first image, the next two images must match. A failed comparison or a stage that fails to compile leaves the installed files alone. The CLI seed and the Slang builder both package core and line. The embedded interpreter starts with the bundled core source so a local file cannot replace its compiler vocabulary. The compiler and diagnostic it builds use the ordinary core import.

The [builder](tools/package.s) uses named arithmetic and comparisons. A seed must understand `std/core.s.`, private bindings and file loads. For a seed predating the core prelude, first use the installer and sources at `27ca8c3` to build an intermediate compiler. The scanner, operand decoder, module reader, UTF-8 checks and binding stack use core words. The scanner still accepts decimal Unicode scalar values and the operand diagnostic accepts plain source bytes and vocabulary rows. Loading core for their implementations does not add core to the diagnosed input. Since this change `--plain` skips only the convergence check. It includes the prelude and produces a one-pass image for upgrading. A plain compiler built at `45c549a` passed both the normal upgrade and the two commands below. The installed diagnostic uses the [same prelude](tools/core-prelude.s) and packages the two libraries without an embedded vocabulary. The initial CLI diagnostic can compile scoped core programs. Use the installed diagnostic or `slangc` from a directory containing `std/line.s` for line programs. Reading a working library requires the native `byte_load` instruction.

The [reader profiler](tools/profile_reader.py) builds temporary counting compilers, then times the original executables separately. Supply the compiler and its adjacent `slangc.s` in each directory. The first source is the common workload. A different output image fails the timing check.

```sh
taskset -c 2 python3 tools/profile_reader.py target/optional/slangc target/front/slangc
```

On the source from `2a195e3`, both versions made 66,818 searches, interned 31,040 stems, copied 36,305 operand pairs and expanded no compound declarations. Separating commands from names, mixing the second byte and checking syntax on allocation reduced chain entries visited from 595,340 to 53,893 and bytes validated from 164,384 to 25,118. The compiler still compares full names on collisions. On CPU 2, 20 alternating measurements with two warmups gave medians of 31.842 ms and 23.919 ms at `94ad2db`, including process launch and pipes.

Comparing the reader migration with `52c9430` on the same compiler source gave 35.569 and 36.069 ms for identical ELF output. The ranges overlapped. Scanner rows matched `052578d` across 183 examples and compiler files. The isolated rebuild checks both signed endpoints and rejection of out-of-range and noncanonical decimal operands.

The raw seed diagnostic includes the prelude since `3e30723`. This packaging change is separate from the shared Slang reader. With `tools/bench_remainder.py --compile target/front/slangc.s` on CPU 2, the seed-only and updated compilers produced identical executables. Two runs gave median times of 45.481 versus 52.993 ms and 28.035 versus 32.139 ms respectively. Both runs had overlapping ranges. Track the cost of named arithmetic in compiler code as more files migrate.

With 61 alternating launches pinned to CPU 2, the previous and updated diagnostic medians for `17 >` were 0.480 and 0.557 ms. For `law-product-regions.s` they were 0.545 and 0.530 ms. Both include protocol input and numeric output. Removing the duplicate vocabulary gave no consistent speedup.

```sh
sh tools/rebuild.sh target/seed/slangc target/plain --plain
sh tools/rebuild.sh target/plain/slangc target/front
```

[The isolated test](tools/check_rebuild.py) runs the compiler binaries with an empty PATH. It compares all five packaged sources, two scoped rebuilds and example programs. It verifies Unicode scanner spans and operand records, requires a missing core import to fail, then compares diagnostic and direct builds of a plain program, the compiler, the emitter itself, a literal module, numeric frames and line programs. It also exercises the installer in all three modes and breaks the last stage to check that a failed install preserves existing files. Use `--match-seed` to compare the supplied compiler and its companion source with the rebuilt pair. For the full suite run `SLANGC=target/third/slangc python3 tools/check_compiler.py`. Without `SLANGC`, the suite starts with the hosted CLI seed and runs the installer.

Use a fresh output path. Shell redirection truncates an existing file before compilation begins. On rejection the compiler exits with status 2, writes a diagnostic to stderr and leaves stdout empty.

The freestanding loop profile has three byte operations. `data byte_stdin` replaces a list with the remaining bytes from the shared input cursor. `data byte_stdout` appends the contents to the output buffer, checking each value is in 0 through 255. A program using binary output sends its buffer to stderr on a nonzero exit. `data byte_load` replaces path bytes in the list with file contents. It uses Linux `openat2` beneath the working directory with symlinks disabled. It preserves unread stdin bytes.

### Numeric laws in slangc

Run the [variable divisor example](examples/law-remainder.s) from the repository root.

```sh
target/front/slangc < examples/law-remainder.s > target/front/gap.new &&
    chmod +x target/front/gap.new && mv target/front/gap.new target/front/gap
target/front/gap a b c
SLANGC=target/front/slangc python3 tools/check_compiler.py
```

The compiler checks a contiguous group of literal numeric scripts, one or more domains and promises, optional `requires` clauses and a numeric entry ending in the promised call and comparison. [Nested calls](examples/law-nested.s) resolve earlier definitions on an empty argument line. The checker follows up to 16 active scripts, including the root. Each has its own result slot and shares visible assignments with the caller. A write-only helper leaves the caller's result intact.

[Scoped code](examples/law-scoped.s) can precede the group and continue after the comparison. The two arms can print literals or use the standard [numeric choice](examples/law-choice.s) to feed a following word. The reader checks both arms and their result shapes. The final writer scan keeps the comparison if a proof input can also resolve to a memory binding. The script runs even when the comparison disappears. A counterexample or an empty guarded domain rejects the declaration. A valid declaration with incomplete coverage retains both arms and the runtime comparison.

[Several promises](examples/law-promises.s) can share a group. The key is the resolved numeric script, comparison and signed literal bound. Every declaration is verified. Matching regions can have different guards and axis orders. The verifier looks up a whole tuple in one matching region. A site with no declared key is rejected. In [the guarded example](examples/guarded-law.s) the narrow byte guarantee cannot justify the wider bound. The compact print pair shares a final comment marker. When the first guard misses, the first literal remains on the line and the second print consumes both.

[Repeated comparisons](examples/law-sequence.s) can reuse the same promise. A printed result may lead into another checked call through numeric assignments and arithmetic. A comparison can return a numeric choice. The entry reader resolves arithmetic from the installed core declaration when its operands fill the active line. Each later proof replays the original inputs, earlier calls and intervening writes over their common period. The executable still calls each script once. An uncovered tuple or a mixed read keeps that comparison and subsequent ones live. Earlier proofs remain usable. The same proof fuel budget covers the whole sequence.

[Choice feedback](examples/law-feedback.s) lets a numeric `if` feed a later checked call. The reader traces the selected arm and its continuation from the same records used for emission. [Nested choices](examples/law-paths.s) use the fresh result slot of each branch to locate the matching alternative and join. Replay follows each tuple's actual path and charges skipped branch records to the proof budget. Both replay and the final binding scan bypass temporary reader records between segments.

[Nested numeric frames](examples/law-frames.s) can pass arguments and return multiple results between checked calls. Replay links each emitted body once, including resets for private slots. Calls save the caller's position and end together. Each visit consumes proof work, even when the body is already linked. The final writer scan sees loads in all linked bodies. Both arms must resolve. A [guarded return](examples/law-returns.s) ends only the current numeric frame. The caller sees the returned values and every write before the exit. On a miss, replay continues through the later assignments. Named guarded scripts, unmodeled effects, missing evidence for a callee input or a mixed memory and numeric read keep the downstream comparison live.

In the example, `combine` and `shift` each have their own `:value`. The caller uses its original value after `shift` writes `seen`. The second call to `step.` receives 3, 5 or 7. Changing `missB` leaves the entire executable identical. Change `3 mod` to `4 mod` and the additional input reaches 9, outside the proven domain. With three arguments the executable prints `missB` followed by `10 5`. Both versions still execute the calls and writes.

[Optional results](examples/law-optional.s) replay the initial presence flag, prefix writes and selected tail. The first exit produces two values and the second adds a present zero. Their counts are 2 and 3 and their products are 6 and 0. Changing the divisor from 3 to 4 also reaches a list fold. Without explicit initialization the later comparison stays live. The compiler tracks each resolved list separately. For example, `2 row l 4 other l 1 row l 3 other l` gives the two folds independent inputs of 2 and 1, and 4 and 3. Unrelated scalar stores and indexed writes to another list preserve those inputs. A clear cuts off earlier writers. The first use scans the prefix backward under the shared work limit and caches the result. The verifier links the generated iterator body once and follows its arithmetic, first-item branch, index and return path under the shared work limit. It checks a seeded fold's presence slot too. An unknown call since the last clear, an indexed mutation in the root initializer, an unresolved alias or failing arithmetic retains the check. The native loop still executes. A skipped unsupported effect in a linked frame no longer stops replay. Resolving the entire source still precedes publication.

#### List writes in called frames

[The history example](examples/law-lists.s) appends a sample inside a numeric frame and sums a separate list of corrections. With three arguments the sample is 4. Adding two corrections of 1 and advancing again gives 7. The program prints `inside`, 7 and the history total 4. Replacing the unused word `outside` leaves the entire executable unchanged.

Change `:sample~ history l` to `:sample~ corrections l`. Now the sum includes the extra 4. The result is 11, the history is empty and the program prints `outside`. Changing that word changes the executable. The [compiler suite](tools/check_compiler.py) checks both outcomes against the interpreter for two complete input periods.

The [proof reader](core/src/bend/program.s) links each clear, append and indexed replacement to its resolved list. Replay keeps the initializer intact. Each input gets its own write history, shared by nested calls. Reads consult the latest write to that index first. A clear starts a new history even when the earlier contents are unknown. Literal batches retain their source order. A known negative index counts from the current end. An out-of-range replacement leaves later reads unproved until a clear.

In the [rating example](examples/law-updates.s), three arguments give a provisional score of 4. Replacing the last score in `2 1 0` yields a sum of 7. The bonus makes 8. No input in the period reaches the `over` arm, so changing that text leaves the executable identical. Change the starting scores to `2 2 0` and the same input reaches 9. The comparison and both arms remain in the program.

The iterator records its source version at entry. If a callback writes to that same source during traversal, the proof stops at the change. When the line compiler has already copied the source, the iterator reads the copy and a later traversal sees the new original. Unknown effects and unresolved aliases retain runtime checks. The native program still performs the writes. Each history search spends the shared proof budget. Replay can record up to 65,536 changes per input before falling back.

The proof limit is 16 active calls. The [compiler suite](tools/check_compiler.py) exercises a 16-level graph with four calls per level. Skipping that graph compiled in 1.477 ms. Taking it exhausted the shared budget in 199.672 ms and emitted no executable. These are medians of five launches pinned to one CPU. The existing native signed 32-bit overflow check also remains active. Adding 2,147,483,647 inside `shift` stops the executable with status 2 on the first input. The interpreter uses wider numbers and continues.

For a full compiler comparison, run `taskset -c 2 python3 tools/bench_remainder.py --compile target/front/slangc.s target/before/slangc target/front/slangc` with `27dc788` and `885a62b` respectively. The first run measured 35.253 and 39.066 ms. Five repeats gave medians of 29.102–41.453 and 27.425–39.566 ms, with identical output on every compilation. The spread prevents a reliable speed claim.

Each domain indexes complete tuples in its own axis order. For example, the two [strips](examples/law-strips.s) list their axes in opposite orders. The checker enumerates every admitted point and replays entry assignments across the common period of the `argc~` remainders. It never combines individual axes from separate regions. `argc~` must be reduced immediately by a positive literal. Derived divisors must stay positive throughout the cycle. The bounds are 16 axes, 65,536 tuples per domain, a 65,536-step common cycle and a shared budget of eight million record evaluations and region probes. Storage limits still apply. The existing conservative product check requires both factors to lie between −46,340 and 46,340. One top-level group can supply multiple checked sites. Recursive calls, forward references and arbitrary framed code inside proof bodies remain unsupported.

### Scoped scripts and literal imports

Run the compiler from the directory where the program expects to find its modules. From the repository root, after installing the compiler above, run

```sh
(cd examples && ../target/front/slangc < scoped.s > ../target/front/table.new) &&
    chmod +x target/front/table.new && mv target/front/table.new target/front/table
target/front/table
```

[The script](examples/scoped.s) selects two different sets of exports from [the table module](examples/table.s). The executable contains both implementations. It runs from another directory with the source files removed.

- The [scope reader](core/src/bend/scopes.s) maps private names and explicit locals to fresh slots. Each call resets its locals, including self tail calls. A leading `⟨count label⟩private` can declare a number and a nested helper. The caller's own bindings survive. Ordinary calls resolve to completed scripts. A final pass can also jump to a later procedure. [The private example](examples/private.s) also uses a conditional increment and a numeric suffix in text.
- Start a module program with `std/modules.s.` after any brace comments. Use `{table.s} {heading rule} {heading. rule.} using`. The [import reader](core/src/bend/imports.s) shares [declaration parsing](core/src/bend/module-spans.s) with the [graph checker](tools/check-imports.s). It reads a file once, checks every selection, and detects paths already on the active import chain. It compiles every selected implementation, even if the body never calls it.
- An imported file consists of `{exports} {implementation} module`. Consume the selected name with `drop` or a declared private `action@`. Literal `{~action~} {heading} same` tests can guard text output and helper calls. The reader accepts an empty frame or a [numeric argument frame](#numeric-calls-in-slangc) after consuming the action. Generated paths, legacy imports and arbitrary module initialization remain outside this profile.
- Use relative ASCII paths ending in `.s`. Letters, digits, periods, underscores, hyphens and slash separators are allowed. Leading `./` is stripped. Empty components, interior `.`, parent components, symlinks and paths over 4,095 bytes are rejected. Nesting is limited to 64 compiler frames. Source, vocabulary and imported bytes share a 524,288-cell input list. The compiled program needs no module loader.

[The direct check](tools/check_compiler.py) runs two rebuilds with an empty PATH, compares all three compilers' output on the table example, removes its source module, and compares execution with the interpreter. It also checks the refiner against the CLI, malformed UTF-8, shadowing, missing names, import cycles, file isolation and mixed decimal and binary I/O. Eleven-run source-to-ELF medians including launch and pipes were 0.847 ms for the frame example, 1.268 ms for the scoped module example, 1.482 ms for the refiner and 14.330 ms for the compiler at `03466be`.

#### Forward tail calls

[Two couriers](examples/tail-calls.s) alternate deliveries. At the end of a procedure, `eastward..` transfers control to the other script. Use `westward..?` on a true comparison and `westward..!` on a false one. A missed final guard returns to the original caller. At the root a pass invokes an already defined procedure and execution resumes after it.

```sh
target/front/slangc < examples/tail-calls.s > target/front/couriers &&
    chmod +x target/front/couriers
(ulimit -s 128 && printf '10000001\n' | target/front/couriers)
```

A forward pass reserves one linker label per resolved name. Complete the group of top-level procedures before the next root statement. A numeric frame requires its signature at the call site. During an open group ordinary calls can reach scripts completed before the group. This excludes a cycle that would leave a return address or live local on the stack. Entry resets private slots. Forward targets keep their own length checks. A backward pass restores any length required by its target.

The [emitter](core/src/bend/loop-emit.s) recognizes consecutive procedures that pass to the next member in declaration order and finally back to the first. Public entries still execute the ordinary code. Only the closing jump can enter the register loop. If a caller starts in the middle and a binding is absent, the jump takes the ordinary path. That path can return before reading the missing binding.

Up to six scalar slots stay in registers. The compiler emits the bodies in sequence and writes the slots back at a shared exit. An early return can narrow a range on the continuing path. In the couriers, the remaining count must be positive before each decrement. Both increments retain overflow checks. An immediate update discards the operand's old remainder evidence. Mixed bindings, private resets, other calls and a seventh live slot keep ordinary transfers.

To compare a previous and a current compiler, use the same sources in both runs. The execution benchmark compiles once per compiler and checks both counters after each launch.

```sh
taskset -c 2 python3 tools/bench_remainder.py --couriers target/final/slangc target/verified-tail/slangc
taskset -c 2 python3 tools/bench_remainder.py --compile examples/tail-calls.s target/verified-tail/slangc
taskset -c 2 python3 tools/bench_remainder.py --compile target/verified-tail/slangc.s target/final/slangc target/verified-tail/slangc
```

For the comparison with `ead57d2`, the old compiler was in `target/final`. The new compiler produced the same executable through the direct and staged paths. It printed 5000001 and 5000000 with a 128 KiB stack. The execution comparison also supplied a Rust 1.90 executable via `--reference`. It reads a signed 32-bit count, alternates checked decrements and increments with the same stopping tests and prints the same two counters. It was built with `-C opt-level=3 -C overflow-checks=yes --emit=llvm-ir,link`. LLVM unrolled two pairs of deliveries and the machine code used `lea` to subtract four. Slang emitted two register decrements, two checked increments and no shared-slot accesses inside the back edge.

Each batch used three warmups and eleven timed launches in rotating order, including input and output. Across four batches, medians ranged from 15.193 to 21.586 ms before, 5.433 to 7.798 ms after and 4.372 to 6.325 ms for Rust. Compiling the example took 2.134 ms in one batch. Compiling identical final compiler source took 35.921–44.822 ms before and 39.596–46.437 ms after. Both compilers produced identical output in that test.

### Numeric calls in slangc

[The frame example](examples/frames.s) defines a word with a private helper. Input `17` prints `17 24`. The caller keeps its value while the word subtracts five and its helper doubles the difference.

```sh
target/front/slangc < examples/frames.s > target/front/frames.new &&
    chmod +x target/front/frames.new && mv target/front/frames.new target/front/frames
printf '17\n' | target/front/frames
```

Start with `std/core.s.` or `std/modules.s.`. The direct reader recognizes these preludes and reads the [supported definitions](#standard-library-definitions-in-slangc) from the packaged source.

```slang
std/core.s.
{ 1 frame :value@ :value~ 3 * =~ endframe } 'triple' ><
{ 2 frame :right@ :left@ :left~ :right~ - =~ endframe } difference$
9 4 difference. triple >
```

Each positive frame starts with a literal argument count and an immediate binding for every argument. Bind from right to left. A pop with `@` takes the last argument. Use `#` only for the last remaining number. Memory takes precedence over a numeric binding with the same name. The scoped compiler plans both storage locations before emitting the first script. End the frame with one or more numeric results. Literals, lookups, prior call results and the arithmetic result `=~` can supply values.

A bare word calls its previously declared implementation. For a dotted script with a single argument, use `5 triple..` if it was declared with `triple$`. A single dot on a one-value line requests repetition in the interpreter. Global procedures accept zero, literal and computed counts. Negative counts fail at runtime. A unary frame needs an argument after consuming the count. A literal zero skips the second lookup for a private or imported name. Positive local counts fail that lookup in the interpreter, even if a global script shares the spelling. The reader rejects positive and dynamic local counts. A word and a dotted script may share a spelling. A selected module can consume its action with `drop` and use the same numeric frame convention.

The reader snapshots the numbers below a call before binding its arguments. Each compiled frame has its own incoming and result slots. Calls must resolve in definition order. This keeps the slots disjoint across live calls. A conditional return with `<-?` or `<-!` puts the numbers below the comparison into the same result slots as fallthrough. With a fixed result, every exit must match the fallthrough width. A single scalar early return can also share a result slot with an optional fold at fallthrough. Parameterized recursion and dynamic replacement remain outside this profile.

### Standard library definitions in slangc

The seed installer packages the original [core.s](core/std/core.s) bytes with the compiler source. [The Slang reader](core/src/bend/core-words.s) indexes literal declarations and reads the body of each requested word. It resolves the frame aliases from the escaped delimiters. For arithmetic it reads the argument count, optional literal, named destination, escaped operator and matching lookup. For stack words it reads the pops and the sequence of interpolated bindings. These are numeric subsets of the library.

A direct call to a core arithmetic or comparison word reuses the arity, operator, destination and optional literal from the first successful decode of that declaration. Every call still resolves the name, reads its own arguments and checks the current branch or filter. A new compilation starts with the definitions it actually loaded. The [tests](tools/check_compiler.py) rebuild with changed arithmetic, comparisons and destinations.

Compare `68911b6` with `8c436e0` using `tools/bench_remainder.py --compile` on identical source. For the arithmetic case put 900 copies of `1 2 add inc 4 sub 3 mul value#` between `std/core.s.` and `value~ >`. For the comparison case use `1 2 lt {3} {4} if value#`. Across 40 alternating runs after four warmups on CPU 2, median compilation fell from 8.012 to 6.473 ms for arithmetic and from 6.952 to 6.442 ms for comparisons. The same compiler source took 32.179 and 32.434 ms. Both compilers emitted identical executables for all three sources.

- Arithmetic includes `add`, `sub`, `mul`, `mod`, `inc`, `dec` and `neg`. Values are checked signed 32-bit integers. A nonpositive divisor or intermediate overflow stops execution with status 2 and an arithmetic diagnostic on stderr. Interpreter floating-point behavior outside this range is different.
- Stack operations include `drop`, `dup`, `swap`, `over`, `rot`, `nip` and `tuck`. A numeric pop with `@` takes the top value. An expression can leave numbers beneath a call, or return several numbers for another call to consume.
- `abs`, `min` and `max` resolve their comparisons and dependencies from the actual declarations. Only the selected arm runs.
- Use `lt`, `gt`, `le`, `ge` or `eq` before a guarded word, script, return or increment. Both value branches must leave the same positive number of values. [The ordered pair](examples/ordered-pair.s) returns two. When a call can change the condition, the emitter records the last executed comparison and tests it again before `!`. Each action then has to agree with its own skipped path.
- [Literal quotations](examples/quoted-branches.s) after a comparison support nested `if`, `when` and `unless`. The compiler checks both arms in private scopes. The selected arm runs with the original lower values. The reader validates the installed selector and wrapper bodies before using them.
- [The compiler check](tools/check_compiler.py) changes the escaped operator in the installed source for `add`, rebuilds in a temporary directory and checks that `9 4 add` returns 5. Unsupported bodies such as the division and exponentiation definitions fail at compile time.

[The arithmetic example](examples/core-arithmetic.s) keeps one product live across a second multiplication. [The divisor example](examples/derived-divisor.s) checks a signed input against a positive page width derived from the same input.

```sh
target/front/slangc < examples/core-arithmetic.s > target/front/balance.new &&
    chmod +x target/front/balance.new && mv target/front/balance.new target/front/balance
printf '17\n' | target/front/balance
```

### Compound words and source math

An unframed definition such as `{dup mul} 'square' ><` operates on the current line. The reader saves its caller's position and private bindings, resolves only declarations visible when the definition was read and restores the caller after expansion. Recursive dependencies and unknown operations fail before output. Source expansion and script nesting share the 64-frame limit.

The [bounded distance example](examples/bounded-distance.s) combines two of its own words with declarations from [math.s](core/std/math.s). Compile from a directory containing `std/math.s`, such as the repository's `core` directory. This source is needed only at compile time.

```sh
(cd core && ../target/front/slangc < ../examples/bounded-distance.s > ../target/front/distance.new) &&
    chmod +x target/front/distance.new && mv target/front/distance.new target/front/distance
printf '%s\n' -3 4 | target/front/distance
```

The result is 25 followed by −1. The compiler validates the library guard, the declared line prelude and literal word declarations. It compiles the numeric dependencies it can resolve from core and math, including `sq`, `sign`, `clamp`, integer `lerp`, `frac`, `floor`, `ceil` and `trunc`. The last word uses a pair of guarded compound calls. Each arm can expand several declarations and return multiple values. The reader checks both result counts before joining them. An expanded arm can make further choices, including calls to `sign` and `abs`. Arbitrary runtime quotations and fractional arithmetic remain outside this profile. A program that calls an unsupported body fails during compilation. Altering the body of `sq` in a test copy changes the result without changing the word name.

Run `SLANGC=target/front/slangc python3 tools/check_compiler.py` to test an existing rebuilt compiler and its companion source against the interpreter. Without `SLANGC`, the check installs the compiler with the hosted CLI.

### Source libraries and list folds

After `std/core.s.`, a dotted relative path such as `numbers.s.` can supply Slang word declarations before the first executable statement. A library may include comments, an explicit core prelude, earlier library dependencies and literal word declarations. Calls resolve in source order. An existing script takes precedence over a file. Active cycles, duplicate word definitions and executable library initialization stop compilation. The same relative-path rules apply as for [scoped modules](#scoped-scripts-and-literal-imports).

Use `std/line.s.` to load [line.s](core/std/line.s) directly. The reader checks the frame, list source, length, ordinal, indexed read, initial value, update and returned accumulator. The emitter uses the ordinary list and arithmetic instructions. Changing the sum helper to multiplication and its initial value to 2 makes the list 3, 5 produce 30. Unsupported helper shapes fail before output. The four folds leave the list intact. An empty list returns 1 for `lproduct` and 0 for `lsum`, `lmin` and `lmax`.

```sh
(cd core && ../target/front/slangc < ../examples/list-stats.s > ../target/front/stats.new) &&
    chmod +x target/front/stats.new && mv target/front/stats.new target/front/stats
printf '%s\n' '2 3 7' | target/front/stats
```

[The example](examples/list-stats.s) prints 2 and 7, then 12 and 42. Each fold uses signed 32-bit arithmetic with overflow checks. The input list accepts at most 524,288 cells. A generated iterator exit leaves the last user comparison intact. A program that reads the library's internal scratch bindings or executes a dynamically chosen callback is outside this profile.

### Numeric line iteration

[Literal lines](examples/line-iterations.s) and [runtime-sized lists](examples/signal-window.s) use the same quotation reader. Run these commands from the repository root after rebuilding the compiler.

```sh
(cd core && ../target/third/slangc < ../examples/signal-window.s > ../target/third/signal.new) &&
    chmod +x target/third/signal.new && mv target/third/signal.new target/third/signal
printf '2\n-4 0 2 -7 3\n' | target/third/signal
```

The first result is 74, the sum of the squares of −4, −7 and 3. The second is −2, subtracting all later values from −4 in order.

```slang
samples spill {magnitude floorLevel~ gt} filter {square} map sum >
samples spill {sub} fold >
```

On a fixed line, `map` and `fold` expose their results as ordinary numeric operands. Each callback returns one number. An empty fold returns no value and leaves the condition true. A singleton passes through untouched. The compiler still resolves the body of a skipped call. A filter keeps the original value if the callback ends with `lt`, `le`, `gt`, `ge` or `eq`. A fixed-line filter must feed `>`, `sum`, `product` or `count`.

`spill` appends the list's values to any numeric prefix. A predicate can end in an unframed declared word that resolves to a comparison. `gather` replaces the named list with the values on a fixed or runtime line, even if it is empty. A destination can also be the input. The replacement takes effect after the line is read. [Sample energy](examples/sample-energy.s) saves a selection for reuse and includes an initial zero in its fold.

```slang
samples spill {audible} filter selected gather
selected spill {square} map energy gather
0 energy spill {add} fold total#
```

A runtime fold with a guaranteed first value can feed an ordinary numeric word. A filter can remove every value, including a prefix. When the fold might be empty, `>` prints an empty line for that case, `name#` stores zero, `sum` returns zero and `product` returns one. `count` distinguishes absence from a single result. The compiler rejects a use such as `row spill {sub} fold inc` when it cannot guarantee a value.

The last map or filter can share a loop with an immediate `sum`, `product` or `count`. The reader checks the expanded callback before choosing that loop. Straight-line numeric operations evaluate the callback even for a count. Framed calls, output, conditional execution and nested traversals that require other records retain the separate pass. This lets a late callback error precede an earlier item's reduction overflow. A framed callback can change its source, so the loop reads a snapshot. Mixed numeric and memory bindings keep the normal binding lookup even when the reduction shares the loop.

Each list holds up to 524,288 cells. An eligible final transform and reduction need no additional list and can run with all 32 list slots occupied. Earlier passes, input snapshots and numeric prefixes can still require extra slots.

[Returning a line](examples/line-frames.s) lets the caller continue a traversal. A final `spill` or a mapped or filtered line can feed the caller's `gather`, traversal or reduction. A final fold that might be empty carries its original length and total across the call, so an empty result remains distinct from zero. A scalar early return sets presence even after a previous empty call. Printing, summing, multiplying and counting can consume earlier caller values followed by the optional result. For example, `8 9 3 total raise >` with a unary `total` returning an optional fold and a unary `raise` incrementing the top item prints `8 10` on absence and `8 9 1` on a zero fold. A numeric consumer can take several inputs when the prefix alone supplies its arity. It must preserve the condition and return a fixed positive number of results. For a `pair` frame returning its input and the successor, `2 7 1 total pair` yields `2 7 8` on absence and `2 7 5 6` when the fold returns five. Another frame can consume those results immediately. With `8 9 1 total diff`, binary subtraction returns `-1` when the fold is absent and leaves `8 11` when the fold is −2. An [enclosing frame](examples/line-return.s) can forward that fixed prefix and optional tail. The next caller snapshots the returned prefix after its own saved values. A following `dest gather` saves exactly the returned line. The caller may reuse the source list as the destination because the fold and prefix snapshots are complete before the destination is cleared. Ambiguous arithmetic, guarded calls returning variable lines and incompatible exit shapes are rejected. An immediate fold with one numeric prefix initializes the accumulator directly without allocating a prefix list.

[Early exits](examples/line-exits.s) can share a result with a composed fallthrough. Each exit may return the prefix alone or include the optional tail. The first exit sets the default presence flag for every invocation. Once the width changes, every subsequent exit writes its own flag before testing the guard. Fallthrough copies the callee's prefix, tail and presence into slots owned by the current frame. The compiler rejects any other width. An empty fold, a zero tail and an early return remain distinct after another frame forwards the line.

### Filtered map measurements

A comparison of the saved item and a literal can guard the next map directly. On a miss the loop advances without evaluating the map or updating the reduction. A later first match still checks every external lookup before the loop can keep values in registers. Mutating calls retain source snapshots. A callback with a conditional load finishes before the reduction so a late missing binding takes precedence over an earlier sum overflow.

The [benchmark](tools/bench_remainder.py) reads 32,768 bytes cycling from 0 to 255. Each of 320 passes keeps bytes above the threshold, increments each hit and sums the results. These are medians of 11 rotating runs after three warmups on CPU 2. Times include process launch and I/O. Every output was checked. The cloud machine had substantial scheduling variation.

| Threshold | Hits | Before, ms | Fused, ms | Checked Rust, ms |
|---|---:|---:|---:|---:|
| 0 | 255/256 | 78.618 | 27.248 | 21.070 |
| 127 | 128/256 | 57.216 | 16.026 | 10.462 |
| 247 | 8/256 | 52.417 | 17.101 | 10.085 |

```sh
for level in 0 127 247
do
    taskset -c 2 python3 tools/bench_remainder.py --filtered "$level" target/previous/slangc target/front/slangc
done
taskset -c 2 python3 tools/bench_remainder.py --compile target/front/slangc.s target/before/slangc target/front/slangc
```

`previous` is the compiler at `27ca8c3`. `before` is `216a664`. Compiling the same final compiler source took 24.189 and 24.758 ms with `before` and `front` and produced identical executables. The separate signal workload took 2.178 and 2.171 ms with `previous` and `front`.

The optional `--reference` takes a matching executable. The local comparison used rustc 1.90 with `-C opt-level=3 -C overflow-checks=yes --emit=llvm-ir,link`, a fixed threshold per program, a byte slice passed through `black_box` on each pass, a non-inlined iterator filter, increment and signed 32-bit sum, and buffered output. At 127 the optimized IR tested the byte's sign and used `llvm.sadd.with.overflow.i32` for the sum. The final Rust loop used `movzbl`, `test`, `jns` and a checked accumulation. Slang's direct ELF used a 32-bit indexed list load into `r10d`, a signed comparison and separate overflow branches for the increment and sum. It has no LLVM intermediate stage.

#### Thresholds read from bindings

A direct threshold lookup can share a pass with a compound map or a direct numeric frame. The compiler lowers the map once and inspects its record chain and the saved frame body. Changing the destination of `inc` to the threshold in a copied library forces separate passes. Writes to either binding of the threshold, unresolved effects, nested calls and conditional frames also keep the pass boundary. A mixed numeric and memory binding still uses the checked memory path.

The writer scan visits every script. Lists filled exclusively by byte reads have values in 0 through 255. An append, indexed write or numeric split anywhere invalidates that bound for the affected list. In a measured register loop, addition and subtraction keep the overflow branch if either endpoint could overflow. A miss and a hit share the final index increment. The verified list length bounds that increment.

The same 320-pass workload now reads `cutoff~`. The baseline is `00829c6`. Each value is a median in milliseconds from 11 rotating runs after three warmups on CPU 2. All outputs matched. The Rust executable is an external comparison only.

| Threshold | Hits | Baseline | Updated | Checked Rust |
|---|---:|---:|---:|---:|
| 0 | 255/256 | 58.091 | 14.688 | 12.360 |
| 127 | 128/256 | 55.466 | 15.922 | 13.291 |
| 247 | 8/256 | 48.196 | 16.958 | 9.642 |

```sh
for level in 0 127 247
do
    taskset -c 2 python3 tools/bench_remainder.py --filtered "$level" --threshold-slot target/previous/slangc target/front/slangc
done
taskset -c 2 python3 tools/bench_remainder.py --signal target/previous/slangc target/front/slangc
taskset -c 2 python3 tools/bench_remainder.py --lists target/previous/slangc target/front/slangc
taskset -c 2 python3 tools/bench_remainder.py --compile target/front/slangc.s target/previous/slangc target/front/slangc
```

For the optional `--reference` run, rustc 1.90 used the flags above. Pass a signed 32-bit threshold through `black_box` once outside the loop. Pass the byte slice through `black_box` each time and call a non-inlined function that widens each byte to a signed word, filters, increments and sums. At 127 the optimized IR used `zext`, a signed comparison, `add nuw nsw` and `llvm.sadd.with.overflow.i32`. The Rust executable used `movzbl`, `cmp`, `jge`, `inc` and a checked accumulation. Slang emitted an indexed 32-bit list load, `cmp`, `jle`, an unchecked increment and one `jo` for the sum. The first hit still follows the checked path.

Signal execution was 2.886 and 2.768 ms. List statistics took 7.520 and 6.058 ms. Compiling the same final compiler source took 43.306 and 41.229 ms and produced identical ELF files. The ranges overlapped on these three controls. At threshold 127 the baseline ranged from 45.546 to 169.567 ms, updated Slang from 12.691 to 31.238 ms and checked Rust from 10.310 to 26.747 ms.

#### Compound filter callbacks

For the same 320 passes with threshold 127, `--scale inline` maps `2 mul inc`. The `--scale frame` variant calls a named doubling frame before `inc`. Run the following with `inline` and `frame`. The baseline here is `f3878c0`.

```sh
taskset -c 2 python3 tools/bench_remainder.py --filtered 127 --threshold-slot --scale inline target/before/slangc target/front/slangc
```

| Map | Baseline, ms | Updated, ms | Checked Rust, ms |
|---|---:|---:|---:|
| Inline | 50.168 | 12.673 | 9.929 |
| Named frame | 133.160 | 69.032 | 12.967 |

The final run used the rebuilt compiler, with the seed build finished before timing. Each execution median includes launch and I/O with identical output checks. The inline ranges were 41.109–74.677 and 10.431–22.964 ms. The named frame ranges were 88.358–193.879 and 44.745–98.957 ms. Both comparisons ran the same optimized Rust reference computing `2 * x + 1`. Its IR widened the byte, shifted it left, set the low bit and checked the sum. Its executable used `lea` and a checked accumulation. The inline Slang loop used `imul` with an overflow branch and a second overflow branch on the sum. The named frame still makes a call per hit.

Compiling the same final compiler source produced identical executables in 32.771 and 33.626 ms. Compiling [the repeated-call example](examples/law-sequence.s) took 2.126 ms with the updated compiler. List statistics ran in 6.494 and 6.746 ms and the signal workload ran in 2.834 and 2.788 ms. The compiler, list and signal timing ranges overlapped.

#### Arithmetic frames in native maps

The compiler matches a complete unary frame from the return store back to a fresh input binding. Each arithmetic step takes a literal or a second read of its left operand. The compiler records the chain beside the saved inputs and emits it in source order with the actual operators and destinations. Use `--scale chain` in the benchmark to put both the multiplication and the increment inside the named frame. Additional writes, an inherited parameter slot or a changed condition leave the frame call intact. The measured loop can omit the product overflow branch when both operands are in 0 through 46340. The initial pass, unknown bounds and potentially overflowing products keep the check.

Repeating the commands above against `45c549a` with the threshold in a binding gave these execution medians in ms. Each run checked the output of 320 passes over 32,768 bytes. The checked Rust reference used rustc 1.90 with `-C opt-level=3 -C overflow-checks=yes`, the same stdin and a runtime threshold.

| Map | Before | After | Checked Rust |
|---|---:|---:|---:|
| Inline | 12.455 | 11.753 | 9.343 |
| Named frame | 59.473 | 14.769 | 10.232 |

The named frame ranges fell from 47.642–84.719 to 8.636–26.709 ms. With the declaration held constant, the direct and named forms produced identical ELF files. Slang emits x86-64 directly. The measured loop had `imul`, an increment by addition and a checked sum, with no call. Rust's optimized LLVM IR used `zext`, `shl`, `or disjoint` and `llvm.sadd.with.overflow.i32`. Its executable used `lea` followed by `add` and `jno`.

Separate medians for list statistics were 6.964 and 7.389 ms, and for signal processing 2.132 and 2.056 ms. Compiling the same compiler source to identical executables took 32.143 and 27.673 ms. The ranges overlapped for all three comparisons.

#### Scaled byte maps

The measured loop can use a single x86-64 `lea` for a byte multiplied by 2, 4 or 8 and then increased or decreased by a signed byte literal. The two instructions must use the same register temporary, with an immediate read between the writes. Byte bounds prove both intermediate results fit. An intervening write, a different destination or an unknown input range retains ordinary arithmetic. The first iteration still checks the operations separately.

Run the [benchmark](tools/bench_remainder.py) with compilers from `052578d`, `eba2c66` and the current checkout. Use `inline` for the direct expression and `frame` for the single-operation frame followed by `inc`.

```sh
taskset -c 2 python3 tools/bench_remainder.py --filtered 127 --threshold-slot --scale chain \
    target/before/slangc target/chain/slangc target/front/slangc
```

Each execution median includes launch and I/O over 320 passes through 32,768 bytes. The same checked Rust reference as above used a runtime threshold, reading stdin once and printing each result. The benchmark rotates the order and checks the outputs of three warmups and eleven timed executions.

| Expression | Before, ms | Inlining, ms | With scaled addressing, ms | Checked Rust, ms |
|---|---:|---:|---:|---:|
| Both operations in one frame | 55.205 | 19.729 | 16.443 | 10.371 |
| Direct arithmetic | 13.204 | 14.512 | 12.541 | 11.189 |
| Doubling frame followed by increment | 15.239 | 13.988 | 14.014 | 13.714 |

The two-operation frame ranges were 45.048–95.480, 15.138–42.167, 10.809–23.432 and 8.272–23.597 ms. The improvement from inlining was clear. The timings do not isolate a reliable additional speedup from `lea`. At `eba2c66` the measured Slang loop used a 32-bit indexed load, `lea`, `add` and `jo`. Rust's optimized LLVM IR used a byte extension, shift, disjoint OR and checked signed addition. Its native loop used `movzbl`, `lea`, `add` and `jno`.

The same compiler source produced identical executables in 34.977 and 33.743 ms. List statistics took 7.360 and 8.871 ms, and signal processing took 2.374 and 2.274 ms. The ranges overlapped on all three comparisons.

#### Packed byte reductions

The writer scan selects one layout for each list before emitting code. Lists written exclusively by `byte_stdin` or `byte_load` keep one byte per item. Indexed reads and reductions zero-extend the byte. Output can copy it directly. A numeric append, decimal split or indexed mutation anywhere in the program selects signed 32-bit storage for the whole list, even for an earlier read. Clearing a list preserves the layout. The existing capacity of 524,288 items and the reserved address space are unchanged.

#### Checked sums on packed bytes

At `113de89` the compiler recognizes a whole measured body adding or subtracting the current item into the accumulator, including immediate assignment through a named result. The first item takes the ordinary path. An empty list skips all updates. On exit the last result is copied to the named slot once. Filters, extra operations and mixed bindings prevent this transformation.

Signed cells use four updates per group with an overflow branch after each. Packed bytes contribute at most 255 times 524,288 in one direction. The emitter checks that much signed headroom before using SSE2. A seed too close to the endpoint keeps the per-item checks. The vector loop sums sixteen bytes at a time with `movdqu`, `psadbw` and `paddq`. It leaves at least one item for the ordinary loop to set the final item register.

```sh
taskset -c 2 python3 tools/bench_remainder.py --seeded --seeded-passes 1024 target/front/slangc target/new/slangc target/next/slangc
```

The three Slang columns correspond to `d9c9491`, `0878b81` and `113de89`. Times are milliseconds including launch and I/O, using the input, CPU pinning, compiler flags and three-run protocol below. Repeat `--reference` with equivalent executables to include external comparisons.

| Input and passes | Original Slang | Four checked updates | Final Slang | Rust scalar | Rust auto-vectorized | Rust SSE2 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Empty × 32 | 2.327 | — | 1.975 | 4.739 | — | — |
| 32,768 bytes × 32 | 2.920 | — | 2.034 | 3.310 | — | — |
| 32,768 bytes × 1,024 | 34.059 | 18.515 | 4.420 | 22.623 | 8.498 | 5.213 |

With the same input bound, the second Rust version sums into `u32` with `wrapping_add` before checked subtraction from 7. The bound excludes wrapping. Optimized IR used `llvm.vector.reduce.add.v4i32` and the executable used unpacking and `paddd`. The third uses `chunks_exact(16)`, `_mm_sad_epu8` against zero, `_mm_add_epi64`, a horizontal sum and a checked scalar remainder. The IR contained `llvm.x86.sse2.psad.bw` and the loop used `psadbw` and `paddq`. Individual timings overlapped.

#### Direct filtered byte sums

`row byte_stdin row spill {127 gt} filter sum >` uses the existing measured iterator. A direct comparison can read a literal or a stable cutoff slot. The first scalar test checks that slot only when input exists. A miss can enter the register loop immediately because the sum starts at zero. A map that reads another binding still waits for a successful callback.

The packed path masks 16 unsigned bytes per iteration with SSE2. Unsigned minimum and maximum give the inclusive tests. Strict comparisons invert the selection. Equality compares each byte directly with the broadcast cutoff. Rejected lanes contribute zero to `psadbw`. The loop keeps its checked scalar tail. A cutoff outside 0 through 255 uses signed scalar comparisons. An indexed numeric writer selects word storage. The direct sum has no user seed. The separate seeded fold retains its overflow guard.

```sh
before=target/current/slangc   # 05dd650
after=target/final/slangc      # 3acac14
for cutoff in 0 127 247 255
do
    taskset -c 2 python3 tools/bench_remainder.py --scale identity --filtered "$cutoff" "$before" "$after"
done
taskset -c 2 python3 tools/bench_remainder.py --scale identity --filtered 127 --threshold-slot "$before" "$after"
```

Each process reads 32,768 bytes once and prints 320 sums. The harness alternates order and checks every result. These medians include process launch and I/O, with eleven samples after three warmups. Compilation is separate.

| Keep bytes above | Earlier ms | Packed ms |
| --- | ---: | ---: |
| 0 | 44.897 | 2.578 |
| 127 | 47.687 | 2.725 |
| 247 | 42.798 | 2.123 |
| 255 | 52.139 | 2.677 |
| 127 in a binding | 40.860 | 2.207 |

For the literal 127 run, an optimized Rust 1.90 reference took 3.963 ms (3.395–8.034 ms). Slang took 2.036–3.374 ms. The reference passed the slice through `black_box` on each repetition and summed selected bytes as signed 32-bit values in a separate function. The optimized LLVM IR widened two groups of four bytes. The final machine code used `pcmpgtb`, unpacking and `paddd`. The Slang executable used `pminub`, `pcmpeqb`, `pandn`, `psadbw` and `paddq`. These results describe this workload on the test machine.

#### Packed maps and conditional folds

Both forms below use the existing byte iterator. The fold tests each byte while the seed stays in the accumulator.

```slang
std/line.s.
127 cutoff#
row byte_stdin
row spill {cutoff~ gt} filter {2 mul inc} map sum >
7 row spill {dup cutoff~ gt {sub} {drop} if} fold >
```

The [emitter](core/src/bend/loop-emit.s) verifies the expanded operations and their destinations. A map may multiply by 1 through 8 and add or subtract a signed byte literal. A fold can use `add` or `sub`. A named byte also works, as in `7 row spill {item@ item~ 127 gt {item~ sub} {} if} fold`. Putting the seed before a separate `filter` can expose the seed itself to the predicate. These two forms have different behavior on an empty selection.

After one scalar test, the SSE2 loop compares 16 bytes at a time. The map sums both selected bytes and selected ones. Applying the scale once and multiplying the offset by the hit count gives the final contribution. A lane mask and `bsr` retain the last selected value through trailing misses. An all-miss map leaves the old result and its presence flag untouched. The fold tracks hits separately so selecting a zero byte can still publish a result. A scalar tail finishes the traversal. Bounds on every prefix protect signed arithmetic. Near an integer limit, the original checked updates preserve the first failing operation. Mixed bindings, unsupported callbacks and word lists retain scalar behavior.

Run the [benchmark](tools/bench_remainder.py) with the previous compiler at `caae7f9` and the new one at `de425e0`.

```sh
before=target/base/slangc
after=target/verified/slangc
taskset -c 2 python3 tools/bench_remainder.py --filtered 127 --threshold-slot --scale chain "$before" "$after"
taskset -c 2 python3 tools/bench_remainder.py --filtered 127 --threshold-slot --filtered-fold "$before" "$after"
taskset -c 2 python3 tools/bench_remainder.py --filtered 255 --threshold-slot --scale chain "$before" "$after"
taskset -c 2 python3 tools/bench_remainder.py --compile target/verified/slangc.s "$before" "$after"
```

Each process reads 32,768 bytes once, then prints 320 reductions. Times include launch and I/O. Each cell is the median of three batch medians, with three warmups and eleven timed runs per batch in rotating order. The harness checked every output.

| Workload | Before, ms | After, ms | Checked Rust, ms | Rust without overflow checks, ms |
|---|---:|---:|---:|---:|
| Double and increment selected bytes | 20.892 | 3.232 | 14.781 | 22.755 |
| Subtract selected bytes from 7 | 97.066 | 2.644 | 10.112 | 5.477 |
| Double and increment, no hits | 34.859 | 2.748 | Unmeasured | Unmeasured |

The Rust 1.90 references used optimization level 3 and a separate non-inlined function over a slice passed through `black_box` each time. Each converted bytes to `i32`, filtered against a runtime cutoff of 127 and evaluated either `map(|x| x*2+1).sum()` or `fold(7, |a,x| a-x)`. Pass each matching executable with `--reference`. The checked LLVM IR used signed overflow intrinsics. The executable used scalar `add` or `sub` and `jno`. Without overflow checks LLVM used scalar selects for the map and two groups of four widened lanes for the fold. The executable used `lea` and `cmovge` for the map and `pcmpgtd`, `pand` and `psubd` for the fold. Slang emitted `pminub`, `pcmpeqb`, `pmovmskb`, `psadbw` and `paddq` directly.

Compiling the final compiler source to identical ELF output took 49.121 ms before and 48.788 ms after. Batch medians ranged from 43.687 to 79.730 ms and 45.230 to 74.786 ms respectively. That spread leaves compilation speed unresolved.

#### Earlier seeded measurements

At `ff7441b` a seeded fold passes the accumulator and item in adjacent slots. A filter still saves its item before invoking a predicate. In the measured loop, a checked update may write a named arithmetic result and immediately assign it back to the accumulator. The emitter verifies both stores and the intervening read before changing the instruction sequence. For `7 row spill {sub} fold` the byte load feeds `sub r11d,r10d` and `jo` directly. One `mov esi,r11d` keeps the named result available. The empty list returns 7. Native arithmetic fails on the first overflowing intermediate even when later subtraction would bring the value back into range. The interpreter can finish that cancellation, so the suite checks native overflow separately.

```sh
before=target/reader/slangc   # 94ad2db
after=target/front/slangc     # ff7441b
taskset -c 2 python3 tools/bench_remainder.py --seeded --empty "$before" "$after"
taskset -c 2 python3 tools/bench_remainder.py --seeded "$before" "$after"
taskset -c 2 python3 tools/bench_remainder.py --seeded --seeded-passes 1024 "$before" "$after"
```

The table gives milliseconds including launch and I/O on CPU 2. Each cell is the median of three runs, each with three warmups and eleven rotating samples. Every pass starts at 7 and writes the result. Each nonempty input contains 128 copies of the byte sequence from 0 through 255. The short runs overlap and the longer run still favors Rust.

| Passes and input | Slang before | Slang after | Checked Rust |
| --- | ---: | ---: | ---: |
| 32 empty | 1.638 | 1.504 | 2.844 |
| 32 × 32,768 bytes | 2.574 | 2.642 | 3.265 |
| 1,024 × 32,768 bytes | 38.890 | 35.135 | 22.026 |

For `--reference` use an executable with the same pass count. The reference used rustc 1.90.0 with `-C opt-level=3 -C overflow-checks=yes --emit=llvm-ir,link`. It read stdin once, passed the slice through `black_box` on each iteration to a non-inlined `data.iter().fold(7i32, |acc, &x| acc - i32::from(x))` and wrote each result through a buffered stdout lock. LLVM IR contained `zext i8` and `llvm.ssub.with.overflow.i32`. The final loop used `movzx`, `sub eax,edx` and `jo` with no result copy. Slang emits machine code directly.

The first successful callback still takes the checked path. In the repeated loop, a filter can compare two assigned registers and an accumulator can add or subtract another register directly. At `d6bf204`, the named doubling and increment frame above produced `movzx r10d,byte [r12+r8]`, `cmp r10d,r11d`, `jle`, `lea esi,[r10*2+1]`, `add edi,esi` and `jo` before the index and back edge. The optimized Rust reference used `zext`, a signed comparison, a shift and `llvm.sadd.with.overflow.i32` in LLVM IR. Its final machine code used `movzx`, `cmp`, `jge`, `lea`, `add` and `jno`. Slang emits x86-64 directly.

Use the [benchmark](tools/bench_remainder.py) with the compiler at `8c436e0` and the compiler at `d6bf204`. The reference uses rustc 1.90.0 with `-C opt-level=3 -C overflow-checks=yes --emit=llvm-ir,link`, a non-inlined filter, map and sum over a byte slice, a threshold passed through `black_box` once and the slice passed through it for each pass. Both programs read stdin once and produce the same 320 buffered totals. The remaining rows use `--pipeline`, `--lists`, `--signal` and `--seeded` independently.

```sh
taskset -c 2 python3 tools/bench_remainder.py --filtered 127 --threshold-slot --scale chain \
    target/cache/slangc target/front/slangc --reference target/scale-ref
```

Execution medians in ms include process launch and I/O. Each cell is the median of five batches of 11 measured runs with three warmups per batch. No compiler builds ran alongside these measurements. The ranges overlap.

| Workload | Before | Packed | Checked Rust |
|---|---:|---:|---:|
| Filtered scaled map | 12.921 | 12.578 | 9.917 |
| Map sum and filter count | 5.391 | 5.419 | |
| List statistics | 5.611 | 6.733 | |
| Signal window | 2.547 | 2.299 | |
| Seeded subtraction | 3.230 | 2.760 | |

The filtered map's batch medians ranged from 10.095 to 14.760 ms before packing, 10.320 to 14.226 ms after packing and 7.686 to 12.272 ms for Rust. During a concurrent CLI bootstrap the medians were 19.904, 19.609 and 13.196 ms. The register transfers disappeared, but the timings do not establish a reliable speedup.

The slower list statistics median did not repeat over 40 alternating runs. At 32 passes the medians were 6.500 and 5.962 ms. Increasing only the repeat count and expected output to 320 passes gave 40.716 and 40.803 ms. Compiling the final `slangc.s` with `6d3324d` and `d6bf204` gave 36.670 and 38.575 ms over 40 alternating launches. All compiler images matched.

### Line library definitions

The reader indexes the working copy of `std/line.s` and checks each declaration's tokens against its installed counterpart. It propagates a mismatch through the recursive script helpers and the fold dependencies of `sum` and `product`. An edit to `_filter1` leaves an independent map available. A change to `_drain1` affects both map and filter. Spacing between tokens and comments between declarations can change. The installed library is trusted when building the compiler. The four named list folds still interpret their own definitions independently. Executables run with the library removed.

### Derived divisors

[The emitter](core/src/bend/loop-emit.s) tracks inclusive signed bounds. Checked addition and subtraction clamp their interval endpoints without overflowing the compiler. Emitted arithmetic still traps on overflow. Each comparison narrows operands separately on both edges. The join keeps the enclosing interval of the first returned number. [The page example](examples/branch-divisor.s) needs no divisor check for `position~ 3 max 2 sub`. Changing 3 to 2 makes zero reachable and restores the check.

[The seven-position cycle](examples/residue-divisor.s) uses a shifted value times its successor plus one. The emitter tracks every possible residue for periods up to 16. Copies share source identity. Independent inputs cannot share a proof just because they use the same period. Overwrites, calls and unsupported products discard affected facts. [Disjoint strides](examples/disjoint-strides.s) chooses one of two signed ranges that exclude zero. For disjoint branches with at most 16 possible integers in total, the compiler retains both ranges and assigns a fresh identity to the join. The square of a stride from −4 through −2 or 2 through 4 is positive. Rebinding the stride to zero restores the check. Larger choices fall back to the enclosing interval. The broader standalone law checker has separate domains.

[Paired periods](examples/paired-periods.s) takes the same input modulo six and four. The emitter checks twelve corresponding positions, including the wraparound of both sequences. Copies of the original value keep their identity when the source is overwritten. Separate reads, mixed bindings and cycles exceeding the 16-point budget cannot supply this proof. The generated code retains the runtime guard whenever the divisor can be zero.

A proven power-of-two modulus uses the low bits even for negative dividends. The emitter preserves initialization checks for variable divisors and saves earlier reads of the arithmetic destination before writing it. It also loads the second operand directly into ECX and skips redundant presence-byte stores.

[The benchmark](tools/bench_remainder.py) rotates complete processes including launch, stdin and stdout. Run `taskset -c 2 python3 tools/bench_remainder.py target/before/slangc target/front/slangc`. The optional `--reference` executable reads count and start on two lines and writes the same formatted sum. Four million positions starting at −2,000,000 gave 14,000,000 in every run. Three warmups and eleven timed runs per executable gave these results on one Linux x86-64 host.

| Executable | Median ms | Range ms |
| --- | ---: | ---: |
| Slang at `e0335bf` | 9.222 | 7.374–12.029 |
| Slang at `3eefd6c` | 4.290 | 3.913–5.192 |
| Optimized Rust reference | 5.315 | 3.208–7.833 |

The emitter keeps the first pass intact so a zero-trip loop never touches an uninitialized body operand. A straight-line arithmetic loop with a two-slot exit comparison can then keep up to six scalar bindings in registers. The back edge compares R8D with R9D. The accumulator and counters stay in registers until exit. For counted list folds the reader identifies the measured list. The emitter checks the same index and list at the read, a stable bound and exactly one final increment. R10D holds the item and R11D the accumulator. The signed minimum and maximum use conditional moves. Additional calls, list mutation, mixed bindings and programs requiring a saved condition retain the ordinary path.

The previously built signed 32-bit reference used `total.checked_add(x.rem_euclid(8))` and `x.checked_add(1)` in a counted loop with `rustc 1.101.0 -O -C overflow-checks=yes --emit=link,llvm-ir,asm`. Its optimized LLVM IR uses `and i32` with 7 and `llvm.sadd.with.overflow.i32`. Both final loops use `83 e0 07` for the mask. Slang emits x86-64 directly. Disassembly showed no memory operands in the repeated arithmetic block. The Rust and Slang timing ranges overlap, and an earlier run put Rust slightly ahead.

### Measuring the generated loops

These Linux x86-64 runs compared `b564097` and `1265a3e` on CPU 2. All times include process launch and I/O. The benchmark rotates the order of the executables, checks every output and takes eleven measurements after three warmups. Substitute paths to the two compiler installations and the previously compiled Rust scalar reference.

```sh
taskset -c 2 python3 tools/bench_remainder.py --lists target/before/slangc target/third/slangc
taskset -c 2 python3 tools/bench_remainder.py target/before/slangc target/third/slangc --reference target/control/ref
taskset -c 2 python3 tools/bench_remainder.py --signal target/third/slangc
```

| Workload | Executable | Median ms | Range ms |
| --- | --- | ---: | ---: |
| Four folds, 32 passes over 32,768 alternating ±1 values | Earlier Slang | 32.785 | 17.250–53.230 |
| Same list workload | Rebuilt Slang | 11.236 | 4.107–16.997 |
| Four million signed remainders | Earlier Slang | 5.439 | 4.336–7.697 |
| Same scalar workload | Rebuilt Slang | 4.961 | 3.408–6.982 |
| Same scalar workload | Optimized Rust | 5.363 | 4.270–6.655 |
| Signal example, 32,765 samples | Rebuilt Slang | 5.245 | 2.055–17.180 |

The scalar ranges overlap. The Rust reference covers only the scalar workload. Disassembly of all four list loops showed indexed loads into R10D. The signal example checks both the filtered energy and the left subtraction.

### Single-pass reductions and compiler lookup

The following comparison used Linux x86-64 on CPU 2, three warmups and eleven measured runs per executable with rotating order. Each run includes launch and I/O. Each output was checked. Set `before` to the compiler from `1134017`, `fused` to `caebbe9` and `after` to `f66c908`. The first four commands time execution only. The last times compilation of the same source and requires identical ELF output on every run.

```sh
before=target/before/slangc
fused=target/fused/slangc
after=target/third/slangc
taskset -c 2 python3 tools/bench_remainder.py --pipeline "$before" "$after"
taskset -c 2 python3 tools/bench_remainder.py --signal "$before" "$after"
taskset -c 2 python3 tools/bench_remainder.py --lists "$before" "$after"
taskset -c 2 python3 tools/bench_remainder.py "$before" "$after" --reference target/control/ref
taskset -c 2 python3 tools/bench_remainder.py --compile "$after.s" "$fused" "$after"
```

| Execution workload | `1134017` median ms (range) | `f66c908` median ms (range) |
| --- | ---: | ---: |
| 32 map sums and filter counts over 32,768 bytes | 9.837 (8.327–14.228) | 6.170 (4.839–7.214) |
| Signal window, 32,765 signed values | 2.357 (1.989–2.509) | 2.039 (1.871–2.540) |
| Four list folds, 32 passes over 32,768 values | 5.871 (4.972–7.194) | 5.271 (4.149–7.718) |
| Four million signed remainders | 4.202 (3.590–5.272) | 4.349 (3.302–6.678) |

The map and filter workload took 37.3% less time at the median. The signal ranges overlap. Both compilers emitted identical list and scalar binaries, so those differences measure run-to-run variation. The existing optimized Rust scalar reference took 4.721 ms (3.902–5.184). Its optimized LLVM IR uses `and i32` with 7 and `llvm.sadd.with.overflow.i32`. Both machine-code loops mask with 7 and check overflow after addition. There was no equivalent Rust reference for the other workloads. In the generated Slang square-and-sum loop, the indexed load reads the original list into R10D and both multiplication and addition retain overflow branches.

**Compiler time.** Indexing completed declarations by spelling reduced the median time for `slangc.s` from 34.952 ms (24.497–43.079) at `caebbe9` to 24.617 ms (20.092–31.446) at `f66c908`. A separate run measured 32.595 and 19.693 ms respectively. The reader keeps different entries for a dotted script and a word with the same spelling. A word still sees only the declarations available at its definition.

### Seeded fold measurements

Run the following with `before` pointing to the `120492e` installation and `after` to `f1d32a8`. The reference is optional. It reads the same bytes, starts a checked signed subtraction at seven on each of 32 passes and prints one result per pass.

```sh
taskset -c 2 python3 tools/bench_remainder.py --seeded "$before" "$after"
taskset -c 2 python3 tools/bench_remainder.py --compile "$after.s" "$before" "$after"
```

On Linux x86-64, three warmups and eleven rotating measurements per executable included launch and I/O. The seeded workload processes 32,768 bytes per pass. Compilation was timed separately on identical source and every ELF matched.

| Workload | `120492e` median ms (range) | `f1d32a8` median ms (range) |
| --- | ---: | ---: |
| Seeded left subtraction | 10.364 (7.594–71.253) | 2.461 (2.289–3.694) |
| Map sums and filter counts | 7.347 (4.918–12.204) | 6.435 (5.119–9.596) |
| Signal window | 2.102 (1.183–2.709) | 2.219 (1.871–2.846) |
| Four list folds | 5.448 (4.337–6.936) | 5.670 (4.070–7.432) |
| Compile `slangc.s` | 21.641 (19.550–36.387) | 22.967 (19.360–28.528) |

Only the seeded workload changed executable instructions among these four runtime benchmarks. An earlier seeded comparison measured 7.908 and 2.553 ms. The Rust reference used `rustc 1.90.0 -C opt-level=3 -C target-cpu=native` with a black-box input slice at each pass. It measured 4.138 ms (3.083–10.415) in the final run and 3.002 ms (1.742–6.666) earlier. The ranges overlap. Its LLVM IR used `llvm.ssub.with.overflow.i32`. Both executables used `sub` followed by `jo`. Rust read bytes directly. Slang expanded input bytes into signed list cells and reused the original list in the fold.

### Freestanding import checks

After installing the compiler, run these commands from the repository root.

```sh
sh tools/build-import-check.sh target/front
printf 'examples/table.s\n' | target/front/check-imports
```

The launcher builds the Slang source builder and supplies the checker manifest. The installed `slangc` compiles and links [the checker](tools/check-imports-native.s) without invoking the seed CLI. The executable reads one relative module path from stdin. It counts distinct files and checks every incoming selection. It shares [file loading, path checks and selection validation](core/src/bend/module-files.s) with the compiler. Module declarations and nested literal imports are inspected without executing their bodies. This check covers graph structure. Compiling the caller also verifies the selected implementations.

[The module suite](tools/check_modules.py) runs both the hosted and freestanding checkers on the same graph fixtures. The freestanding reader uses the compiler's path restrictions and 64 traversal frames. Both readers share the token cursor, range restoration and frame limit in [module-files.s](core/src/bend/module-files.s). The native checker uses the core prelude for its own arithmetic and tests. An uncached import suspends both the caller and its `using` body, so 32 nested uncached edges fit. The suite checks this boundary, a deeper rejection and a later invalid selection after returning from a nested module. The hosted checker remains available for its broader path handling.

### Diagnostic compiler stages

Reinstall numeric stage directories built before `byte_load`. The command table now has 23 entries.

```sh
cargo build --offline --release -p s3-cli
target/release/s3 stages --emitter -o target/front
target/release/s3 standalone --stages target/front --loops examples/standalone-refine.s -o target/refiner
python3 tools/check_frontend.py
python3 tools/check_loop_link.py
LOOP_STAGES="$PWD/target/front" python3 tools/check_refinement.py
LOOP_STAGES="$PWD/target/front" cargo test --offline -p s3-core --lib slang_operands
```

The installer interprets the same Slang source used by the compiled stage. It also builds `operands` for independent row checks. The older `--operands` flag is an alias. After installation the loop compiler needs only `loops`. With no stage directory, the CLI interprets the combined compiler. The [front-end check](tools/check_frontend.py) rebuilds the diagnostic reader, deletes it, compiles the compiler, then uses that new executable alone to repeat the build. It compares both generations byte for byte and checks the production refiner. A missing stage, bad input or an exhausted image tape leaves the prior output intact.

For the diagnostic stages the [CLI adapter](core/src/bend/standalone/loops.rs) supplies four numeric lines. These carry command IDs in the order read by `readCommands`, the source byte count, the reserved-name count, and the source bytes followed by vocabulary records. Each record contains a signed code, width and bytes. The result is a sequence of decimal bytes. The host checks the ELF header and length and publishes the executable. Source plus vocabulary, the operand tape and the freestanding image each have their own 524,288-cell list limit. The separate `s3 stages --scan` scanner accepts Unicode scalars. The general standalone assembler outside the loop profile still needs its own bootstrap.

Three runs of the release front-end check on the refiner from `4f8b554` gave median build times of 34.53 ms interpreted and 3.65 ms staged. Each run used nine alternating timed builds after warmup, including process startup and file output. Stage installation and running the compiled program are separate.

This experimental profile accepts definitions before use, calls to earlier scripts, self tail calls, comparisons followed by conditional calls or returns and `//`, numeric stores and increments, checked addition, subtraction, multiplication, positive-divisor remainder, decimal input and output, and list push, clear, indexed read and update. Constant runs such as `65 66 67 bytes l` check capacity once before writing any cell. It keeps text input and list-read destinations separate from numeric stores. Use up to 32 lists with 524,288 cells each. Stay within signed 32-bit values and initialize slots before reading. Invalid input, uninitialized reads, arithmetic overflow and buffer exhaustion exit with status 2. The output buffer holds just under 3 MiB. Unsupported source forms fail at build time.

[The comparison](tools/check_refinement.py) checks both programs against the specialized stage and times nine executions including process startup and I/O. Both executables receive identical input, including the compiler's final space on each row. Local medians for 2,048 states were 14.74 ms for the ordinary ELF and 7.34 ms for the specialized stage at width 8 with exact fallback. At width 256 with stable labels they took 18.74 and 11.72 ms.

Use `s3 stages --refine-loops -o target/stages` to install the ordinary program as `walk-refine` in an existing stage directory. Restore the faster default with `s3 stages --refine -o target/stages`. The production packing test runs the compiled helper, verifies its partition and checks stop bits and inline data.

Use `line <_ {~line~} row /l row count #l` for space-delimited signed rows. Use a single space between numbers and an optional trailing space. Each split replaces the previous list. A line can instead be compared with a literal tag before a conditional call. A consumed line cannot escape as a scalar. Literal messages and tags accept 1 through 128 bytes. Within one body, successful scalar reads and unconditional stores let the Slang compiler omit later initialization checks. An indexed read can miss, so it alone proves nothing about its destination.

### Distinct scan diagnostics

[The resume example](examples/byte-resume.s) uses the success flag of `byte_hist` to validate the hex line before scanning from byte two. Its two failure scripts print different messages and exit with 64 for malformed hex or 65 for a short decoded line. Starting exactly at the end succeeds. The compiler can eliminate an unused histogram because the live reader already checks its byte domain. It preserves both source branches, including weighted totals, and requires the `elf7` response from external assemblers. The separate diagnostics currently support constant messages and byte-sized exit codes. The input reader reserves cursor 4,294,967,295 for a failed decode.

### Timing general native loops

The Slang emitter forwards immediate scalar results and successful indexed reads in the result register. Misses reload the old destination with its initialization check. The row reader consumes a buffered digit and space together, falling back to the signed parser at buffer edges, signs, larger numbers and line endings. The refiner now computes one remainder per row. Its weighted sum fits a signed word under the existing graph limits. Equality still compares every ordered successor.

For an end-to-end comparison save the release CLI and `examples/standalone-refine.s` from `fc9ddd1` and set `S3_BASELINE` and `REFINE_BASELINE` to those paths. Run `python3 tools/bench_refinement.py`. Each row is a separate executable and includes startup and I/O. The middle measurement includes input, the initial weight partition and one projection. The complete output must match the independent specialized helper. Nine alternating trials after warmup gave these local medians.

| 2,048 states | Earlier (ms) | Current (ms) |
| --- | ---: | ---: |
| Read 256 columns | 9.56 | 6.24 |
| Read and project 256 columns | 15.56 | 9.34 |
| Complete 256 columns | 21.75 | 16.86 |
| Complete 8 columns through exact fallback | 21.31 | 18.37 |

A second run gave 20.77 and 16.04 ms for the wide graph and 16.36 and 15.63 ms for fallback. Short reads varied enough that the overall fallback gain needs more sampling. The specialized default remains faster.

## Scoped imports and literal files

Run `python3 tools/check_modules.py` after building the release CLI. The [scoped example](examples/scoped.s) uses the ordinary [Slang selection code](core/std/modules.s). A [declarative file](examples/table.s) supplies a list of names and a delayed implementation. Discovery captures that quotation and a selected binding invokes it directly. Other top-level statements still execute during discovery. With literal file paths and export names, specialization executes the selection during compilation. The compiler caches each parsed file by its path spelling for one build. A local script binding takes precedence over a cached file. The cache holds code only. Arguments, local helpers and results belong to each call.

The check compares both compiled modes with the interpreter, including a module that branches on the argument count. Removing the source after compilation leaves the standalone ELF usable. Strict native checks its recorded inputs at startup and diagnoses the missing file. A new standalone build also diagnoses the missing source.

When the current line has a runtime length, the specializer can still compile condition negation. The instruction drops the entire current line, reverses the condition and preserves the enclosing frame. Run the CLI report test `strict_negation` to compare that behavior with the interpreter.

### Repeated transition columns

After a split with at least four passes left in the original budget, the refiner uses the first and last target to select one candidate column. It removes a column only after comparing all raw targets. A collision can leave redundancy, but cannot merge distinct transitions. The retained columns stay in source order. When only one remains, the state index addresses its cell directly. At widths of 64 or more, compare successor classes directly. Up to three distinct rows of each previous class serve as representatives. Tentative group IDs stay separate from the old labels. If a fourth variant appears in any class, discard the tentative IDs and let the hashed pass process the original partition. A completed split consumes the original cell count once. A stable pass ends refinement.

Run `git show 8576e95:examples/standalone-refine.s > target/prior-columns.s` then `REFINE_BASELINE=target/prior-columns.s python3 tools/bench_refinement.py`. Both sources use the current release CLI. The following figures are the medians of three runs, each using nine alternating complete executions after warmup. Every result matched the specialized stage.

| 2,048 states | Before (ms) | After (ms) |
| --- | ---: | ---: |
| 8 repeated columns | 5.134 | 4.468 |
| 8 alternating columns | 14.152 | 6.572 |
| 256 repeated columns, stable | 12.572 | 8.238 |
| 256 distinct permutations, stable | 18.733 | 15.683 |

A separate comparison rotates each executable through all three timing positions. All graphs have 256 distinct columns. The early split changes the first cell of the first repeated class. The late split changes the very last cell.

| Wide graph | Before (ms) | After (ms) | Specialized (ms) |
| --- | ---: | ---: | ---: |
| Early split | 31.334 | 28.463 | 17.404 |
| Late split | 33.642 | 27.765 | 19.182 |
| Stable | 21.880 | 19.456 | 16.266 |

One late-split run regressed from 33.74 to 36.99 ms. The specialized helper remains the default. The checks also interleave classes with a fourth variant to exercise recovery after tentative IDs have already been assigned.

### Final wide splits

The buffered row reader handles one through four digits followed by a space. It advances the input cursor only after checking every digit and the delimiter. Longer values, negative numbers and refills take the existing checked path.

When fewer than two rounds remain, the Slang refiner tests the first and last columns of a wide graph for unique destinations. If either column is injective, every raw row differs. Only an actual split forces the final comparison and permits assigning a distinct ID to each state. A stable partition keeps its IDs. Duplicate destinations in both columns lead to the [sampled comparison](#changing-wide-tables). The regression cases include a last-row duplicate and a permutation that stabilizes on the second round.

Build the release CLI at `0366144` as `target/pre-source` and store that revision's refiner as `target/prior-wide.s`. Run `S3_BASELINE=target/pre-source REFINE_BASELINE=target/prior-wide.s python3 tools/bench_refinement.py`. Two runs of the 2,048 × 256 comparison gave the following medians in milliseconds. Each run rotates the three executables across nine timed trials after warmup and checks all class IDs.

| Graph | Previous Slang | Current Slang | Specialized |
| --- | ---: | ---: | ---: |
| Early split | 30.067 / 29.084 | 9.391 / 9.442 | 16.773 / 18.370 |
| Late split | 29.744 / 28.733 | 16.158 / 12.538 | 17.466 / 17.941 |
| Stable permutation | 15.287 / 16.264 | 9.578 / 9.299 | 13.131 / 15.339 |

Reading distinct columns alone fell from 12.778 to 7.904 ms in the second run. Results on repeated columns varied. The full 256-column repeated case went from 7.179 to 8.044 ms in one run and from 7.741 to 7.325 ms in the other. The following comparison includes changing rows without a unique endpoint column.

### Changing wide tables

The final pass starts only after a real split. Equal prior classes and equal raw transitions imply equal projected transitions. This lets the refiner compare raw rows directly from the old partition. If neither endpoint is injective, the prior class and three sampled destinations choose a bucket. Sharing an ID still requires a match on the prior class and every destination. A fourth distinct candidate in one bucket discards the tentative IDs and runs the full hash comparison.

```sh
git show 7f872cd:examples/standalone-refine.s > target/prior.s
REFINE_BASELINE=target/prior.s python3 tools/bench_refinement.py
cargo test --offline -p s3-core --lib ordinary_refiner
```

The changing graphs use 2,048 states, 256 columns and pairs of identical rows. Two interior edits create three variants in an old class. The collision case makes all sampled destinations equal. [The production test](core/src/bend/standalone/walk.rs) checks each stage against the expected IDs, packed offset, all 262,144 remapped transitions including stop bits, the 256-byte class map and the trailing input.

Nine-run medians in milliseconds include input and output. The benchmark rotates the execution order and checks every result. All three columns measure Slang implementations.

| Graph | Slang at 7f872cd | Updated Slang | Specialized stage |
| --- | ---: | ---: | ---: |
| Duplicate endpoints | 46.874 | 31.533 | 41.319 |
| Identical sampled destinations | 45.484 | 28.151 | 32.272 |
| Early split | 51.220 | 71.464 | 78.415 |
| Late split | 49.411 | 58.185 | 84.328 |
| Stable permutation | 18.284 | 18.498 | 23.420 |

The changing cases improved in this run. Early and late splits took longer than the previous revision. The specialized stage remains the default. Use `s3 stages --refine-loops` for the ordinary Slang program.

### Stable list lengths in numeric loops

The Slang emitter records the first indexed list in a script. If the script reads and updates that list, ends with a self tail and preserves the length, callers load it into r9d once. Each access still normalizes negative indices and checks the bounds. A missed write leaves the list alone. A missed read keeps its previous destination, including an uninitialized slot.

Calls, including conditional calls, disable the optimization. So do a clear, append or input replacement of the tracked list and any resize before the first index. Writes to existing cells preserve the length. [The checks](tools/check_refinement.py) inspect the generated comparisons, call a script again after a resize and compare the output with the interpreter.

Use the release CLI from `1d51057` as `S3_BASELINE` for both `tools/check_refinement.py` and `tools/bench_refinement.py`. Loading bounds for read-only loops slowed short graph comparisons. At the time of that measurement the narrower rule left the complete refiner byte for byte unchanged. Later source changes alter that comparison. Median compilation with the embedded reader took 21.42 ms before and 23.11 ms after. With this change, [the front-end check](tools/check_frontend.py) measured 24.21 ms embedded and 13.61 ms staged in a separate run.

Three runs of three million indexed updates gave the following medians of the per-run medians. Each run alternated the binaries for 15 measured trials after warmup. There was no consistent speedup.

| Index | Earlier (ms) | With the length in r9d (ms) |
| --- | ---: | ---: |
| First element | 9.068 | 9.176 |
| Last element | 7.776 | 7.665 |
| Increasing index, mostly misses | 8.708 | 8.740 |
