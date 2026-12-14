# Compiling numeric forks with LLVM

`s3 llvm` takes a regular s file. After partial evaluation, the s [block walker](../../core/src/bend/blocks.s) resolves local variables and calls, the s [expression lowerer](../../core/src/bend/lower.s) selects instructions, the s [LLVM writer](../../core/src/bend/llvm.s) emits numeric loops, and rustc links those loops into the Rust host. The default `s3 native` path stays independent of LLVM tools.

```sh
cargo build --release --locked
target/release/s3 llvm tools/parity/lanes.s -o target/lanes.ll
target/release/s3 llvm tools/parity/lanes.s -o target/lanes --keep
S_FORKS=1 target/lanes 17 3 dump
```

An output ending in `.ll` requests just the kernel module. This works with s3 alone and fails if there are no eligible maps. A binary build writes the module beside the executable when it has kernels. Use `--keep` to keep the generated Rust and object file too. On Linux, inspect the actual loop with `objdump -d target/lanes.o`.

For a binary, install rustc and a clang that accepts opaque pointers. When clang is absent, the CLI tries Python 3 with llvmlite (tested with 0.50.0 and LLVM 22 on Linux x86-64). Override the executables with `S3_RUSTC`, `S3_CLANG` and `S3_PYTHON`. Both object writers target the build CPU. Rebuild for a different CPU or after editing an input file. There is no automatic rebuild for this backend.

## Run compiled s stages

```sh
target/release/s3 stages -o target/stages
target/release/s3 llvm --stages target/stages tools/parity/invariant.s -o target/invariant
target/invariant 17 9 0.5 -2
```

The first command uses the native backend and rustc to compile four embedded s programs into a directory. Use a trusted directory and rebuild it after changing the compiler. The second command executes those files as child processes during compilation. Put `--stages DIR` before the source path. The resulting binary runs independently of the directory. Without this flag the compiler uses the Rust parser and interprets the three backend programs in process, avoiding subprocess startup.

For a plain main file, [scan.s](../../core/src/bend/scan.s) reads a line of space-separated decimal Unicode scalar values. Each output row gives the start and exclusive end of a token in scalar positions. Rust checks the ranges and gaps, classifies words and decodes interpolation. Files with active bead marks and nested script bodies still use the Rust parser. The backend passes compiler-generated tapes through `blocks`, `lower` and `writer`. An unsupported map can still use Rust. Missing executables and process failures stop the build.

## Boundary between Rust and s

The [Rust block encoder](../../core/src/bend/llvm.rs) works on the same optimised functions as the Rust writer. Once output liveness and numeric types settle, each pure numeric map with one live result can become a kernel. It accepts f64 arguments, exact bit-pattern constants, arithmetic, Euclidean remainder, ordered comparisons, boolean operations and selection. Both paths of a branch must be pure. Small helper calls, including fused lanes, can be inlined. There are no fast-math flags.

Rust serialises the lane and its reachable helper bodies as private postfix instructions. It checks arities, rejects effects and patches call addresses. The header gives the number of instructions. The first instruction is at address zero. A local binding consumes a graph reference, and a read reuses that reference. For example, this tape adds one input to itself.

```text
6
Leaf F %v0
Bind 7
Read 7
Read 7
Apply Add 2
Done 0
```

`blocks.s` walks the instructions and maintains the operand stack, local bindings, scope boundaries and return addresses. A call gets fresh bindings. `Then` and `Else` see the same outer bindings. At `Merge`, each pair of results becomes one `If` node. Both arms must be pure. The walker limits call and branch nesting to 32 and execution to 16,384 instructions. Missing variables and exceeded limits keep that map in Rust. The tape is a compiler-internal representation for trusted input.

Rust takes the final row from the walker as the selected result and sends the remaining rows to `lower.s` in dependency order. The first row contains the node count and the zero-based result index. Each following row is a numeric or boolean leaf (`F` or `B`) or an IR operation with earlier row indices. This graph scales an input and applies a ceiling.

```text
6 5
F %v0
F %a0
F %a1
Mul 0 1
Lt 3 2
If 4 3 2
```

