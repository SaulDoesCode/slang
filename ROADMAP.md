# Slang compiler and self-hosting roadmap

## Next compiler session

1. **Compile group insertion and reuse.** [Composite lookup](BACKENDS.md#complete-partition-lookup) now compares signed weight pairs and ordered successor rows in the Slang ELF assembler. The 2,587-byte executable matched 184 queries across widths 1 through 256. Next generate the keys inside the classification pass and assign a new group only on a miss.
2. **Native control flow.** Nested calls with distinct literal bodies now retain their scripts during specialization. [ZIP and gzip round trips](tools/check_native_archives.py) passed strict native compilation. Next exercise multi-entry builders and runtime-sized archive loops. [File readers](DATA.md#reading-archives) support larger files with explicit byte budgets. A strict native program verified 20 MiB ZIP and gzip inputs.
3. [Call-site proofs](BEND.md#reusing-a-fact-at-a-call-site) now track signed offsets through copies of remainder inputs. The interpreter and standalone image agreed for all 20 argument counts in the example period. Reversed axes with a shifted guard also rejected a one-value coverage gap. Next track multiple expressions derived from the same remainder through a call.
4. [FlatsDB first matches](DATA.md#batched-first-matches) release excess trie capacity. Dense mixed XOR rotation at width 520 retained three sets within 2 MiB and fell from 365.7 to 48.8 microseconds in the local benchmark. Next measure repeated row decoding separately from trie traversal.
5. Native scan handlers can print a literal and return a computed status or the pre-scan cursor. Extended programs reject stale assemblers. Next distinguish malformed input from an out-of-range cursor using the source program’s own branches.
6. Profile failure-link construction on random patterns and long shared suffixes with [the pattern benchmark](tools/bench_flats_patterns.py). Track the route cache separately from link construction.

See [language and library plans](#slang-language-and-library-plans) and [creative exports and Studio](#creative-exports-and-online-studio) for work beyond this queue.

## Standalone bootstrap progress

The 1,919-byte [graph heads example](examples/standalone-heads.s) matched interpreted Slang and independent indexing across widths 1 through 256. Seed and staged builds were byte-identical. A separate native check wrote the last head 32,768 times and verified all untouched entries. Full partition classification still needs sibling chains and key comparisons.

The 1,939-byte [runtime-width graph](examples/standalone-width.s) matched interpreted Slang across widths 1 through 256. The seed and staged compilers emitted identical bytes. Both index bounds and the full 524,288-cell table were exercised.

The 2,035-byte graph example matched the interpreter on out-of-order and repeated reads and on width failures. Seed and staged images agreed across 33 generated cases. A full 524,288-cell graph supported reverse queries. The compiler still uses the specialized helper for complete weighted refinement.

The [successor example](examples/standalone-successors.s) compiles to a 1,676-byte freestanding ELF. It reads one row per state, using the first line to select a column in each row. Seed and staged builds matched. The checker compared all 256 widths with the original Slang graph reader and verified 32,768 successive rows. The nested fallback test consumes distinct edge lists for successive states. The [indexed update example](examples/standalone-columns.s) now occupies 1,669 bytes with the resumable reader.

Linux x86-64 standalone builds now skip the generated Rust `walk` executable. [Sparse planning](BACKENDS.md#native-sparse-planner), [unit](BACKENDS.md#native-unit-walk) and [weighted](BACKENDS.md#native-weighted-walk) layouts and [recursive refinement](BACKENDS.md#native-weighted-refinement) all run as freestanding helpers. The 1,324-byte refiner matched Slang across all 256 widths and on budget exhaustion. The staged compiler reduced the repeated trie from 993 rows to six and preserved all 993 when given an invalid partition. The Rust seed and hosted scanner and ELF assembler remain.


## Longer-term language goals

1. **Prove closed execution for nested scripts.** The [nested map](tools/llvm/lane-correlated.s) shares a caller guard across seven captures. The [standalone selector](examples/standalone-selector.s) shares one decision across two script calls per item. The [two-stage example](examples/standalone-decisions.s) now fuses independent successive choices into one loop. The [single-map example](examples/standalone-independent.s) preserves the source item for independent tests. [Divergent scripts](examples/standalone-divergent.s) now share a suffix across distinct nested selectors. Next handle three or more spellings per selector and share repeated inner calculations. Propagate sets of possible bodies, successor sequences, captures, shapes and effects through branches to a fixed point. Share equivalent continuations. Bound specialization by code size and report the unresolved site when a set remains open. Lower singleton choices to direct calls and finite alternatives to branches over compiled functions. Use prediction to order paths. A wrong prediction must still execute compiled code. Reject unbounded text in the standalone profile at build time. Test rare arms, recursion, aliasing, observable errors and mutations against the reference machine.
2. **Remove the host from that executable.** Today's [LLVM strict mode](BACKENDS.md) checks map coverage. The host still uses Rust. Extend the check through the full reachable call graph, startup and imports. The [standalone profile](BACKENDS.md#integer-list-pipelines) now streams exact integer and binary fractional maps, including multiple stages and predicted operators. It also compiles [checked numeric reductions](BACKENDS.md#numeric-list-reductions). Results now feed checked scalar arithmetic, signed comparisons and [nested script choices](BACKENDS.md#decisions-after-a-reduction). Comparisons retain two live reductions across branches. Checked binary fractions now support chained arithmetic, comparisons and shared printing. [Floating-point guards](examples/standalone-float-guard.s) also accept non-dyadic quotients. [Scalar binary64 chains](examples/standalone-real.s) round in order and print shortest decimals, infinities and NaNs. [Rounded maps](examples/standalone-ordered.s) now feed ordered sums and products. [Two live reductions](examples/standalone-balance.s) can feed arithmetic and conditional output. Next stream rounded lists and generalize register allocation beyond one pair. Inspect the link map, undefined symbols, disassembly and artifacts for any evaluator, source parsing, Rust support or linked language runtime. Keep the reference interpreter in the test harness. The ELF stage reads clock and process data through Linux syscalls. [Elapsed-time arithmetic](examples/standalone-elapsed.s) combines ordered live readings. Next support bounded reads and writes with explicit error results.
3. **Optimize one trace at a time.** Repeat the [unit remainder benchmark](tools/llvm/README.md#unit-remainder) on another CPU. Compare identical inputs with optimized Rust on the same CPU, flags and target features. Save raw and optimized LLVM IR, assembly, code size, allocations, branch misses where available, cold time and repeated warm distributions. Check results before timing. Manually remove redundant bounds checks, dispatch, copies and retain/release pairs only when range, alias and last-use proofs permit. Turn each winning rewrite into a Slang lowering rule with a regression fixture. Report losses too.
4. **Bootstrap from Slang source.** The Slang ELF stage selects signed comparison jumps, compact immediates and fused multiply-add addressing. It emits binary64 division and shared decimal printing. It derives range sum formulas from checked operations in Slang. [Slang proofs](core/src/bend/proof.s) now check lane arithmetic, reductions and scaled decimal precision against integer reference tests. The standalone bootstrap needs two compiled stages. Slang infers input bounds and chooses binary grids. The seed now splits the ELF assembler into smaller functions. Next batch proof requests and move the remaining expression traversal into Slang. Keep a peak memory baseline for each bootstrap stage. Extend the [existing Slang LLVM stages](tools/llvm/README.md) through scanning, block formation, name resolution, typing, partial evaluation, ownership and native emission. Compare stage outputs against Rust fixtures. Use the seed compiler to build stage one, stage one to rebuild itself and stage two to reproduce stage three. Compare normalized binaries and run the corpus. Track remaining external assembler, linker, LLVM and library dependencies separately. Finish with Slang object emission and linking and a clean rebuild from the seed binary and Slang sources alone.
5. **Persistent names and database queries.** Compile storage codecs and conditional library calls using finite prediction. See [data words](DATA.md) for the current implementation.

## Priorities carried forward

Use the [Rust memory benchmark](tools/llvm/bench_memory.py) when seed resource limits block a native bootstrap milestone.

1. Copy only changed paths for splits and pooled edits. Measure touched pages and preserve unaffected borrowers. Keep the three-block inline edit as a baseline.
2. Infer line lengths across library calls in strict mode. Start with `examples/word-cubes.s`, then specialize scalar words from [the creative modules](CREATIVE.md). Unresolved standalone execution must still fail. For LLVM rewrites, evaluate [Alive2](https://users.cs.utah.edu/~regehr/alive2-pldi21.pdf) as optional development-time bounded translation validation. Retain differential runs for loops outside its bounds. Keep it out of bootstrap dependencies.
3. Compare exact wide integer cubes against byte-wise expansion on real data. Include masked and reversed views, encoding overhead, lookup latency and peak memory before assigning a durable descriptor.

## Creative exports and online Studio

- **Export a finished track.** Feed the same rendered sample blocks to WAV, MP3 and Ogg Vorbis writers. Let a program select sample rate, channel layout and encoder quality, flush the last partial block and save a playable file directly. Check duration, channel order and clipping with independent decoders. Keep encoding off the playback thread.
- **Bring the online Studio up to date.** Generate completion, word help and runnable examples from the same library inventory as [the standard library](core/std/all.s). Start with two end-to-end projects. Render, audition and download a track. Assemble an illustrated EPUB, inspect its ZIP entries and download the book or a gzip-compressed tarball of its sources. Show which operations require native capabilities before running a project.
- **Extend GPU support.** Expose adapter capabilities and optional extensions to Slang. Start with storage buffers, workgroup atomics and reductions. Let the same program select a supported kernel or a CPU implementation. Show the selected path in Studio and use the workloads below to measure it.

## GPU acceleration and creative work

[Current WGSL support](WGSL.md) exports selected compute and fragment operations. The new [game, music, color and media words](CREATIVE.md) provide CPU references. The following work is planned. Record which operations ran on each backend and diagnose the first unsupported operation with source location and operand shape.

1. **Share numeric buffers.** Define element type, dimensions, stride, channel order, color space, ownership and lifetime once. Use bounded views for picture tiles, vertices, collision pairs and interleaved audio. Add file sinks for complete rows and audio blocks so output size no longer requires a full hex string in memory. Keep the current in-memory encoders as byte references.
2. **Compile the first end-to-end picture.** Lower Beacon's signed distance, edge coverage and linear color mix through typed IR. Compare scalar, CPU vector, WGSL compute and fragment paths. Check orientation, half-pixel coordinates and the sRGB transfer exactly once. Test odd dimensions and edges of partial workgroups. Require exact integer masks and at most one display byte of error per channel for floating-point conversion. Report the worst pixel. Time the whole operation including first upload and final readback.
3. **Schedule reuse.** Keep textures resident across edits, update dirty rectangles, reuse pipeline objects and fuse pointwise stages where no other reader requires the intermediate. Compare tiled and fused versions against separate dispatches. [Anderson et al.](https://doi.org/10.1145/3485486) motivate separating the calculation from its GPU schedule. Choose a schedule from measurements at several image sizes. Cache it by adapter, driver, shader version and shape. Recheck after device loss.
4. **Batch game work.** Start with particle visibility and instance compaction. Use workgroup scans, scan block totals, then scatter in stable order. Compare against the CPU with empty, dense and irregular masks. [Single-pass prefix scan](https://research.nvidia.com/index.php/publication/2016-03_single-pass-parallel-prefix-scan-decoupled-look-back) is a later experiment for backends with suitable forward progress. Keep authoritative fixed-step simulation and replay independent of GPU availability.
5. **Protect the audio deadline.** Schedule events by absolute sample frame, retain oscillator and filter state across blocks, and test gate changes at block boundaries. Compare oversampling with [BLAMP corrections](https://www.dafx.de/paper-archive/2016/dafxpapers/18-DAFx-16_paper_33-PN.pdf) at triangle corners. Measure alias energy and CPU time. Try GPU batching for offline convolution, spectrograms and long voice banks. Keep allocation, compilation and waits for GPU completion outside the device callback. Track underruns and worst block time.
6. **Verify desktop use.** Run the same project on Windows 10 with the i5-6600 and GTX 1070 Ti as a target configuration. Capture actual adapter, backend, memory, startup, median and p99 frame times at 720p and 1080p. Compare CPU and GPU on the same input including transfer cost. Offer explicit selection and report failures without silently switching strict builds. Hardware results remain open.

## Desktop and editor quality

Treat the single HTML build as a portable preview. Track native desktop acceptance separately from [Gloam's launcher plan](GLOAM.md#windows-desktop-plan). A packaged web view can test installation and input. The native milestone requires a window, relative mouse capture, audio device, GPU presentation, project files and durable saves accessible through Slang interfaces.

- Open an existing project offline from a path containing spaces and non-ASCII text. Show missing assets, unsupported words and shader errors beside the source. Preserve the last successful render and unsaved edits across a failed rebuild.
- Preview a sprite and audition a note from the same project. Let users inspect units, channel order, waveform, selected adapter, buffering and actual output path. Keep undo and redo across a playtest. Confirm output replacement deliberately.
- On a clean installation test first launch, lost focus, mouse release, audio device changes, GPU loss, a crash during save, reopen and export. Require the [shared editor and gameplay save contract](GLOAM.md#planned-interaction-inventory-and-native-saves). A browser-only pass cannot establish these results.

## FlatsDB storage and media experiments

[Staging](DATA.md#durable-staging-in-slang) and [search](DATA.md#multi-pattern-search) provide real workloads for compiler optimization. Track [scan and snapshot costs](FLATS-LANES.md) separately.

1. **Grow direct writes.** Update pooled values by allocating new immutable ranges and adjusting physical reference counts in the same commit. Replace the full rebuild for splits and root growth with path copying. Preserve the existing three-block cost when a resized inline record fits. Check stale writers, interruption before publication, consistency of either generation and the number of pages touched.
2. **Bound search cost.** Benchmark unique data, repeated keys, overlapping slices and edited frames. Record cold and warm lookup time, bytes scanned, peak RAM and net file bytes including descriptors. The CLI now samples XOR-normalized windows for growing streams. Compare the [benchmark](tools/bench_flats_search.py) with a generation-aware index that avoids rechecking the whole prefix. Key cached candidates by immutable source identity, generation, transform, width and alignment. Verify every candidate against the requested bytes. Keep misses bounded and store literals when further search costs more than the expected saving.
3. **Reuse reclaimed data safely.** Keep a byte-budgeted cache of retired ranges while readers and rollback generations still pin their sources. A hit may become a new durable borrow only after checking identity and bytes and recording a live reference before publication. Copy cache-only bytes into the arena first. Eviction must never invalidate a committed record. Test page reuse, cache loss, power interruption and removal of the original key. Track how many extra bytes pinning retains.
4. **Compare cube interpretations.** Current `cubebytes` computes x³ independently for each unsigned byte, writing each result in three little-endian bytes. Use [cubewords and cubeint](DATA.md#exact-word-cubes) to compare 16-, 24- and 32-bit samples with whole records up to 64 bytes. Benchmark unaligned slices, mask and reversal after expansion. Decide which widths justify durable descriptors. Keep these experiments separate from RGB24 color packing. Measure actual reuse after accounting for index size and compute time.
5. **Prototype image and video repetition keys.** Split lossless frames into tiles with explicit pixel format, channel order, dimensions and stride. Compare RGB24, independent channel planes and frame differences. Use content fingerprints as candidate keys with exact byte verification. Store identical tiles once and let keyframes and later frames borrow immutable ranges directly. Bound seek work with periodic keyframes and avoid long chains. Test static scenes, scrolling, noise and cuts against raw and compressed baselines. Require byte-identical decoded frames, bounded random access and a net storage win.
6. **Integrate indexes and native execution.** Commit gematria updates alongside the data map and reclaim their pages under the same rules. Move hot search and decoding loops toward strict Slang compilation. Use `examples/word-cubes.s` as a regression target for inferring line length through library calls. Strict native compilation currently rejects its variable-length line operations. Compare optimized IR, memory traffic and replay results with Rust on the same fixtures before promoting a transformation.

## Keeping the targets aligned

Use [the odd-number sum](examples/standalone-sum.s) as a shared program for the interpreter, Studio, the site, native Rust, LLVM and standalone ELF. Keep the [local baseline](tools/check_release.py) independent of paid CI. Use focused checks for the change at hand. Batch full regression runs every two development rounds. When `core/std` changes, include `node studio/web/build.mjs` with the locked Studio dependencies in that batch. The library tests check the Rust registry, generated modules and browser bundles. Add boundary cases to the shared corpus so worlds and the browser see the same changes. Keep testing Gloam and Echo Court as consumers of the language.

## Procedural 3D assets in Slang

Build this as a reusable language library. Gloam and the editor should load the same assets a standalone Slang program can generate.

1. **Mesh data and construction.** Define indexed triangles, positions, normals, UV coordinates, vertex colors and material ranges as numeric buffers. Build a plane, box, cylinder and swept profile from parameters using `std/vec3.s`. Validate bounds, winding, finite coordinates and degenerate faces. Support merging, transforms and normal generation.
2. **UV tools.** Start with per-corner UVs and seam splitting. Add planar, box and cylindrical projections, tile scale, rotation, offsets and atlas padding. Use a numbered checkerboard to test orientation, mirroring, texture density and seams.
3. **Procedural textures.** Generate seeded noise, brick, wood and stone from Slang functions of coordinates and parameters. Produce color, roughness, normal and height maps. Compare CPU output with WGSL samples, keeping linear data separate from display color.
4. **Preview, reuse and export.** Upload immutable mesh and texture buffers once, instance them in WebGPU, and expose editable parameters and seeds in the 3D editor. Start with an arched doorway that can be resized without stretching its stone texture. Test persistence, collision geometry, glTF export and deterministic rebuilding before adding more primitives.

## Creative backlog

Resume [Gloam's separate queue](GLOAM.md#next-builds) when returning to the game. Echo Court remains the small cross-backend reference. Studio shader hot replacement and physical frame-time measurements follow the same correctness and measurement rules.

Echo Court now combines the [Slang pixel shader](WGSL.md#pixel-shaders) with instanced sprites and collision particles. The [HTTP scoreboard](HTTP.md#shared-state-and-live-scores) demonstrates live state updates. Revisit independently paced multiplayer once the local game can sustain its frame budget.

## Earlier milestones and remaining checks

1. **Measure changing choices inside a running program.** The [changing-selector benchmark](ECHO.md#changing-script-choices) now complements the [fixed-arm benchmark](tools/parity/choices.py). Repeat on a second CPU and isolate warm execution. Feed the same recorded sequence to s and hand-written Rust, switching once per map. Use that trace as the first input format for replay.
2. **Build a headless game in s.** [Echo Court](ECHO.md) now checks 600 ticks across four runtimes. Scheduled replays cover 30, 60 and 144 Hz including delayed frames. It supplies a real workload for control words, nested scripts, named state and list reuse.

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

Audio, graphics and peer work can proceed independently once the event and snapshot formats settle.

## Language features that earn their place

| Need | First implementation | Constraint |
| --- | --- | --- |
| Understand an unfamiliar line | A check-only command and editor view showing consumed values, results, effects and source locations through nested expansion | Describe whole-line and suffix consumption separately. Show uncertainty when an overload or dynamic script prevents a proof. |
| Organize a growing project | Explicit exports, a local module graph and reproducible dependency resolution | Test name generations, cycles, moves and incremental rebuilds. Preserve existing single-file programs. |
| Express decisions and state | Use [protected control and explicit accessors](CONTROL.md) for collision cases and validated settings. Prototype record-like access through libraries first. | Select one arm, preserve unrelated line values as specified and keep raw name access direct. Never fold away an observable setter effect. |
| Inspect alternate behavior | Use [mixtures](MIXTURE.md) to compare two collision responses or waveforms from the same input snapshot. Show the selected result and discrepancy in Studio. | A reading cannot mutate the source state. Keep external effects outside speculative evaluation. Preserve distinct bodies even if their current answers agree. |
| Process continuous data | Prototype block operations on existing lists, then compare packed sample, byte and pixel storage | Specify bounds, conversions, lifetimes and alias behavior before exposing views. Keep a reference implementation in s for each optimized operation. |

Prefer library definitions while semantics are changing. Reserve a new word only when a fixture demonstrates a missing guarantee or an operation that cannot be expressed efficiently with current words.

## Slang language and library plans

Design each feature around a short, right-aligned Slang program. Keep the words and their effects understandable without Rust conventions. Share the Slang implementation across targets and specialize only the operations that benefit from native support.

### Make source easier to read

1. **Private scopes.** Add a private mode for a module or nested scope with explicit exports. Give helpers ordinary local names without leading underscores. Resolve local words and scoped imports unambiguously so routine calls need fewer `\` prefixes. Preserve explicit raw access for code that needs it.
2. **Exceptions and cleanup.** Define how a scope catches, propagates or rethrows an exception, which line values survive and how resources are released on every exit. Show the failing word and its caller in diagnostics.
3. **Revise real code.** Start with [EPUB](core/std/epub.s) and [ZIP](core/std/zip.s). Compare before and after side by side. Make the public operation easy to find, group helpers by purpose and label binary fields where their meaning is obscure. Keep useful literal tables intact. Check identical output on the same inputs before applying the style elsewhere.

### Values, iteration and parallel work

- **Unsigned words.** Provide `u8`, `u16`, `u32`, `u64` and `u128` with method words for checked conversions, overflow handling, shifts, rotations, bit counts and byte order. Use archive fields to exercise the narrow widths.
- **Ranges and small vectors.** Define inclusive and exclusive endpoints, descending steps, empty ranges and overflow at the last element. Iterate without building a list. Let the compiler infer inline storage for short Slang lists and spill to a larger buffer on growth while preserving indexing and mutation semantics.
- **Shared state.** Add atomic load, store, exchange, compare-and-exchange and update words with defined ordering. Infer mutex protection from shared mutations as part of compiler analysis, following the precedent of `fold`. Check access through aliases, diagnose ambiguous protection and conflicting lock orders, and release locks on exceptions. Show inferred lock boundaries in the source inspector.
- **Parallel iteration.** Add channels with bounded buffering, close and cancellation. Split ranges and lists across workers with work stealing. Preserve input order for collected results, define reduction order and use a sequential path for small jobs.

### Numeric work

- **SIMD dot product.** Specify accumulator width, rounding and tail handling. Compare scalar and vector paths on short, unaligned and long inputs, including audio mixing and similarity search.
- **Faster math.** Track recent papers and publicly released model-generated algorithms with sources and reproducible inputs. Compare speed, worst-case error, exceptional values and code size against a high-precision reference. Keep approximations opt-in when they change results.

### Tools, systems and the web

- **Text and files.** Add reusable regex patterns with captures, search, replacement and splitting. Support CLI color with plain output for redirected streams and a user override. [Paths and recursive search](DATA.md#paths-and-recursive-search) now cover lexical operations and sorted glob walks that skip symlinks. [Archive readers](DATA.md#reading-archives) handle DEFLATE, gzip, ZIP, tar and tar.gz. Run `tools/check_readers.py` for independent fixtures and failure cases.
- **Asynchronous I/O.** Use Linux `io_uring` for batched file and socket operations. Track buffer lifetimes through completion and cancellation and retain a portable path on other systems.
- **Foreign calls.** Support C and Rust FFI through a documented C ABI, including Rust exports with that ABI. Define layouts, ownership, callbacks and error handling. Keep foreign dependencies optional for freestanding programs.
- **Web cache.** Use a byte-budgeted LRU with exact keys, expiration and separate probationary and protected entries. Promote on reuse so a one-time scan cannot evict the hot set. Measure hit rate and memory under alternating and bursty loads without Bloom filters.
- **Post-quantum web connections.** Once DNS resolution, TLS, HTTPS and secure WebSockets are mature, integrate hybrid post-quantum key establishment through a vetted TLS provider. Cover HTTPS, WSS and encrypted DNS transports. Keep hostname verification and resolver policy explicit, expose the negotiated mode and test interoperability with mixed-capability peers.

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

Ship a CPU preview after reproducible build, diagnostics and semantic checks. Promote creative tools only for tested devices and export paths. For each change, retain a runnable example, a failure case and a [backend report](BACKENDS.md) where applicable. Record performance claims with their workload and limitations alongside the relevant benchmark.
