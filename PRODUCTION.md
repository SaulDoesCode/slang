# Shipping s³

**Proposed first release audience** — people building local tools, simulations and small games from trusted s projects on Linux x86-64. Start with the command line, interpreter and Rust output. Keep LLVM, Studio, browser output, persistent saves and external Bend independently labeled until each passes its own checks. Publishing a language version should never imply every backend implements every word.

The current 0.3 workspace has a working machine, compiler and Studio. [Recovery notes](RECOVERY.md) record what was reconstructed and measured. This document proposes release criteria. Passing the local checks below covers only part of them.

See the [feature and optimization roadmap](ROADMAP.md) for implementation order and the proposed game that exercises these release gates.

## First three changes after numeric interpolation

1. **Backend selection is now observable.** [Backend reports and strict builds](BACKENDS.md) expose emitted map positions, kernel counts, fusion counts, dependencies and reasons for fallback. [CLI tests](cli/tests/report.rs) cover successful compilation, mixed output, embedded execution, strict rejection and automatic rebuilds. The [data](tools/check_data.py) and [LLVM](tools/llvm/integration.py) checks now assert backend decisions directly.
2. **Run checks locally.** Hosted CI is paused to avoid runner charges. The [archived workflow](.github/paused/release.yml) lives outside the Actions workflow directory. Keep it there until hosted runs are explicitly wanted again. Moving it back would reenable automatic push and pull request jobs. The CPU and browser checks below run locally.
3. **Reproduce compiler mistakes.** [Seeded comparisons](tools/differential.py) run bounded programs through the machine, page runtime under Node, compiled Rust with folding disabled, strict native and strict linked LLVM. The generator combines nested interpolation, repeated selectors, reads of the original list after a map, empty lists, proxy calls, protected decisions and selected or skipped parse errors.

The first item makes a passing comparison meaningful. A compiler that silently routes both sides through the machine can agree with itself. The second prevents regressions from accumulating. The third increases coverage without depending on hand-written examples alone.

## Run the baseline

From a clean checkout, use Cargo and rustc, Python 3, Node, a POSIX shell and a linker. For linked LLVM use clang with opaque pointer support or the [llvmlite path](tools/llvm/README.md). Loopback networking is required. Use a disposable working directory for test programs and run trusted fixtures only.

```sh
python3 tools/check_release.py
```

For local browser coverage after the release build, install the locked web dependencies and use a Python environment with Playwright and Chromium installed.

```sh
npm ci --prefix studio/web
node studio/web/court/build.mjs
python3 studio/web/test/page.py
python3 studio/web/test/compile.py
python3 studio/web/test/court.py
python3 studio/web/test/gpu.py
```

Pass `--reference /absolute/path/to/previous/s3` to compare nine established LLVM modules with a prior compiler that supports the LLVM command. [The runner](tools/check_release.py) builds the locked workspace before testing, runs Cargo tests serially, checks the JS corpus, beads, walks, mixture and Studio math, then runs the data, triangle, differential and linked LLVM comparisons. It stops on a failing command. Missing external Bend is reported separately. Performance benchmarks, browser interactions, device playback, physical GPUs and power-loss tests remain outside this baseline.

For each release candidate retain the source commit, lockfile hash, tool versions, OS, CPU features, test counts, exclusions, performance samples and artifact hashes. Use a clean build directory to catch hidden generated inputs. Test an unpacked artifact from outside the checkout with only its documented dependencies.

## Replay a generated program

After a release build, run these commands from the repository root.

```sh
python3 tools/differential.py --replay 73
python3 tools/differential.py --seed 0 --seed 42
python3 tools/differential.py --multiway 88
```

Replay prints the source and runs all seven inputs for that seed. The default suite includes seeds 73, 1949 and 65537, the multiway cases below and saved regressions. Each of the original programs prints its results, the original list and the observable flag. The runner compares ordered stdout, exit status and complete stderr including source locations when supplied. The current nested parse error supplies text only. Agreement cannot rule out a mistake shared by all implementations.

Multiway replay prints a generated script and exercises every arm, a fallthrough, an empty list and a singleton. Seed 75 shares a loop across six alternatives. Seed 88 emits eight small kernels. Seed 83 keeps one generic map and verifies strict LLVM rejection. The suite checks native and LLVM reports and independently computes the ordered arithmetic and original list using Python integers. Results stay in the exact integer range of an s number. Multiway failures use the directory name `multiway-<seed>`.

On an execution disagreement, look under `target/differential/<seed>/`. The runner keeps the original program, removes independent blocks and tries smaller list lengths while checking the first differing row and exit statuses. Both `original/` and `reduced/` contain `case.s` and `case.json` with arguments, backend and observations. Build failures and timeouts stop the check without reduction. Retain those cases locally when investigating a failure.

Use `python3 tools/differential.py --fixture target/differential/73/reduced` to rerun a trusted saved pair after a fix. Review the recorded machine result against the language semantics before copying the pair into `tools/regressions/<name>/` for permanent coverage. The saved source stays reproducible if the generator changes.

