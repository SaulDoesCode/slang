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

Use [`--report` and `--strict`](../../BACKENDS.md) to inspect backend selection and require every emitted map to use LLVM. With `--strict`, a program with no eligible kernels also fails. Both switches work with `--stages`.

## Run compiled s stages

```sh
target/release/s3 stages -o target/stages
target/release/s3 llvm --stages target/stages tools/parity/invariant.s -o target/invariant
target/invariant 17 9 0.5 -2
```

For a standalone-only bootstrap use `s3 stages --standalone -o target/stages`. On Linux x86-64 the integration test assembles [decimal.S](decimal.S) through [decimal-check.rs](decimal-check.rs) and verifies the standalone output kernel against the seed formatter. To update the embedded sequence, assemble with `as --64 tools/llvm/decimal.S -o target/decimal.o`, verify there are no relocations and extract `.text` with `objcopy -O binary -j .text target/decimal.o target/decimal.bin`. Use the hexadecimal bytes in `realprint` in [elf.s](../../core/src/bend/elf.s), then rebuild the stages.

### Standalone bootstrap memory

For a local comparison from the repository root, use the same compiler profile and Rust toolchain on both revisions. Run in a fresh process on Linux. This records the maximum resident set of one process in the bootstrap tree, in KiB. It does not sum concurrent processes.

```sh
python3 - <<'PYTHON'
import resource, subprocess
subprocess.run(["target/debug/s3", "stages", "--standalone", "-o", "target/measure"], check=True)
print(resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss)
PYTHON
```

On the development host the previous revision (`912fa3c`) measured 4,585,392 KiB. After splitting large assembler branches into helpers, the same command measured 515,720 KiB. A separate run that recorded each rustc invocation measured 181,148 KiB for the scanner and 544,864 KiB for the assembler. Both new runs produced byte-identical stage binaries. These figures cover the two-stage debug bootstrap only.

### Full bootstrap

