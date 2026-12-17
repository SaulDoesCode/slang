# Slang compiler and self-hosting roadmap

## Next project work

1. **Prove closed execution for nested scripts.** The [nested map](tools/llvm/lane-correlated.s) shares a caller guard across seven captures. Next cover selectors that change inside a loop across multiple call sites. Propagate sets of possible bodies, successor sequences, captures, shapes and effects through branches to a fixed point. Share equivalent continuations. Bound specialization by code size and report the unresolved site when a set remains open. Lower singleton choices to direct calls and finite alternatives to branches over compiled functions. Use prediction to order paths. A wrong prediction must still execute compiled code. Reject unbounded text in the standalone profile at build time. Test rare arms, recursion, aliasing, observable errors and mutations against the reference machine.
2. **Remove the host from that executable.** Today's [LLVM strict mode](BACKENDS.md) checks map coverage. The host still uses Rust. Extend the check through the full reachable call graph, startup and imports. The [standalone profile](BACKENDS.md#integer-list-pipelines) now streams exact integer maps, including multiple stages and predicted operators. It also compiles [checked numeric reductions](BACKENDS.md#numeric-list-reductions). Results now feed checked scalar arithmetic. Next carry them into comparisons and branches, then support floating-point lanes with an explicit precision and output contract. Inspect the link map, undefined symbols, disassembly and artifacts for any evaluator, source parsing, Rust support or linked language runtime. Keep the reference interpreter in the test harness. Require direct OS interfaces for any later standalone I/O.
3. **Optimize one trace at a time.** Repeat the [unit remainder benchmark](tools/llvm/README.md#unit-remainder) on another CPU. Compare identical inputs with optimized Rust on the same CPU, flags and target features. Save raw and optimized LLVM IR, assembly, code size, allocations, branch misses where available, cold time and repeated warm distributions. Check results before timing. Manually remove redundant bounds checks, dispatch, copies and retain/release pairs only when range, alias and last-use proofs permit. Turn each winning rewrite into a Slang lowering rule with a regression fixture. Report losses too.
4. **Bootstrap from Slang source.** Extend the [existing Slang LLVM stages](tools/llvm/README.md) through scanning, block formation, name resolution, typing, partial evaluation, ownership and native emission. Compare stage outputs against Rust fixtures. Use the seed compiler to build stage one, stage one to rebuild itself and stage two to reproduce stage three. Compare normalized binaries and run the corpus. Track remaining external assembler, linker, LLVM and library dependencies separately. Finish with Slang object emission and linking and a clean rebuild from the seed binary and Slang sources alone.
5. **Restore persistent names and database queries.** The [query profile](DATA.md#query-programs) restores slots, basic stack operations and result rows over snapshots. Next compare permissions and limits. Use the [recovered engine](RECOVERY.md#december-17-archive-audit) as an independent oracle for bindings, rollback, reopen and ordered reads. Port the semantics into Slang and preserve strict compilation for known query programs.

## Keeping the targets aligned

Use [the odd-number sum](examples/standalone-sum.s) as a shared program for the interpreter, Studio, the site, native Rust, LLVM and standalone ELF. Keep the [local baseline](tools/check_release.py) independent of paid CI. Run `node studio/web/build.mjs` with the locked Studio dependencies after changing `core/std`. The library tests check the Rust registry, generated modules and browser bundles. Add boundary cases to the shared corpus so worlds and the browser see the same changes. Keep testing Gloam and Echo Court as consumers of the language.

## Creative backlog

Resume [Gloam's separate queue](GLOAM.md#next-builds) when returning to the game. Echo Court remains the small cross-backend reference. Studio shader hot replacement and physical frame-time measurements follow the same correctness and measurement rules.

Echo Court now combines the [Slang pixel shader](WGSL.md#pixel-shaders) with instanced sprites and collision particles. The [HTTP scoreboard](HTTP.md#shared-state-and-live-scores) demonstrates live state updates. Revisit independently paced multiplayer once the local game can sustain its frame budget.

## Earlier milestones and remaining checks

1. **Measure changing choices inside a running program.** The [changing-selector benchmark](ECHO.md#changing-script-choices) now complements the [fixed-arm benchmark](tools/parity/choices.py). Repeat on a second CPU and isolate warm execution. Feed the same recorded sequence to s and hand-written Rust, switching once per map. Use that trace as the first input format for replay.
2. **Build a headless game in s.** [Echo Court](ECHO.md) now checks 600 ticks across four runtimes. Scheduled replays cover 30, 60 and 144 Hz including delayed frames. It supplies a real workload for control words, nested scripts, named state and list reuse.
3. **Save, interrupt and resume.** Versioned [snapshots](DATA.md) now resume in a fresh process at tick 300. A blocked write preserves the previous slot. Add process termination tests at the write, sync and rename boundaries. Repeat recovery with a two-player checkpoint.

Alongside the first change, rehearse restoring a full Git bundle and separate project assets into an empty directory. Record the source revision, required toolchain and checksums. Verify a build and replay there. Keep a second copy independent of GitHub. A recovery drill should have its own result even when hardware or hosted CI is unavailable.

## One playable project, successive capabilities

**Echo Court** runs [in the browser](ECHO.md#play-offline) and headlessly. A native WAV writer and [Slang voices](examples/voice.s) cover offline sound. The [ripple shader](WGSL.md) checks every GPU alpha against the CPU version. [Loopback replay](ECHO.md#two-players-and-loopback-replay) now checks loss, reordering and reconnects across two backends. [Persistent Slang peers](ECHO.md#persistent-slang-peers) now exchange one input per tick. [Framed TCP](DATA.md#framed-tcp) bounds reads and connection waits. The changing field now runs without per-frame readback. Measure it on physical hardware and track end-to-end input delay. A rebound selects a tone, sends a ripple across the floor and changes the score. A second paddle can replay a recorded opponent or follow a local peer. Every stage leaves a runnable example. Start with the [existing live input](examples/live.s), [pixel lanes](examples/shade.s), [triangle](examples/triangle.s) and [save example](examples/save.s).

| Order | Feature and optimization | Evidence to keep |
| --- | --- | --- |
| 1. Simulation | Fixed 60 Hz ticks, integer positions, timestamped controls, collision and ordered events. Keep the simulation independent of presentation. | Replay 600 ticks with a fixed seed. Compare state and event order at every tick across the machine, compiled Rust and strict native. Include a missed frame and simultaneous contacts. |
| 2. Persistence | Store tick, input cursor, random state, score, positions, velocities and pending events atomically. Define which state is derived. | Resume at tick 300. Compare the rest of the run with uninterrupted play. Inject failed writes and stale saves. Preserve the last complete slot and test a schema migration. |
| 3. Audio | Turn collision events into sample offsets. Add offline PCM/WAV output, oscillators, envelopes, mixing and filtering before device playback. Reuse buffers and retain phase across blocks. | At 48 kHz, each tick spans 800 samples. Compare the same event sequence in 64-, 127- and 512-sample blocks. Check clipping, silence and tails. Record device underruns separately. |
| 4. Graphics | Render the ripple with CPU lanes. Fuse coordinate generation and color writes where ownership permits. Port one pure numeric kernel to WGSL using the [WebGPU design](WEB.md). | Compare selected frames at odd and even resolutions. Keep an exact CPU path. Track transfer bytes, compilation and frame times. Test device loss and differences near f32 branch boundaries. |
| 5. Two peers | Exchange a versioned snapshot over framed TCP, then tick-numbered input over UDP. Bound queued input and define late, duplicate and missing packet handling. | Two loopback peers converge after a recorded loss and reorder sequence. Test partial frames and reconnect. Replay the received inputs offline to reproduce a divergence. |
| 6. Studio | Show the same project as [world text and spatial elements](WORLDS.md). Inspect a lane, a decision and the event that produced a frame. Reload edits at tick boundaries. | Edit a script, undo it, save, reopen and export. The exported project reproduces the replay outside the checkout. Failed edits preserve the last running version. |

Audio, graphics and peer work can proceed independently once the event and snapshot formats settle. Check the recovered FLATSDB2 engine against disposable fixtures. Add range scans, indexes or a journal only after measuring save sizes, update frequency and reopen latency. Require original files and expected reads before claiming compatibility.

## Language features that earn their place

| Need | First implementation | Constraint |
| --- | --- | --- |
| Understand an unfamiliar line | A check-only command and editor view showing consumed values, results, effects and source locations through nested expansion | Describe whole-line and suffix consumption separately. Show uncertainty when an overload or dynamic script prevents a proof. |
| Organize a growing project | Explicit exports, a local module graph and reproducible dependency resolution | Test name generations, cycles, moves and incremental rebuilds. Preserve existing single-file programs. |
| Express decisions and state | Use [protected control and explicit accessors](CONTROL.md) for collision cases and validated settings. Prototype record-like access through libraries first. | Select one arm, preserve unrelated line values as specified and keep raw name access direct. Never fold away an observable setter effect. |
| Inspect alternate behavior | Use [mixtures](MIXTURE.md) to compare two collision responses or waveforms from the same input snapshot. Show the selected result and discrepancy in Studio. | A reading cannot mutate the source state. Keep external effects outside speculative evaluation. Preserve distinct bodies even if their current answers agree. |
| Process continuous data | Prototype block operations on existing lists, then compare packed sample, byte and pixel storage | Specify bounds, conversions, lifetimes and alias behavior before exposing views. Keep a reference implementation in s for each optimized operation. |

Prefer library definitions while semantics are changing. Reserve a new word only when a fixture demonstrates a missing guarantee or an operation that cannot be expressed efficiently with current words.

## Optimization decisions

**First experiment.** Use lengths 0, 1, 7, 8, 31, 64, 1,024 and 4,096. Exercise one fixed arm, alternating arms, equal coverage, a 95% hot arm and bursts with a changing favorite. Rotate which arm is hot. Use equal-cost arithmetic first, then the game trace. Record the seed, selected arm counts, compiler revision, CPU and backend reports. Verify the sequence actually reaches the measured map and compare complete outputs before timing.

Measure cold builds and warm execution separately. Interleave runs, report median and p95, and retain optimized IR, disassembly, kernel text, full executable size, allocations and copies. Compare direct Rust, shared parameters, separate loops and the generic map on identical data. Treat unavailable strategies as exclusions. Keep the [current budget](tools/llvm/README.md#multiple-fixed-choices) until repeatable results on a second CPU justify changing it.

| Finding | Candidate change | Reject the change if |
| --- | --- | --- |
| Stable nested scripts still parse or dispatch per element | Fold known bodies, specialize finite sequences at the call site and reuse the chosen body for a block. Explore bounded runtime caching for unknown text only if traces justify it. | Rebinding, changed captures or overloads reuse stale code, a skipped error fires, or cache growth is unbounded. |
| Repeated maps allocate or copy | Use last-use analysis, copy-on-write and reusable scratch buffers. Fuse adjacent pure passes. | A live alias changes, a reference outlives its owner or error and effect order changes. |
| Small maps lose time to scheduling | Measure scalar, SIMD and worker crossover points by workload. Reuse workers for large independent blocks. | Uneven tails, cancellation or joins become nondeterministic, or short audio blocks miss deadlines. |
| One arm dominates and full duplication is expensive | Compare a guarded fast path plus a shared fallback with the existing all-or-nothing plan. Keep profiles optional and versioned. | A stale profile changes results, fallback violates a strict build, or cold-arm latency and binary growth outweigh the measured benefit. |

## Self-hosting and release order

Start a parallel compiler track with a versioned, inspectable typed IR including source spans, effects, ownership and specialization reasons. Use it for Studio diagnostics and cross-stage comparisons. Extend the existing s [scanner](core/src/bend/scan.s), [block traversal](core/src/bend/blocks.s), [lowering](core/src/bend/lower.s) and [LLVM writer](core/src/bend/llvm.s). Move parsing, resolution, typing and partial evaluation one stage at a time. Keep Rust as the bootstrap and independent reference until successive self-built compilers agree on normalized IR, rejected programs and application behavior. Track runtime and linker dependencies separately.

Ship a CPU preview after reproducible build, restore, diagnostics and semantic checks. Promote durable applications after save and peer recovery pass. Promote creative tools only for tested devices and export paths. For each change, retain a runnable example, a failure case and a [backend report](BACKENDS.md) where applicable. Record performance claims with their workload and limitations in [Recovery](RECOVERY.md).
