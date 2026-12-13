# s³ recovery and compiler experiments

Start with a program that the machine can run. Keep its line, names, flags, effects and output observable while changing how it runs. For arithmetic, compare the resulting values before comparing the instructions.

## Rebuilt since the import

- [Data words](DATA.md) add strict JSON and pointer operations, UDP, hex conversion and a transactional snapshot store. The original FlatsDB format is still unknown.
- [s3 llvm](tools/llvm/README.md) lowers numeric forks from the shared typed residue. An s program writes LLVM IR and the Rust host links the compiled loops. The emitter runs interpreted and compiled.
- The corpus now has 27 output fixtures, of which 25 run on the page machine. The counts below describe the original import.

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

Run from the repository root. Build first because some integration tests look for the release CLI and otherwise return early.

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

Read the JS summary counts. The scripts can report differences without failing the process. Bend execution requires a separate Bend installation. The 26 output fixtures under `core/tests/cases` include TCP and threads. The JS runner exercises 24. A successful native build can include the machine, so require an explicit check against fallback when measuring native code.

[triangle.s](examples/triangle.s) uses one lane per sample. Its triangle has period 128 at 48 kHz, peak magnitude 0.5 and a 256-sample ramp at either end. [The checker](tools/triangle.py) compares interpreter and native output, checks all 48,000 samples against an independent formula and writes mono PCM16 to `target/triangle/triangle.wav`. Python packages the samples. Synthesis runs in s.

### Checks during recovery

- The locked release build succeeded on Linux. All 26 corpus programs matched under both `run` and `build`. The 17 native input fixtures matched the machine. A separate native run of `rs_tcp.s` matched its recorded output.
- The interpreter and native executable produced the same 512 × 512 `shade.png` (SHA-256 `0064eb466240af6f4982884a319c1c1583e67c66216161bfabb390a25a85578d`).
- The JS checks reported 24 matching corpus cases, 38 bead checks and 300 matching walks. The datum and walk tests also passed.
- The folding tests found the core library after updating lookup for Cargo's nested test layout. SIMD tests now check the actual CPU ceiling when AVX-512 is requested on an AVX host. The snapshot reuse test checks both state and latency. Its sub-millisecond assertion was intermittent here, even when the same state was reused correctly.
- External Bend execution, interactive Studio use, a physical GPU and real-time audio were outside these checks.

## First performance result

[The harness](tools/parity/compare.py) compiles [s](tools/parity/lanes.s) and [hand-written Rust](tools/parity/hand.rs) with identical rustc flags. Both iterate `x ← (2x + 1) / 3` over a column initialized from runtime arguments. Eight untimed runs compare every printed value with the machine, including both sides of the 2,048 and 65,536 boundaries. Timed runs alternate order and check the length and item 5. They include process startup, column construction, computation and output. Raw samples, affinity, flags and toolchain go into `target/parity/results.json`. Each invocation replaces these results.

Inspect `native.rs`, `native.ll`, `hand.ll`, `native.s` and `hand.s` under `target/parity`. Here the final two files contain assembly. Search for `fdiv` in the IR and `vdivpd` on x86-64. The generated program has vector arithmetic, as does Rust. The Rust reference overwrites a single column. The generated code takes a separate output column from a ring and starts scoped workers for each sufficiently large fork.

Two Linux x86-64 runs with rustc 1.100.1 showed the same jump. Here are median milliseconds from the second run, after the other builds finished, with 32 rounds and seven timed processes per cell. This is a shared host. Repeat on the target hardware before choosing a policy.

| Lanes | s native | Rust | s native, one CPU | Rust, one CPU |
| ---: | ---: | ---: | ---: | ---: |
| 65,535 | 10.65 | 5.35 | 3.84 | 3.56 |
| 65,536 | 118.68 | 5.65 | 4.06 | 2.47 |
| 1,000,000 | 244.55 | 58.02 | 55.87 | 27.21 |

For the single-CPU control, prefix the same command with `taskset -c 0` on Linux, using a CPU available to the process. At 65,536 elements the native kernel starts splitting over cores. Pinning removes the large jump. Test worker reuse first, then an in-place path for a uniquely held input with one output and no cross-lane reads. Measure each change separately. Keep a test where a second name still reads the old list. Check negative remainder, signed zero, NaN and rounding independently before changing floating-point operations.

## The linked LLVM loop