`s3 stages -o target/stages` uses the native backend and rustc to compile six embedded s programs into a directory. Four belong to LLVM. The other two plan byte transitions and write [standalone ELF images](../../BACKENDS.md#standalone-linux-x86-64). Use a trusted directory and rebuild it after changing the compiler. The second command executes the four LLVM stages as child processes during compilation. Put `--stages DIR` before the source path. The resulting binary runs independently of the directory. Without this flag the compiler uses the Rust parser and interprets the three backend programs in process, avoiding subprocess startup.

For each distinct plain source body, including nested definitions and predicted scripts, [scan.s](../../core/src/bend/scan.s) reads a line of space-separated decimal Unicode scalar values. Each output row gives the start and exclusive end of a token in scalar positions. Rust checks the ranges and gaps, classifies words and decodes interpolation. Bodies with active bead marks still use the Rust parser. The partial evaluator caches decoded bodies by exact source for the duration of a build. The backend passes compiler-generated tapes through `blocks`, `lower` and `writer`. An unsupported map can still use Rust. Missing executables and process failures stop the build.

## Predicting nested scripts

[The scalar example](predict.s) uses two choices twice in an interpolated script. The argument count selects addition or multiplication. The sign of the input selects 2 or 3. Four possible sequences reduce to ordinary arithmetic under two boolean tests. [The map example](predict-map.s) moves the choice outside a whole numeric fork.

```sh
target/release/s3 native tools/llvm/predict.s -o target/predict
target/predict 7
target/predict -7 scale
target/release/s3 llvm --stages target/stages tools/llvm/predict-map.s -o target/predict-map --keep
target/predict-map scale
```

The scalar commands print 13 and −28. Inspect `target/predict-map.ll` for separate add and multiply loops. The Rust host tests the argument count once before choosing a loop.

[Seven operator holes](correlated.s) come from the same branch. Independent enumeration counted 128 sequences and exceeded the 64-path limit. The compiler now groups literal outputs by the identity of their dominating condition, preserving true and false order for each output. Only two sequences remain. Matching spellings alone never establish that relationship.

The [nested map](correlated-map.s) emits byte-identical LLVM IR to [two named functions](named-correlated.s) in the linked checks. Both versions generated 1,366 bytes of IR in the local check. Each invocation executed one kernel and matched the interpreter for all 101 values. This covers the loops. The executable still uses a Rust host.

When `~` consumes a finite selection, the partial evaluator follows each distinct selector once per path. It reuses a dominating condition when both alternatives are literal texts or numbers. Other known choices use exact text comparisons. Each candidate goes through ordinary frame specialization and folding. Repeated holes share their selector. A syntax error in a predicted body belongs to the branch that selects it. The product is capped at 64 per expansion, subject to the normal build budget and compatible branch exits.

For unrestricted source, `s3 native` can fall back to the machine. The machine keeps up to eight reference-counted eval targets per runtime. It tries the previous body's last successor first, checks source identity or exact content, then uses normal resolution on a miss. Every hit enters a fresh frame with live bindings. This runtime cache reuses a compiled chunk when available or a decoded unit otherwise. It does not generate new machine code at runtime. The LLVM command still requires a representable native host.

[Nested calls inside a lane](lane-correlated.s) capture seven operator choices made by one caller condition. The partial evaluator records each map parameter’s original SSA source. Shared conditions prove correlation across the boundary. Only a local comparison is legal inside the lane. The map pass lifts that comparison and recovers the original condition before dispatch. Both loops match [named functions](named-correlated.s) byte for byte.

## Unit remainder

For a literal positive divisor of one, the Slang LLVM writer replaces `frem` with subtraction of the truncated value and restores the dividend sign with `llvm.copysign`. This preserves negative zero for whole negative inputs. The usual Euclidean correction still follows. For finite doubles the fractional subtraction is exact. Magnitudes below one subtract zero, and larger values differ from their truncated values by less than one. Other divisors retain the general path.

Run `python3 tools/parity/unit_rem.py` after a release build with llvmlite, rustc and a Linux C linker available. Optionally pass the module emitted by the previous compiler for [unit-rem.s](unit-rem.s). The benchmark validates 8,203 values including signed zero, subnormals, infinities and random bit patterns. NaNs compare by classification. Each measurement transforms 65,536 fresh doubles, excluding compilation and buffer reset. Six warmups precede 60 timed passes with rotating order.

On one AMD EPYC 7763 host, the medians of five run medians were 0.212 ns/value for Slang, 0.229 for the previous lowering and 0.230 for optimized Rust 1.100.1 with the native CPU target. Disassembly showed four vector groups per main iteration versus one previously. GNU size reported 627 versus 339 text bytes including constants for the two Slang objects. This is a throughput win for this kernel with a code size cost. Neither startup nor the surrounding program was timed.

## Choices inside a lane

The [native optimization pass](../../core/src/bend/choices.rs) shares matching numeric or boolean assignments at the start of two alternatives. It follows renamed intermediate values and compares floating-point constants by their bits. It stops at the first difference, effect or control transfer. In [shared-prefix.s](shared-prefix.s) the generated host computes `x * 3 + 5` once before choosing the final operation.

[The lane example](lane-choice.s) constructs an arithmetic script inside the map. Its operator is fixed for the entire list. A single text comparison against a captured variable can select between two straight-line numeric kernels when the map has one live result and both paths yield normally. If the host chose between two literals it can reuse the original condition. Otherwise it compares the operator once per map. [Other captured numbers](lane-capture.s) remain kernel arguments. [An element-dependent choice](lane-local.s) stays in the loop.

```sh
for name in named-map lane-choice lane-local; do
  target/release/s3 llvm tools/llvm/$name.s -o target/$name.ll
done
cmp target/named-map.ll target/lane-choice.ll
grep 'select i1' target/lane-local.ll
```

The integration check compares the first two modules with the predicted whole-map example, runs both choices and checks dispatch counts with `S_FORKS=1`.

### Multiple fixed choices

[The two-operator script](lane-pair.s) chooses between doubling and adding 2, then between subtracting and adding 3. The host uses the argument count and the sign of the first argument to select one of four loops. Each invocation dispatches once for all 101 values. The compiler accepts both nested choices from one interpolated script and successive evaluations.

The planner follows at most 63 binary splits per map, independently of the partial evaluator's 64-combination limit. Each comparison must use captured text or the printed form of a captured number. Repeating the same test on a path reuses its known answer. Each completed path must be straight-line numeric or boolean work. The planner compares instructions, operand order, types and results, allowing local variable IDs to differ. Captured inputs retain their identities. After coefficient selection, remaining floating-point literals must match bit for bit, including signed zeros and NaN payloads.

Only distinct bodies count toward the expansion budget. Identical alternatives collapse. If separate branches still reach the same body, the host computes a small numeric index once before the loop and dispatches to a single copy of that body. Exceeding either budget or encountering an unsupported path leaves the whole map intact. Planning finishes before any new function or variable IDs are allocated.

Up to four kernels retain the previous specialization rules. For five through eight, the planner estimates 200 bytes of loop code plus 48 bytes per addition, subtraction or multiplication across all distinct kernels. Numeric wrappers and reads are free in this estimate. Other operations, more than eight kernels or a total over 2,048 bytes keep the generic map. The estimate applies after coefficient sharing. It models LLVM kernel text on one x86-64 host and excludes host dispatch, native CPU variants and data. Actual object size can differ.

| Example | Reason | LLVM kernels |
| --- | --- | ---: |
| [Alias](lane-alias.s) | Two scripts fold to 3, leaving two independent operator choices | 4 |
| [Overlap](lane-overlap.s) | Either optional doubling alone gives the same loop | 3 |
| [Repeated](lane-repeated.s) | One operator selected once and used three times | 2 |
| [Independent](lane-limit.s) | Eight three-operation bodies exceed the text budget | 0 |

Compare the generated module with [four named functions](named-pair.s) and inspect the host object sizes using llvmlite and GNU size.

```sh
for name in lane-pair named-pair lane-alias lane-overlap lane-repeated; do
  target/release/s3 llvm tools/llvm/$name.s -o target/$name.ll
  python3 cli/src/llvm.py target/$name.ll target/$name.o
done
cmp target/lane-pair.ll target/named-pair.ll
cmp target/lane-pair.o target/named-pair.o
cmp target/lane-alias.ll target/named-pair.ll
cmp target/lane-alias.o target/named-pair.o
size target/lane-pair.o target/named-pair.o target/lane-alias.o target/lane-overlap.o target/lane-repeated.o
```

[The third selector](lane-limit.s) would require eight kernels. The integration test checks that the compiler keeps one Rust map and compares all eight outputs with the interpreter. The generic Rust loop does not produce a kernel trace.

### Selecting coefficients before a map

[The gain example](lane-param.s) selects a script that multiplies by 3 or 5. The host chooses the number once and passes it as a double to one vectorizable loop. Its LLVM matches [a direct numeric capture](named-param.s). [The affine example](lane-affine.s) chooses a multiplier, an offset and a final operator. Only the operator needs separate loops. [The fractional example](lane-fraction.s) combines a runtime offset with a selected coefficient one representable step above 3. With offset −3 and input 1 the result is nonzero.

Before expanding a branch, the planner checks that both arms bind the same types, perform the same operations in order and return corresponding values. A direct literal in addition, subtraction or multiplication can vary when the other operand matches and is nonliteral. The planner preserves operand positions. Repeated uses of the same guard and ordered pair of literal bit patterns share one argument. A map can add up to four arguments this way. Further choices use ordinary specialization under the existing kernel and planning limits.

Zeros, nonfinite literals and multipliers of ±1 or ±2 stay constant. [The doubling example](lane-double.s) keeps separate loops for 2 and 5 so LLVM can implement doubling with addition. Inspect the optimized object on the target CPU with the commands below.

```sh
for name in lane-param named-param lane-double lane-affine lane-fraction; do
  target/release/s3 llvm tools/llvm/$name.s -o target/$name.ll
  python3 cli/src/llvm.py target/$name.ll target/$name.o
done
cmp target/lane-param.ll target/named-param.ll
cmp target/lane-param.o target/named-param.o
size target/lane-param.o target/lane-double.o target/lane-affine.o
objdump -d target/lane-param.o target/lane-double.o
```

### Numeric words inside a script

[The numeric word example](lane-word.s) chooses `3` or `5` and runs `{~gain~ * =~}` on each element. The planner recognizes the exact formatting of a captured number. If the surrounding branch produced two literal numbers, the planner compares their s spellings at compile time and reuses its boolean. Otherwise the host can use numeric equality for a finite canonical spelling that round-trips exactly. Other spellings keep the text comparison. A comparison depending on the current element stays in the lane.

The parser still determines what each candidate script means. Converting text to a number just to compare it would lose distinctions such as `05` versus `5`. [Mixed text and numbers](lane-word-text.s) retain a generic Rust map. [Three](lane-word-many.s) and [four](lane-word-four.s) numeric choices produce the same single kernel as a direct numeric capture. [Two substitutions and an operator](lane-words.s) emit the same kernels as the affine example above.

```sh
for name in lane-word lane-word-many lane-word-four named-param lane-words lane-affine; do
  target/release/s3 llvm tools/llvm/$name.s -o target/$name.ll
done
cmp target/lane-word.ll target/named-param.ll
cmp target/lane-word-many.ll target/named-param.ll
cmp target/lane-word-four.ll target/named-param.ll
cmp target/lane-words.ll target/lane-affine.ll
```

[Three whole scripts](lane-script-many.s) select a multiplier and an offset together, including two alternatives with the same offset. The planner walks consecutive tests of one capture only when each nested decision returns its outputs unchanged. It aligns the arithmetic and the returned values across all arms before committing new parameters. Equal ordered selections share an argument. A failed merge leaves the ordinary split planner available. The planner allows 63 splits, four added parameters and up to eight kernels per map under the [expansion budget](#multiple-fixed-choices).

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