The embedded `lower.s` keeps parallel lists of types and resolved operands. It removes redundant numeric boxing, chooses ordered comparisons and typed selects, and assigns SSA names only to actual instructions. Euclidean remainder becomes seven instructions including signed-zero preservation. An unsupported expression exits this stage with status 2. The host discards any partial records and keeps the Rust map. Unexpected compiler errors fail the build.

Rust counts the emitted instructions and supplies the function name and capture count to `llvm.s`. Its input for this example follows. The final line names the value to store.

```text
s3_map_0 2 3
mul %v1 %v0 %a0
lt %v2 %v1 %a1
pick %v3 %v2 %v1 %a1
%v3
```

The s writer consumes trusted compiler output. It writes a loop over a mutable column with a zero-length guard, one load and one store per lane. Rust passes the pointer, a 64-bit element count and each captured double by value. `Arc::make_mut` reuses a unique column and copies a shared one. The host keeps ownership. Each kernel runs serially and LLVM can vectorise it.

The build reports kernel counts and reasons for Rust maps. These counts cover specialised sites, including alternative paths through a program. Set `S_FORKS=1` to see which kernels actually ran. Unsupported maps such as powers, text, multiple live results, canvas writes and effects keep their existing Rust implementation. A binary can have zero LLVM kernels. Programs requiring the interpreter fail to build in this mode. The parser, partial evaluator, numeric analysis, host and linker still depend on Rust.

## Reproduce linked checks

```sh
cargo test --release --locked -p s3-cli --test llvm
python3 tools/llvm/integration.py
python3 tools/parity/compare.py --llvm --lanes 65535 65536 1000000 --rounds 32
```

The [integration check](integration.py) checks the scanner and all three backend stages interpreted and compiled, verifies five block tapes, twelve expression graphs and nine rejections, exercises shared columns, captures, empty inputs, negative and zero divisors, signed zero via reciprocals, mixed backends and the full 48,000-sample triangle. The [parity harness](../parity/compare.py) checks all output values at eight sizes against the interpreter and hand-written Rust before timing. See [recovery notes](../../RECOVERY.md) for measurements.

To compare against a previous compiler, supply `--reference path/to/old/s3` to the integration check. Use `4dee1ca` for the embedded pipeline, `9b31471` for the Rust block walker, or `18b344a` for the Rust expression lowerer. The check compares nine complete LLVM modules byte for byte. The parity harness accepts the same option to include the previous native compiler in timing runs.

## Original standalone compiler

[kernel.s](kernel.s) reads the arithmetic body between a spread fork and its join. The initial value is the current element. Each group of three words consumes a constant, applies an operation and reads the result back onto the line.

```sh
cargo build --release --locked
echo '2 * =~ 1 + =~ 3 / =~' | target/release/s3 run tools/llvm/kernel.s > target/map.ll
```

The output defines `void s_map(double *xs, uint64_t n)`. It updates the first n elements in place. When n is zero it touches no memory. For a positive count, supply a writable array of n doubles aligned to eight bytes.

The accepted subset is one nonempty line of triples `integer op =~`. Use canonical decimal whole numbers between −9007199254740991 and 9007199254740991 and the operations `+`, `-`, `*` and `/`. The compiler checks the line before printing IR. Unsupported input exits with status 2. There are no fast-math flags. The prototype assumes sole ownership of its column and has no other readers or effects. The integrated writer above uses the host’s copy-on-write check.

### Execute and inspect

[check.py](check.py) uses llvmlite for LLVM verification, optimisation, assembly and JIT execution. It was tested with llvmlite 0.50.0. This check always needs llvmlite.

```sh
python3 -m pip install llvmlite==0.50.0
python3 tools/llvm/check.py
```

The checker first compares the IR produced by the interpreted and native builds of the s emitter. It then executes the generated code and checks all 71,704 output elements across six vector sizes against the original [s loop](../parity/lanes.s), its native executable and [hand-written Rust](../parity/hand.rs). It also checks an empty column, another arithmetic expression and rejected inputs.

Inspect `target/llvm/map.ll`, `map.opt.ll` and `map.asm`. On the test host LLVM 22 generated four f64 operations per vector instruction and a scalar tail. Doubling used a vector add of the register to itself. The loop loaded and stored the same address, with no per-round allocation or thread creation.
