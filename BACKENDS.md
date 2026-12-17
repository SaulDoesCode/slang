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

This experimental profile accepts closed scalar programs after partial evaluation. Its runtime inputs are the argument count and the low byte of that count. Supported cases include comparisons with nonnegative integer constants, constant output per path (up to 4,096 bytes), constant exits, and exit-only integer expressions starting with `argc~ 256 % =~` followed by bounded additions, subtractions or multiplications by integer literals. The compiler checks intermediate bounds before reducing the exit to a byte. Linux includes the executable name in its count, so the emitter adjusts both comparisons and affine offsets.

The compiler follows each condition through the remaining statements, reuses known decisions and merges identical alternatives. It stops after 127 tree nodes or 32 nested decisions. Unresolved script text, dynamic argument strings, residual calls, maps, input and unsupported effects fail compilation. There is no interpreter fallback. The output gets replaced only after a successful build.

[elf.s](core/src/bend/elf.s) encodes x86-64 instructions, resolves forward branches and emits a final ELF image directly. There are no relocatable objects, external linker, dynamic loader, Rust runtime or rebuild hooks in that path. The image contains one read/execute segment and uses Linux write and exit syscalls. Each printing path uses one write and assumes a writable blocking stdout. Short writes and errors are not retried. The fixed-address image has no section or symbol table.

The compiler itself still uses Rust for partial evaluation, path analysis, stage orchestration and writing the decoded bytes. By default it runs the Slang assembler in process. To use the compiled Slang scanner and assembler, run `s3 stages -o target/stages` then `s3 standalone --stages target/stages examples/standalone.s -o target/choice`. Both modes produce the same 153-byte example here. The bootstrap still uses rustc. Full compiler self-hosting remains open.