Run `python3 tools/parity/compare.py --llvm --lanes 65535 65536 1000000 --rounds 32` after [setting up the object writer](tools/llvm/README.md). These medians come from seven processes per cell on a shared Linux x86-64 host with llvmlite 0.50.0, LLVM 22 and rustc 1.100.1. All three executables passed the eight complete output comparisons. Times include startup and list construction.

| Lanes | s native (ms) | s llvm (ms) | Hand-written Rust (ms) |
| ---: | ---: | ---: | ---: |
| 65,535 | 17.15 | 14.39 | 7.82 |
| 65,536 | 188.20 | 8.07 | 6.61 |
| 1,000,000 | 242.08 | 44.56 | 37.58 |

The linked loop processed four doubles per vector instruction with a scalar tail. It used one thread and updated the unique column in place every round. The large jump at the worker threshold disappeared in this run. Several changes contribute, including thread scheduling, allocation and code generation. Shared-host timings varied substantially. At one million elements individual LLVM runs took 24–97 ms. Measure again on the target CPU before drawing conclusions about parity.

[The mixed test](tools/llvm/mixed.s) caught a separate rounding difference. For a constant exponent of 0.5, rustc emitted square-root instructions while the interpreter evaluated a runtime power. On this host they differed by one representable step at 2921 and 3541. The Rust writer now keeps that literal opaque to the optimiser at the power call. This trades the square-root shortcut for agreement with the machine on the fixture. Other math libraries and floating-point optimisations still need independent checks.

The next comparison should isolate scheduling from buffer reuse by running the same Rust kernel on a single thread with shared and unique columns. For self-hosting, move the numeric expression lowering into s next and compare its instruction records with the Rust implementation before switching over.

## Original rebuild order

These are proposed milestones. Only the surviving fixtures and documented names are evidence of the earlier interface.

1. **Recover data semantics.** Start with a nested game save containing arrays, empty text, `null`, a missing key and the literal `404`. Distinguish absence from every storable value. Specify key order, duplicates, Unicode escapes and the precision limit of f64. Round-trip the fixture through the machine, native code and page. Keep the world serializer compatible.
2. **Complete sockets.** Preserve the TCP fixture. Give UDP a datagram operation that returns bytes, sender and length together. A zero-byte datagram must survive. Exercise loopback on ephemeral ports, binary payloads, timeouts, truncation, close and errors. Mark I/O as an outside effect so folding stops before it. Check native lowering in `pe.rs` and the I/O prelude.
3. **Reconnect FlatsDB.** First seek a source snapshot, an old store and a known query result. Freeze read-only fixtures before choosing a format. Behind a small adapter, test put/get/keys, ordered iteration, deletion, rollback and reopen. Save dirty persistent names in one transaction per sync. Run an s query interpreted and native against the same snapshot. Require a compatibility test before writing any legacy file.
4. **Sound and games.** Replace the WAV helper with a native PCM sink and a reference encoder. Keep sample generation in s. Split continuous audio into blocks and verify the same samples across block boundaries. At 48 kHz and 60 simulation ticks per second, render 800 samples per tick. Replay a seeded input log at different display rates. Compare world state, PCM and frame hashes. Add a small playable scene that saves and resumes halfway through the replay.
5. **GPU.** Follow [WEB.md](WEB.md) from the existing residue. Emit a JS f64 reference first, then lower one numeric fork to WGSL. Test odd lane counts and bounds. Fuse `px=` into the texture only if the columns have no other reader. Present with `px>`, read back on demand and verify a frame against `shade.s`. Use exact bytes for the CPU path. Set explicit per-fixture tolerances for f32 and fall back when a precision-sensitive branch changes the result.
6. **Self-host in stages.** Start in parallel with a stable text dump of the typed residue, including effects and source positions. Write a small s program emitting LLVM IR for the parity loop. Compare that third executable with both existing binaries. Then move the reader, name resolution, partial evaluation and lowering into s one component at a time. Use the Rust compiler to build stage 1, stage 1 to build stage 2 and stage 2 to build stage 3. Compare normalized IR and observable behavior at stages 2 and 3. Track any Rust runtime dependencies separately from compiler independence.

For every new word, add an executable example and a failure case, update the command docs and specify which backends can execute it. Commit each working slice with its fixtures and push the branch. Keep a separate periodic Git bundle of all refs and check it with `git bundle verify`. Include uncommitted work in a checkpoint commit before making a bundle.