**Next compiler experiment** — isolate warm execution and repeat the [selector traces](ECHO.md#changing-script-choices) on a second CPU before tuning the [expansion budget](tools/llvm/README.md#multiple-fixed-choices). Include native host size separately from LLVM kernel size.

## Release sequence and acceptance criteria

| Milestone | Work that belongs together | Evidence required before promotion |
| --- | --- | --- |
| A. Repeatable developer build | Execution reports, automated baseline, differential tests and recovery drill | A second machine builds a pinned revision, catches an intentional regression and restores the last working revision from backup |
| B. Supported CLI preview | Language contract, diagnostics, runtime limits, packaging and upgrade path | Every advertised command passes on each listed target. A user can install, run, build, diagnose failure and roll back from the published instructions |
| C. Durable local applications | Data model, storage, sockets and deterministic simulation | A saved scene survives interrupted writes and resumes with matching state. Loopback peers exchange typed messages with explicit failure behavior |
| D. Creative tools preview | Studio, real-time audio, GPU execution and project export | The same playable scene works with CPU rendering and offline sound, then passes device-specific comparisons on declared hardware |
| E. Stable language release | Compatibility policy, migration tests, maintenance and release ownership | Run two consecutive release candidates through install, upgrade, restore and regression checks. Resolve every known wrong-code or data-loss issue affecting supported features before tagging |
| Parallel research | Self-hosting and hardware-specific optimizations | Promote each replacement stage independently after differential and bootstrap checks. Keep a working bootstrap compiler available |

Each milestone can ship as a preview. Promote the CPU language independently if creative tools need longer. Keep experimental capabilities opt-in and document which combinations were actually tested.

## What each subsystem needs

### Language, tooling and runtime

- Turn [the language and world description](SPEC.md) into a versioned contract backed by executable examples. Specify right-aligned consumption, names and generations, nested script parsing, empty values, errors, effect order, lane joins, mixture words and numeric spelling. Distinguish language rules from compiler limits such as prediction budgets. Record one success and one failure case per public word, including backend coverage.
- Give errors file, line, column, source excerpt, nested expansion chain and stable diagnostic codes. Provide a check-only command, reproducible project layout, offline standard library and dependency lock. Test project moves, paths with spaces, Unicode, imports, cycles, stale caches and edits to embedded files. Add editor diagnostics before promising a full language server.
- Define cancellation and resource behavior for recursion, runaway expansion, oversized lists, workers and I/O. Exercise empty, singleton, uneven and large forks, shared inputs, aliasing, repeated maps, early errors and cancellation. Check worker shutdown, open handles, memory growth and reference lifetimes across long runs. Keep deterministic correctness assertions separate from scheduler latency.
- Document which programs can read files, run subprocesses or open sockets. Treat local code as trusted until a separately tested isolation boundary exists. Define explicit project permissions and a restricted execution profile before offering untrusted project hosting.

### Compiler quality and Rust parity

Use [the parity suite](tools/parity/compare.py) with identical inputs, flags, CPU features, allocator assumptions and worker counts. Check outputs first. Capture optimized IR and disassembly, generated bytes, compile time, startup, steady-state throughput, allocations and peak memory. Report distributions from interleaved runs on fixed hardware. Keep end-to-end and kernel-only measurements separate.

Include scalar arithmetic, vector tails, branching, repeated maps, reference reuse, dynamic text, data parsing and pixel workloads. Record a Rust baseline per workload and explain major differences at the instruction or allocation level. Set performance budgets from repeated measurements on a dedicated runner. Require an explanation and an explicit decision for regressions outside the measured noise band. A smaller object alone cannot establish speed parity.

For nested scripts, bound specialization and fail standalone builds on unresolved text. Use the interpreter as a separate correctness oracle. [Three gains](tools/llvm/lane-word-many.s) and [four gains](tools/llvm/lane-word-four.s) now share one loop matching [the direct numeric capture](tools/llvm/named-param.s). [Measurements](RECOVERY.md#sharing-loops-across-predicted-alternatives) separate host selection and compile time from kernel size. Keep special arithmetic constants, source errors and evaluation order intact as coverage expands.

### Data, networking and persistence

[Data words](DATA.md) cover JSON, hex, UDP and a small snapshot store. TCP already has a [loopback fixture](core/tests/cases/rs_tcp.s). The [Echo Court check](ECHO.md#two-players-and-loopback-replay) exchanges game saves over Python loopback sockets. A second test runs [persistent Slang peers](ECHO.md#persistent-slang-peers) over loopback. Slang peers enforce frame limits and connection deadlines. Exercise cancellation and independently paced input before testing remote play. The [HTTP host](HTTP.md) now bounds output and checks cancellation between instruction batches. Blocking calls still require their own deadlines.

- Specify encoding, message framing, partial reads and writes, EOF, timeouts, cancellation, queue bounds and reconnect behavior. Test empty datagrams, binary payloads, truncation and peer disconnect during a frame. Prevent the compiler from performing effects during folding. Check handles close on errors.
- Preserve missing, null, empty, 404 and large numeric identifiers distinctly. Test duplicate keys, Unicode, size limits and malformed input across supported runtimes. Define a save schema version and a deterministic migration command with a dry run.
- [The current store](core/src/flat.rs) rewrites the snapshot and uses a pending file. Define the crash model and durability contract before promising durable commits. Test process termination before and after each write, sync and rename, disk full, stale writers, interrupted recovery and simultaneous readers. Verify the reopened store contains a complete old or new transaction. Test directory synchronization and recovery on each supported filesystem. Keep backups and rehearse restore.
- Verify the FLATSDB2 version and integrity on a copy before reading recovered data. Require read-only fixtures and expected query results before offering import. Benchmark snapshot sizes and update rates before choosing an indexed or journaled implementation.

### One end-to-end creative project

Use a small original scene as a release test. A moving object hits a wall, changes a pixel effect, triggers a tone and records a score. Feed input from a timestamped log and fix the random seed. Save halfway, reload in a fresh process and replay to the end. Compare state at each tick, audio samples and selected frames against an uninterrupted run. Keep the scene small enough to debug by hand.

| Layer | Implementation order | Acceptance test |
| --- | --- | --- |
| Game loop | Fixed 60 Hz simulation, input snapshot, collision, events, render interpolation, save and resume | Replay at 30, 60 and 144 Hz display rates and after a delayed frame. Equal tick state and event order |
| Audio | Extend [the triangle](examples/triangle.s) to a native PCM writer, block processing, mixing, then device playback | At 48 kHz produce 800 samples per simulation tick. Vary audio buffer boundaries without changing samples. Log underruns, clipping and device recovery in a sustained playback test |
| Pixels and GPU | Keep [CPU shading](examples/shade.s) and the [validated WebGPU ripple](WGSL.md) as references before fusing texture writes | Compare CPU bytes, document per-fixture f32 tolerances, test odd dimensions, device loss and fallback when branch results disagree |
| Studio and export | Exercise project creation, edit, diagnostics, undo, run, cancel, save, reopen, hot reload and export | Browser automation checks unsaved edits, reconnect, malformed projects and fresh installation. The exported scene runs from its own directory without the development checkout |

Record the browser, driver, device and measured frame and audio deadlines. Keep real hardware results separate from offline and software-rendered tests.

### Self-hosting without losing the bootstrap

1. Version a deterministic typed IR dump with source spans, effects, ownership and the backend decisions from the execution report. Round-trip fixtures and reject incompatible versions explicitly.
2. Expand the existing s [scanner](core/src/bend/scan.s), [block walker](core/src/bend/blocks.s), [lowering](core/src/bend/lower.s) and [LLVM writer](core/src/bend/llvm.s). Compare each compiled stage with its interpreted version on accepted and rejected programs.
3. Move parsing, name resolution, typing, partial evaluation and scheduling into s one component at a time. Keep the Rust implementation as a reference until the replacement handles compiler sources and the application corpus.
4. Build stage 1 with the last trusted Rust bootstrap, stage 2 with stage 1 and stage 3 with stage 2. Require normalized IR and observable behavior to agree between stages 2 and 3. Rebuild from a clean checkout offline using documented inputs. Inventory Rust runtime, allocator, OS, LLVM and linker dependencies separately. Record exactly which are still required.

### Distribution, maintenance and recovery

- Proposed platform order is Linux x86-64, Windows x86-64, then macOS on Apple silicon. Add native runners before listing support. Verify scalar execution and every advertised SIMD level on suitable machines. Check path handling, permissions, dependencies and temporary file cleanup on each OS.
- Publish one version manifest for the CLI, language, standard library, IR, world files and save schemas. Give every breaking change an example, compatibility window, migration fixture and rollback procedure. Record a release owner, supported versions, issue triage process, dependency and license review, and response plan for bad builds.
- Package binaries, standard library, licenses, docs, checksums and build instructions together. Verify provenance, clean installation, offline use, upgrade from the last supported version and rollback with a real project. Keep immutable previous releases.
- Push tested commits regularly. From a full clone, verify all expected refs, create a Git bundle with all refs and run `git bundle verify`. Store a second copy independently of the primary Git host. Back up untracked assets, project files, saves, toolchain inputs and the recovered history archive separately. Before each release, restore into an empty directory and rebuild the sample project. A shallow clone alone cannot recover earlier history.

## Release decision

Block promotion for reproducible wrong code, lost or corrupted saves, undocumented fallback on a guaranteed path, uncontrolled resource growth in a supported workload, or a broken install or restore. Publish exclusions and known limitations with the artifacts. If a problem appears after release, pause distribution of the affected version, retain a minimal reproducer, direct users to the last compatible build and ship the fix with a regression test. Rehearse rollback before changing an on-disk format.
