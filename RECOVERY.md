# s³ recovery and compiler experiments

Start with a program that the machine can run. Keep its line, names, flags, effects and output observable while changing how it runs. For arithmetic, compare the resulting values before comparing the instructions.

## Rebuilt since the import

- The archived `store/refs.rs` defines reverse and invert flags. The recovered reader opened a packed v11 file produced by Slang and returned 4,097 bytes each for the original, reversed, inverted and reversed-inverted records. CRC-32 values were `40943629`, `1578c254`, `e7c5582f` and `b229ac52` in that order. Arbitrary one-byte masks use the separate [FLATSDBX format](DATA.md#transformed-borrows). An independent check used a 257-byte pseudorandom sample, seed 774, in batches of 32 transforms. All 512 forward and reversed views matched after commit and rollback.
- [Slang leaf storage](DATA.md#a-flatsdb-leaf-in-slang) writes the recovered v11 kind-10 layout. The [compatibility test](core/tests/data.rs) compares every byte against a fixture from the archived Rust store/page.rs encoder, then loads that fixture independently. The fixture covers three inline records with a shared prefix. The [multi-page module](DATA.md#multi-page-flatsdb-in-slang) adds branch, overflow, metadata and commit pages. The recovered store reader opened a Slang-generated file with two commits, three leaves and an 8,200-byte value. After corrupting an overflow page, the Slang reader restored transaction one and published a replacement that the recovered reader could read. A second check used seed 139, four commits of 18 randomized edits each and payloads from zero to 5,000 bytes. Slang and the recovered reader agreed with the reference data on all 37 remaining keys in a 49-page file. Both readers checked lengths and CRCs. Replaying the same edits with [packed storage](DATA.md#group-values-by-size-and-share-byte-ranges) yielded 35 pages (140 KiB) across the two generations. The recovered reader matched the reference lengths and CRCs. A two-record check rearranged three 1,024-byte blocks from the first value into two borrowed ranges in the second. The recovered reader returned 3,072 bytes for each value with CRC-32 checksums `11cb6544` and `59c60b6f` respectively. The reader check used the local recovery harness with its adapted pager. Arbitrary original stores and secondary indexes still need import support.

- [Data words](DATA.md) add strict JSON and pointer operations, UDP, hex conversion and a transactional snapshot store. The original FlatsDB engine was located in a separate archive.
- [s3 llvm](tools/llvm/README.md) lowers numeric forks from the shared typed residue. Three s programs resolve blocks, select numeric instructions and write LLVM IR. The Rust host links the compiled loops. [Repeated map measurements](#repeated-maps-and-block-traversal) cover ownership and worker scheduling.
- The corpus now has 28 output fixtures, of which 26 run on the page machine. The counts below describe the original import.

## December 17 archive audit

Compared with Slang `8e699a5`. The two uploads contain independent Git histories. The original archives and their private Git metadata remain separate from this repository.

| Archive | SHA-256 | Head | Reachable / unreachable commits |
| --- | --- | --- | --- |
| `s3-0.3-bend(11).tar.gz` | `e26f1e8f866ce12356cd2484a35a95468ee2b6bd1153ddd6c1a6f19ab1550265` | `3269e81` | 79 / 4 |
| `flats(19).tar.gz` | `8ebd39e363d36eb0ac7d90e56cfdd0c376a95c901ac23f6315b8bcf4a1a96955` | `65fe3b6` | 32 / 10 |

All 285 tracked paths from the November 10 Slang tree still exist. 243 match byte for byte. Its last core change is `0bd9d77`, also present in the December import. The unreferenced revisions include earlier compiler and numeric experiments. No later compiler surfaced in this archive.

The November 9 Flats tree contains 126 tracked files. Its unreferenced revisions include staging, table and commit relocation work. Three parts matter for Slang recovery.

- `vendor/s3-core/VENDORED.md` identifies `names-store` at `8b7919a`, a line absent from the other upload. See `src/store.rs` and `src/rt.rs` under that vendor directory for `NameStore`, `FileStore`, `S_STORE`, dirty persistent names and `^sync`. Use this older core as a behavioral reference. Replacing the active compiler would discard later work.
- `src/sq.rs` binds a query to a transaction, including permissions, dry runs, stored programs, result rows and persistent names under `s/<space>/`. An implicit transaction differs from the current named snapshot handles.
- `src/store/` and `SPEC.md` document binary `FLATSDB2` version 11. Reading older metadata versions 4 through 10 can lead to a version upgrade on commit. Never use an original file for these tests. Keep the [JSON snapshot store](DATA.md) separate.

### Reopen fixture and storage failure

Copy [slang_reopen.rs](tools/recovery/slang_reopen.rs) to `tests/slang_reopen.rs` in a disposable Flats checkout. Run these commands there with the original dependencies available.

```sh
cargo test --locked -p flatsdb --features s --lib sq::tests
cargo test --locked -p flatsdb --features s --test slang_reopen
cargo test --locked -p flatsdb --features s --lib model_operations_with_gematria_queries
```

The local offline check isolated the library and vendored core. A temporary read-only Linux shared mapping replaced unavailable memmap2 in the scratch pager. The server was excluded. All seven query tests passed. The additional fixture committed `^seen = 7` and `p/a = alpha`, observed `beta` during a dry run and recovered both original values after reopening.

The wider debug suite aborted after 95 passes. The model test reproduced the failure alone with default seeds. Vacuum commits reached `encode_free` at `src/store/mod.rs:343`. The sorted free-page ranges overlapped, so `s - prev` underflowed at line 316. Cleanup then panicked on a poisoned lock. Reproduce on the stock pager and trace duplicate page ownership before enabling writes. Silently deduplicating the list could hide a reclamation error.

## What survived at import

The import starts at GitHub `83748db` and applies the tracked source from archive tip `47b6d9ce4c4d9037bfe1324eae63216d3a3ab473`. The archive has 80 reachable commits. The last core change is `0bd9d77` on 10 November 2026. The 9 December commit updates the site and generated page assets. Four unreferenced commits contain earlier edits to the compiler and a bead test, including a work-in-progress implementation of input-word dispatch.

The import keeps the repository licence, its esbuild 0.28.1 manifests, generated test pages and ignore rules. Original commit metadata and the private Git directory stay in the archive. Its SHA-256 is `9c4f11a15b3c75b8022f21928ae2f74b280a518f7b155c440b116a6da7dd55db`. Keep that archive for history. For any later snapshot, compare its tracked tree with the archive tip first. Look for client programs and fixtures as well as implementations, especially database files and examples of the missing words.

| Area | Evidence at import | Gap at import |
| --- | --- | --- |
| JSON | [J, parser and writer](core/src/json.rs), world text conversion, Studio messages | A general s API for JSON values and paths |
| TCP | [Client, listener, accept and EOF fixture](core/tests/cases/rs_tcp.s), [runtime](core/src/rt.rs), [native I/O](core/src/bend/prelude.rs) | Additional socket operations and UDP datagrams |
| FlatsDB | [Plans](site/plan.html#flats) name `db_get`, `db_put`, `db_keys`, transactions, persisted names and compiled queries | Engine, file format and bindings absent here |
| Pixel shaders | [Canvas](core/src/pix.rs), [shader](examples/shade.s), [fork fusion](core/src/bend/forkfuse.rs), SIMD, PNG/BMP, live frames | [WebGPU design](WEB.md) survives. The s-to-WGSL emitter and `s3 web` command are absent |
| Sound | The plans mention recording, playback and waveforms. The [triangle](examples/triangle.s) in this branch is new | Audio I/O words, streaming DSP and Studio playback |
| Games | [Live input](examples/live.s), [frame server](server/src/live.rs), [worlds](WORLDS.md), zones, tracks, devices, levels and the room | A repeatable simulation loop tying input, sound, rendering and saves together |
| Compilation | [Partial evaluation and shared IR](core/src/bend/mod.rs), Rust and Bend writers, [incremental pieces](core/src/bend/pieces.rs) | Independent LLVM backend and a compiler written in s |

The JavaScript page machine and Studio's Three.js shaders have a different job from compiling arbitrary numeric s forks to GPU programs. The active Studio uses the Rust server and browser. Treat BEVY.md as design history.

## Reproduce the baseline

Run `python3 tools/check_release.py` from the repository root for the [current CPU baseline and production roadmap](PRODUCTION.md). The commands below reproduce the original checks. Build first because some integration tests look for the release CLI and otherwise return early.

```sh
cargo build --release --locked
cargo test --release --locked
node studio/web/test/corpus.mjs
node studio/web/test/beads.mjs
node studio/web/test/blodra.mjs
node studio/test/datum.test.mjs
node studio/test/walk.test.mjs
python3 tools/triangle.py
python3 tools/parity/compare.py --lanes 65535 65536 1000000 --rounds 32
```

The JS corpus, beads and walk runners now exit unsuccessfully on mismatches. Bend execution requires a separate Bend installation. The 26 output fixtures under `core/tests/cases` include TCP and threads. The JS runner exercises 24. A successful native build can include the machine, so require an explicit check against fallback when measuring native code.

[triangle.s](examples/triangle.s) uses one lane per sample. Its triangle has period 128 at 48 kHz, peak magnitude 0.5 and a 256-sample ramp at either end. [The checker](tools/triangle.py) compares interpreter and native output, checks all 48,000 samples against an independent formula and writes mono PCM16 to `target/triangle/triangle.wav`. Python packages the samples. Synthesis runs in s.

### Checks during recovery

- The locked release build succeeded on Linux. All 26 corpus programs matched under both `run` and `build`. The 17 native input fixtures matched the machine. A separate native run of `rs_tcp.s` matched its recorded output.
- The interpreter and native executable produced the same 512 × 512 `shade.png` (SHA-256 `0064eb466240af6f4982884a319c1c1583e67c66216161bfabb390a25a85578d`).
- The JS checks reported 24 matching corpus cases, 38 bead checks and 300 matching walks. The datum and walk tests also passed.
- The folding tests found the core library after updating lookup for Cargo's nested test layout. SIMD tests now check the actual CPU ceiling when AVX-512 is requested on an AVX host. The snapshot reuse test checks both state and latency. Its sub-millisecond assertion was intermittent here, even when the same state was reused correctly.
- External Bend execution, interactive Studio use, a physical GPU and real-time audio were outside these checks.

## First performance result

[The harness](tools/parity/compare.py) compiles [s](tools/parity/lanes.s) and [hand-written Rust](tools/parity/hand.rs) with identical rustc flags. Both iterate `x ← (2x + 1) / 3` over a column initialized from runtime arguments. Eight untimed runs compare every printed value with the machine, including both sides of the 2,048 and 65,536 boundaries. Timed runs alternate order and check the length and item 5. They include process startup, column construction, computation and output. Raw samples, affinity, flags and toolchain go into `target/parity/results.json`. Each invocation replaces these results.

Inspect `native.rs`, `native.ll`, `hand.ll`, `native.s` and `hand.s` under `target/parity`. Here the final two files contain assembly. Search for `fdiv` in the IR and `vdivpd` on x86-64. The generated program has vector arithmetic, as does Rust. The Rust reference overwrites a single column. The original generated code took a separate output column from a ring and started scoped workers for each sufficiently large fork. See the updated measurements below for the new native path.

Two Linux x86-64 runs with rustc 1.100.1 showed the same jump. Here are median milliseconds from the second run, after the other builds finished, with 32 rounds and seven timed processes per cell. This is a shared host. Repeat on the target hardware before choosing a policy.

| Lanes | s native | Rust | s native, one CPU | Rust, one CPU |
| ---: | ---: | ---: | ---: | ---: |
| 65,535 | 10.65 | 5.35 | 3.84 | 3.56 |
| 65,536 | 118.68 | 5.65 | 4.06 | 2.47 |
| 1,000,000 | 244.55 | 58.02 | 55.87 | 27.21 |

For the single-CPU control, prefix the same command with `taskset -c 0` on Linux, using a CPU available to the process. At 65,536 elements the native kernel starts splitting over cores. Pinning removes the large jump. Test worker reuse first, then an in-place path for a uniquely held input with one output and no cross-lane reads. Measure each change separately. Keep a test where a second name still reads the old list. Check negative remainder, signed zero, NaN and rounding independently before changing floating-point operations.

## The linked LLVM loop at 18b344a

Run `python3 tools/parity/compare.py --llvm --lanes 65535 65536 1000000 --rounds 32` after [setting up the object writer](tools/llvm/README.md). These medians come from seven processes per cell on a shared Linux x86-64 host with llvmlite 0.50.0, LLVM 22 and rustc 1.100.1. All three executables passed the eight complete output comparisons. Times include startup and list construction.

| Lanes | s native (ms) | s llvm (ms) | Hand-written Rust (ms) |
| ---: | ---: | ---: | ---: |
| 65,535 | 17.15 | 14.39 | 7.82 |
| 65,536 | 188.20 | 8.07 | 6.61 |
| 1,000,000 | 242.08 | 44.56 | 37.58 |

The linked loop processed four doubles per vector instruction with a scalar tail. It used one thread and updated the unique column in place every round. The large jump at the worker threshold disappeared in this run. Several changes contribute, including thread scheduling, allocation and code generation. Shared-host timings varied substantially. At one million elements individual LLVM runs took 24–97 ms. Measure again on the target CPU before drawing conclusions about parity.

[The mixed test](tools/llvm/mixed.s) caught a separate rounding difference. For a constant exponent of 0.5, rustc emitted square-root instructions while the interpreter evaluated a runtime power. On this host they differed by one representable step at 2921 and 3541. The Rust writer now keeps that literal opaque to the optimiser at the power call. This trades the square-root shortcut for agreement with the machine on the fixture. Other math libraries and floating-point optimisations still need independent checks.

## Native arithmetic and the next self-hosting step

[lower.s](core/src/bend/lower.s) now turns an expression graph into typed SSA instructions. [llvm.s](core/src/bend/llvm.s) writes those instructions as LLVM. At commit `9b31471` Rust still extracted the graph, flattened pure branches, resolved calls and linked the object. Both s stages run interpreted during compilation. Both can also be compiled with `s3 native`. Twelve graph fixtures and four rejected graphs agree across these two modes. Nine complete modules match the output of commit `18b344a` byte for byte.

### Separate allocation from scheduling

[isolate.rs](tools/parity/isolate.rs) uses one Rust kernel with five execution strategies. It checks every final element by f64 bits outside the timed section. Each measurement covers 32 rounds and excludes initial list construction and process startup. Modes rotate between trials. The table gives medians in milliseconds over ten repetitions after warm-up on a shared Linux x86-64 host with nine available CPUs.

| Lanes | Unique in place | Shared, copy every round | Spawn one each round | Spawn nine each round | Nine chunks, all rounds per chunk |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 65,536 | 1.18 | 2.30 | 13.99 | 176.75 | 3.34 |
| 1,000,000 | 21.45 | 79.04 | 43.95 | 143.01 | 12.03 |

The final column changes both scheduling and cache locality. It requires independent elements and unobserved intermediate states. The compiler at `9b31471` still ran a complete pass per round. The subsequent change below applies this strategy to eligible loops.

### Native compiler change

For one live numeric result and up to four straight-line arithmetic operations, `s3 native` now passes a unique column directly to a SIMD loop. A shared input uses a separate reusable output so an alias still sees its original values. Fresh output buffers are initialised before taking mutable slices. Calls, branches, canvas writes and remainder keep their previous kernel selection. Remainder can retry an entire column, so it still needs the original input.

At `9b31471`, the compiler allowed one worker per full 1,048,576 elements, with a minimum of one and a cap at available CPUs. The first split occurs at 2,097,152. This is a conservative heuristic based on the measured cost of starting threads. `S_FORKS=1` reports the actual ownership path and worker count. The checks cover separate and in-place results at 17, 65,536 and 2,097,155 elements, including a partial final chunk.

### End-to-end measurements

These are milliseconds for 32 rounds, median of nine processes per cell including startup and list construction. The two native emitters and hand-written reference use the same rustc 1.100.1 optimisation flags. The hybrid build uses the CLI's normal rustc settings and llvmlite 0.50.0 for the kernel.

| Lanes | Native at 18b344a | Updated native | s llvm | Hand-written Rust |
| ---: | ---: | ---: | ---: | ---: |
| 65,535 | 13.48 | 9.91 | 10.93 | 7.36 |
| 65,536 | 142.93 | 5.79 | 10.24 | 5.18 |
| 1,000,000 | 201.61 | 39.35 | 50.46 | 38.84 |

The 65,536 jump disappeared for this arithmetic program. At one million elements the updated native median was 1.3% above Rust. Individual times ranged from 35.46 to 59.42 ms for native and 30.27 to 68.99 ms for Rust. The spread exceeds that difference. The measurements establish a large improvement over the previous compiler on this host. They cannot establish general Rust parity.

To reproduce the comparison, keep an s3 executable from commit `18b344a` at `target/rust-before` or omit both `--reference` options for a current-only check.

```sh
cargo build --release --locked
mkdir -p target/parity
rustc --edition=2021 -O -Ctarget-cpu=native tools/parity/isolate.rs -o target/parity/isolate
target/parity/isolate > target/parity/isolated.csv
python3 tools/llvm/integration.py --reference target/rust-before
python3 tools/parity/compare.py --llvm --reference target/rust-before --lanes 65535 65536 1000000 --rounds 32 --repeats 9
```

## Repeated maps and block traversal

[blocks.s](core/src/bend/blocks.s) walks a postfix encoding of pure blocks. It resolves local bindings, restores scopes, follows calls and merges branch results into a graph. Rust checks the shape of the IR, serialises the blocks and supplies helper addresses. The [compiler checks](tools/llvm/integration.py) exercise the block walker, numeric lowerer and LLVM writer both interpreted and compiled. The three standalone s executables also reproduce the complete parity module byte for byte from a hand-supplied tape, with the test harness providing the headers. The default compiler still runs these stages on the s machine. Parsing, partial evaluation, graph serialisation and host code generation still depend on Rust.

### When rounds can share workers

The native writer recognises a tail loop whose continuing path increments a counter by one, maps one numeric column and passes that result back as the same column. The bound stays fixed and other parameters pass through unchanged. At `4dee1ca` the lane also had to be capture-free. The test must compare the counter against the bound. The optimisation requires whole counters and bounds in the exact unit-increment range of f64. A zero count never enters the loop.

Each index then depends only on its value at the prior round. A worker can take a disjoint slice through every round in order, without waiting for neighbouring slices between rounds. A shared source stays intact. Only the first pass may read a separate input. The remaining passes update the destination directly. There is one scoped group per batch and no persistent process-wide pool.

For at least eight rounds, the current heuristic allows one worker per 262,144 elements, capped at four and at the available CPU count. Shorter batches keep the previous per-worker size. The minimum is one. `S_FORKS=1` reports one event with the round count. LLVM kernels still run once per round. The [dependent](tools/parity/dependent.s) and [observed](tools/parity/observed.s) programs must retain the ordinary loop because they respectively read another index and print intermediate values. Dynamic repeat counts on both native paths now reject nonnumeric, negative, fractional and nonfinite values at loop entry.

### Measured effect

Median process milliseconds for 32 rounds and nine runs per cell, including setup and output. The previous and updated native programs use identical rustc flags. The hand-written Rust reference is single-threaded. The largest updated native case used four workers. All eight complete vector comparisons passed. A separate check compared every element after nine rounds on 524,291 elements.

| Elements | Native at 9b31471 | Updated native | s llvm | Hand-written Rust |
| ---: | ---: | ---: | ---: | ---: |
| 65,536 | 5.65 | 5.08 | 8.56 | 4.31 |
| 1,000,000 | 40.61 | 40.99 | 61.23 | 39.33 |
| 2,097,155 | 131.41 | 90.39 | 114.36 | 120.10 |

At the largest size median time fell by 31%. The one-million-element case showed no clear gain. The shared host was noisy. At the largest size individual updated runs took 58–131 ms and previous runs took 93–249 ms. This experiment changes both worker count and scheduling. It does not isolate their individual contributions.

To reproduce, build a release executable from `9b31471` as `target/before-blocks` and the current compiler as `target/release/s3`. Both scripts also run without a reference binary.

```sh
python3 tools/llvm/integration.py --reference target/before-blocks
python3 tools/parity/compare.py --llvm --reference target/before-blocks --lanes 65536 1000000 2097155 --rounds 32 --repeats 9
```

### Compiled stages and invariant captures

Use [the compiled stage commands](tools/llvm/README.md#run-compiled-s-stages) to feed real compiler output to the standalone s programs. Nine complete LLVM modules matched both the embedded path and `4dee1ca` byte for byte. At `d970348`, the s scanner found plain main-file token boundaries, including nested braces, quotes and angle names. Rust handled token classification, bead syntax, nested scripts, partial evaluation and the host build at that point.

The native loop proof now allows numeric literals and f64 parameters passed unchanged through the tail call. The counter and updated list are excluded. The [gain and bias example](tools/parity/invariant.s) reads both scalars at runtime. The [counter example](tools/parity/counter.s) reads a different value each round and must retain separate passes. Worker thresholds are unchanged.

With 524,291 elements, gain 2 and bias 1, the old native trace recorded nine single-round dispatches. The new trace recorded one two-worker dispatch for all nine rounds. Both outputs matched byte for byte and every element matched `512 * (i + 1) - 1` for zero-based index `i`. This measures dispatch count only.

### Nested script prediction

[Examples and commands](tools/llvm/README.md#predicting-nested-scripts) show a four-way scalar expression and a runtime choice between two whole maps. Both previously required the machine for computed `~`. The scalar host now uses the two original conditions and arithmetic. The map host selects an LLVM kernel once, outside the loop. No per-element script construction or parsing remains in that example.

The opt-in s scanner now runs on demand for plain nested bodies. The compiler shares syntax by source text and specialises execution in the caller's current state. The runtime learns transitions between evaluated bodies and checks each prediction before entering a new frame. This preserves replacement visibility, writes and breakpoints. Arbitrary new source still needs normal resolution. Rust still handles classification, bead syntax, partial evaluation and bootstrapping.

The predicted map produced byte-identical LLVM to [two named functions](tools/llvm/named-map.s). To isolate runtime target reuse, run `python3 tools/parity/eval.py --reference target/before-nested` with a release binary from `d970348`. The test alternates two bodies 20,000 times, including process startup, over eight interleaved runs per binary. Median time fell from 13.54 to 10.29 ms for short bodies on this host. With 8,192 spaces added to each body it fell from 352.84 to 13.52 ms. The padded case deliberately stresses text lookup. Short-run timings overlapped and neither result estimates general application performance.

### Shared prefixes and choices inside a lane

The native and LLVM backends now [share arithmetic and lift fixed choices](tools/llvm/README.md#choices-inside-a-lane). On the x86-64 test host the lane-choice and named-map examples emitted byte-identical LLVM modules and kernel object files using the repository's llvmlite writer. The comparison covers kernels only. The element-dependent example retained one vectorisable loop with a comparison and select. The numeric capture example matched the interpreter on lists of 0, 1, 19 and 2,049 elements.

### Bounded specialization of multiple choices

[Two fixed operators](tools/llvm/README.md#multiple-fixed-choices) previously left one Rust map with text comparisons inside the loop. The host now selects one of four numeric kernels before iteration. The predicted and explicitly named versions each dispatched once in every case, with byte-identical LLVM IR (1,872 bytes) and kernel objects (2,376 bytes, including 1,226 bytes reported as text by GNU size) on Linux x86-64 using llvmlite 0.50.0. These sizes exclude the host executable. A third independent binary choice exceeds the four-kernel limit and keeps the original Rust map.

### Sharing equivalent paths

The [map planner](core/src/bend/choices.rs) now limits distinct computations to four and separately caps planning at 63 binary splits. It tracks repeated decisions and compares arithmetic in execution order using exact constant bits and consistent local variable renaming.

On the same platform, [eight paths through two equivalent scripts](tools/llvm/lane-alias.s) moved from one generic Rust map to four kernels byte-identical to the named version in both IR and object form. [Three uses of one operator](tools/llvm/lane-repeated.s) moved from a generic map to two kernels (1,022 bytes of IR, 774 bytes of text). [Overlapping choices](tools/llvm/lane-overlap.s) dropped from four kernels to three, reducing IR from 1,872 to 1,404 bytes and text from 1,206 to 894 bytes. Each of the 14 specialized cases dispatched once per map in both native and LLVM builds. Eight independent combinations retained one generic Rust map. These measurements exclude host dispatch code and make no runtime speed claim.

### Parameterized numeric kernels

[Coefficient selection](tools/llvm/README.md#selecting-coefficients-before-a-map) now happens before map dispatch in the native and LLVM backends. With the same x86-64 toolchain, choosing between multiplication by 3 and 5 went from two loops to one. Compared with commit `75aa9ec`, LLVM IR fell from 850 to 422 bytes, kernel object size from 1,424 to 776 bytes and GNU size text from 486 to 187 bytes. The new IR and object matched a direct numeric capture byte for byte. Both versions used vector multiplication and a scalar tail. Choosing between 2 and 5 retained the original IR and vector addition for doubling. Sizes exclude the host.

Eight combinations of gain, offset and final operator previously kept a generic Rust map. They now emit two LLVM kernels, with one dispatch per invocation. All 16 new cases matched the interpreter on both backends, including a fractional coefficient combined with an existing numeric capture.

### Numeric words in predicted scripts

A [captured numeric word](tools/llvm/README.md#numeric-words-inside-a-script) now qualifies for the same host selection as a whole arithmetic script. Previously the Rust writer could emit numeric code while LLVM rejected the formatted text comparison. On Linux x86-64 with llvmlite 0.50.0 the gain fixture matched the direct numeric capture byte for byte (422 bytes of IR, 187 bytes of object text). The two-word fixture matched the whole-script affine version (1,010 bytes of IR, 654 bytes of text). These comparisons exclude the host. The mixed `05` fixture keeps the original Rust map.

### Checking backend selection

[Backend reports](BACKENDS.md) expose the compiler's final map choices after liveness, specialization and fusion. The strict option prevents native builds from silently embedding the machine and LLVM builds from leaving maps in Rust. The data and linked LLVM tests read the JSON report. Runtime traces still check dispatch counts, copies and repeated rounds.

### Independent control and proxy calls

[Control words](CONTROL.md) add protected value comparisons, guards, ordered matches and paired script accessors on the machine, page and compiler paths. The numeric fixture lowers to one LLVM kernel. The input-driven match fixture exercises three choices and a default.

Next, generate seeded differential tests for the language and reduce mismatches to permanent fixtures. Start with nested control, proxy writes, aliases and fallback. For the next compiler experiment, see the [project roadmap](ROADMAP.md). Check the JSON counts and runtime trace independently.

## Original rebuild order

These are proposed milestones. Only the surviving fixtures and documented names are evidence of the earlier interface.

1. **Recover data semantics.** Start with a nested game save containing arrays, empty text, `null`, a missing key and the literal `404`. Distinguish absence from every storable value. Specify key order, duplicates, Unicode escapes and the precision limit of f64. Round-trip the fixture through the machine, native code and page. Keep the world serializer compatible.
2. **Complete sockets.** Preserve the TCP fixture. Give UDP a datagram operation that returns bytes, sender and length together. A zero-byte datagram must survive. Exercise loopback on ephemeral ports, binary payloads, timeouts, truncation, close and errors. Mark I/O as an outside effect so folding stops before it. Check native lowering in `pe.rs` and the I/O prelude.
3. **Reconnect FlatsDB.** The source and query examples are recovered. Seek an old store with known results. Freeze read-only fixtures before choosing a format. Behind a small adapter, test put/get/keys, ordered iteration, deletion, rollback and reopen. Save dirty persistent names in one transaction per sync. Run an s query interpreted and native against the same snapshot. Require a compatibility test before writing any legacy file.
4. **Sound and games.** Replace the WAV helper with a native PCM sink and a reference encoder. Keep sample generation in s. Split continuous audio into blocks and verify the same samples across block boundaries. At 48 kHz and 60 simulation ticks per second, render 800 samples per tick. Replay a seeded input log at different display rates. Compare world state, PCM and frame hashes. Add a small playable scene that saves and resumes halfway through the replay.
5. **GPU.** Follow [WEB.md](WEB.md) from the existing residue. Emit a JS f64 reference first, then lower one numeric fork to WGSL. Test odd lane counts and bounds. Fuse `px=` into the texture only if the columns have no other reader. Present with `px>`, read back on demand and verify a frame against `shade.s`. Use exact bytes for the CPU path. Set explicit per-fixture tolerances for f32 and fall back when a precision-sensitive branch changes the result.
6. **Self-host in stages.** Start in parallel with a stable text dump of the typed residue, including effects and source positions. Write a small s program emitting LLVM IR for the parity loop. Compare that third executable with both existing binaries. Then move the reader, name resolution, partial evaluation and lowering into s one component at a time. Use the Rust compiler to build stage 1, stage 1 to build stage 2 and stage 2 to build stage 3. Compare normalized IR and observable behavior at stages 2 and 3. Track any Rust runtime dependencies separately from compiler independence.

For every new word, add an executable example and a failure case, update the command docs and specify which backends can execute it. Commit each working slice with its fixtures and push the branch. Keep a separate periodic Git bundle of all refs and check it with `git bundle verify`. Include uncommitted work in a checkpoint commit before making a bundle.

### Sharing loops across predicted alternatives

Relative to `e1f1022`, the [three-gain program](tools/llvm/lane-word-many.s) went from two kernels to one in strict native and linked LLVM output. On Linux x86-64 with llvmlite 0.50.0, LLVM IR fell from 847 to 422 bytes, the kernel object from 1,336 to 776 bytes and GNU size text from 435 to 187 bytes. Both the three- and four-gain kernel objects matched the direct numeric version byte for byte. These sizes exclude the host.

A local microbenchmark isolated the generated selector using the previous formatting helpers and the new numeric tests, returning the selected gain in both cases. With rustc -O, alternating runs of 600,000 calls cycling through 3, 5 and 7 with black-box inputs and outputs gave median times of about 106 ns and 2 ns per selection across ten runs. Selection runs once per map. This excludes list preparation, kernel dispatch and loop execution. Median wall time for 50 interleaved CLI invocations per version emitting strict LLVM IR was 5.75 ms before and 5.21 ms after, including startup. The middle halves overlapped substantially, so compile-time improvement remains unproven.

### Cost of expanding predicted scripts

The [planner](core/src/bend/choices.rs) first shares compatible arithmetic and removes duplicate bodies. Compared with `cca3298`, it can now specialize five through eight distinct simple kernels under a [2 KiB estimated text budget](tools/llvm/README.md#multiple-fixed-choices). This is a code-size policy. Larger programs can still run faster when specialized.

Calibration on Linux x86-64 used generated alternatives cycling through addition, subtraction and multiplication. The table compares the estimate against GNU size text for llvmlite 0.50.0 objects. The last two rows used an experimental compiler with the eight-kernel cap alone to measure the code that the final policy declines.

| Distinct loops | Operations each | Estimated bytes | Observed bytes | Final plan |
| ---: | ---: | ---: | ---: | --- |
| 5 | 1 | 1,240 | 1,230 | Specialized |
| 8 | 1 | 1,984 | 1,974 | Specialized |
| 6 | 2 | 1,776 | 1,770 | Specialized |
| 8 | 3 | 2,752 | 2,686 | Generic |
| 8 | 6 | 3,904 | 3,450 | Generic |

For eight one-operation choices, 50 rounds on 4,096 elements took median 53.4 ms with the prior generic native build and 2.7 ms with the experimental specialized build over eight interleaved runs including process startup. With 200 rounds on eight elements the medians were 3.3 and 2.7 ms. These are local samples for one selected arm. Startup, scheduling and competing builds affect wall time. The final compiler reproduced the 1,974-byte kernel measurement. Its complete native executable grew by 77,256 bytes relative to the previous build, including dispatch and CPU-specific versions.

To compare against a local release binary from `cca3298`, use the [benchmark](tools/parity/choices.py) with llvmlite and GNU size available. It prints build times, executable sizes, LLVM text where available and median process times. It samples one result per process. The [multiway differential tests](PRODUCTION.md#replay-a-generated-program) check complete outputs separately.

```sh
python3 tools/parity/choices.py --reference /path/to/previous/s3
```
