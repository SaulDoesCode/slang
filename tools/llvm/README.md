# Compiling a numeric lane in s

[kernel.s](kernel.s) reads the arithmetic body between a spread fork and its join. The initial value is the current element. Each group of three words consumes a constant, applies an operation and reads the result back onto the line.

```sh
cargo build --release --locked
echo '2 * =~ 1 + =~ 3 / =~' | target/release/s3 run tools/llvm/kernel.s > target/map.ll
```

The output defines `void s_map(double *xs, uint64_t n)`. It updates the first n elements in place. When n is zero it touches no memory. For a positive count, supply a writable array of n doubles aligned to eight bytes.

The accepted subset is one nonempty line of triples `integer op =~`. Use canonical decimal whole numbers between −9007199254740991 and 9007199254740991 and the operations `+`, `-`, `*` and `/`. The compiler checks the line before printing IR. Unsupported input exits with status 2. There are no fast-math flags. The prototype assumes sole ownership of its column and has no other readers or effects. Integrating it into the general compiler requires proving that assumption or selecting a separate destination.

## Execute and inspect

[check.py](check.py) uses llvmlite for LLVM verification, optimisation, assembly and JIT execution. It was tested with llvmlite 0.50.0. Only this optional check needs that Python dependency.

```sh
python3 -m pip install llvmlite==0.50.0
python3 tools/llvm/check.py
```

The checker first compares the IR produced by the interpreted and native builds of the s emitter. It then executes the generated code and checks all 71,704 output elements across six vector sizes against the original [s loop](../parity/lanes.s), its native executable and [hand-written Rust](../parity/hand.rs). It also checks an empty column, another arithmetic expression and rejected inputs.

Inspect `target/llvm/map.ll`, `map.opt.ll` and `map.asm`. On the test host LLVM 22 generated four f64 operations per vector instruction and a scalar tail. Doubling used a vector add of the register to itself. The loop loaded and stored the same address, with no per-round allocation or thread creation.

This is an independent kernel experiment. A full compiler still needs to translate the shared typed residue, support general control flow and effects, and bootstrap itself. No speedup claim follows from inspecting one kernel.
