# s to Bend

The original target was Bend 2 with C, GPU and JavaScript output. See [current backends](BACKENDS.md) for implemented compilation paths.

## Finite laws

A top-level `law` checks a numeric contract when Slang parses the unit, before executing its first instruction. It takes three literals on its left, a label, one or more inclusive integer ranges, and a predicate. For example, [laws.s](examples/laws.s) checks the same script it later calls.

```
{x~ 3 * =~ 1 +} gain$
{gain stays in one byte} {x 0 84} {gain. =~ 256 <<} law
{addition commutes} {x -8 8 y -8 8} {x~ y~ + =~ sum# y~ x~ + =~ sum~ ==} law
42 x# gain. =~ >
```

Running this prints 127. Change 84 to 85 and parsing stops with `line 2: law 'gain stays in one byte': counterexample at x=85`. The last variable varies fastest. Slang removes successful declarations before specialization. They add no instructions to a standalone image. Quote `{law}` when using the word as text.

Each range is a name and two signed 32-bit bounds. Up to 16 variables, 65,536 combinations and 256 expanded operations per clause, including calls, are allowed. The per-unit budget is eight million variable bindings and operations. Empty domains, missing inputs, non-finite results and unsupported effects fail the check.

The checker runs the machine's numeric operations in isolation. Use finite numeric literals, variable reads, numeric assignments, arithmetic and one final numeric comparison (`==`, `<<`, `>>`, `<<=`, `>>=`). Direct calls expand the latest preceding literal script definitions up to 16 calls deep. Cycles fail during expansion. Keep scripts straight-line and use named slots for inputs. Dynamic replacements, ambient state, recursion and I/O are outside the checker. Put declarations at file scope for build-time checking. Dynamically generated text can only be checked once parsed.

[Guarded laws](examples/guarded-law.s) restrict which assignments reach the predicate. Both clauses must be pure and end in a comparison.

```text
{x~ 3 *} triple$
{triple. =~ 1 +} gain$
{gain fits a byte} {x 0 255} {x~ 85 <<} requires {gain. =~ 256 <<} law
```

The checker evaluates the guard first and restores the declared inputs before testing the predicate. Each clause must define its own temporaries. A non-finite guard or a guard rejecting every assignment is an error. A false guard skips evaluation, so a nonzero precondition can protect a division.

The standalone compiler independently checks comparisons on linear expressions of `argc~ 256 %` over all 256 residues. It folds a uniform result even through specialized calls. For the example, the maximum of `gain` is 766. The compiler can erase a branch testing that bound. A comparison against 256 varies and is rejected in this profile, even with the guarded law present.

### Reusing a fact at a call site

The standalone compiler can also reuse a checked law for a nonlinear calculation. [law-call.s](examples/law-call.s) prints `fits` and produces the same executable as `{fits} >`.

```text
{x~ x~ *} square$
{square. =~ 1 +} curve$
{small curve fits} {x 0 255} {x~ 16 <<} requires {curve. =~ 256 <<} law
argc~ 16 % =~ x# curve. =~ 256 << {fits} >? // {overflow} >! //
```

The checker records which input combinations pass the guard and verifies the predicate for each admitted combination. Here every remainder from 0 through 15 is covered. Changing the modulus to 17 leaves 16 uncovered, so Slang cannot apply this proof.

This optimization accepts up to 16 named inputs with positive integer moduli at the entry of a plain standalone unit. Only unconditional literal script definitions and literal comments may precede the declarations. After the declarations the compiler scans up to 63 complete assignments or literal comments before the call. Interpolated comments stop the scan. It accepts finite numeric literals such as `7 other#` and positive integer remainder assignments such as `argc~ 16 % =~ x#` to ordinary global names. A numeric copy such as `x~ saved#` snapshots a proven remainder, even through a chain of ordinary global slots. Reassigning `x` later leaves `saved` intact. An integer offset applied to a saved remainder (for example `raw~ 1 - =~ x#`) shifts every checked tuple. Two saved expressions with the same modulus may also be added or subtracted. For example, [derived inputs](examples/law-derived.s) form `x = 2r + 1` and `y = x - r` before overwriting the original remainder `r`. The compiler tracks a signed scale and offset for each binding. Both endpoints of every intermediate expression must stay in signed 32-bit range. For [mixed periods](examples/law-mixed.s), the compiler checks every intermediate value at each argument count in the joint cycle. Copies share the resulting immutable table. For example, the sum of the remainders modulo 6 and 4 is always even and first reaches 8 at argument count 11. [Integer scaling](examples/law-scaled.s) accepts a signed 32-bit literal on either side of a proven input. It checks the scaled endpoints of affine expressions or every element of a mixed cycle. An overflowing intermediate invalidates the proof even if a later multiplication by zero would erase it. Copying from an unknown or literal-only slot stops the scan. Only the latest assignment to each input counts. A literal assignment clears that input’s proof. Every reachable tuple must lie inside at least one checked domain and pass its own guard. All remainders share the same unchanged argument count. Check one complete period, the least common multiple of the moduli, with a limit of 65,536 tuples and eight million axis checks per group. For example, modulo 6 and modulo 2 always agree on parity. Modulo 5 and modulo 2 first disagree at five arguments. For example, with a guard requiring the sum to be below 8, moduli 4 and 5 qualify. Two moduli of 5 allow the excluded pair (4, 4). Script redefinitions, pending arguments and other instructions stop the scan. The call, result lookup, comparison bound and operator must still match as a group. The optimizer keeps the call and replaces the comparison with a known truth. Ordinary liveness analysis then removes unused calculations. Nested numeric calls must start and finish with an empty argument line because a pending argument can change a call into a repeat.

[Products of two saved expressions](examples/law-product.s) use the same argument count for both factors. The verifier checks every product over the joint period, even when the periods are equal. Endpoint checks alone would miss an interior maximum. The example multiplies a signed counter by a second counter with the same parity. Its guard excludes combinations that would be possible if the counters were independent. Changing the first period from six to five invalidates the proof.

[The disjoint range example](examples/law-strips.s) proves the same multiplication bound for `x` from 0 through 1 and from 2 through 3. Both proofs cover `y` from 0 through 4. The compiler pools declarations with the same script environment, script, comparison, bound and set of input names. The two strips declare their axes in opposite orders. The compiler maps the latest modulus for each name into the original order of each guard before reading its coverage bitmap. Removing just the upper strip’s last column leaves the reachable tuple (3, 4) uncovered, so the optimization no longer applies. All 20 argument counts in the joint period matched the interpreter. Both compiler paths emitted the same image.

A successful check covers the stated inputs and the literal body at that point. It gives no guarantee about later redefinitions or inputs outside the domain. General Bend proofs, enforcement at arbitrary call sites and automatic reduction reassociation remain open. Use [std/check.s](core/std/check.s) for runtime tests.

## Original Bend design

The Bend program is what the s machine leaves to do when it runs the program at build time. The machine runs with every value either known or unknown, where an unknown is what comes from input, the outside, or a known bound being passed. Known work is done at build time. Each operation on an unknown value is written out as Bend. An s construct the run never reaches needs no Bend form.

- A script, a replacement body and a continuation after a call are each a Bend function. A jump is a tail call, which Bend emits as a `musttail` jump.
- Each name is a slot, and each word's meaning is fixed by generation at build time. A replacement that changes after input is guarded by its generation number.
- The line at each op is function arguments, because its depth is known there.
- Effects are `IO` `do` blocks in s order: print, files, process (`<`), arguments, TCP, time, random, spawn and channels. Reading stdin (`<_`) is a Bend effect that s adds, as a `.c` file and a `.js` twin.
- A fork is a fork-join parallel call over the lane range, and `!` sends it to the GPU. A lane is a pure function from the state at the fork to its line and its writes, and the join gathers the halves. `reduce` is a tree fold where a law states that its body is associative.
- The proposed Bend backend would also send laws to its proof checker. The finite checker above runs directly in Slang’s parser.
- Text built and run at runtime (`~`, `?)`, `><`) is a build error naming the site. That program builds through Rust.

## Numbers

- By default numbers are Bend's own. A name proven to hold whole numbers in `0..2^32` is `U32`; every other number is `F32`.
- A precision mode is an s feature, opted into: an exact software f64, and an arbitrary-precision integer (like BigInt), both built from `U32` in Bend. A name or fork in precision mode prints what the machine prints.

## Tests

Each test goes s → Bend → clang binary and is compared with the machine, at the precision the program asks for:

- the corpus cases that run no built text;
- `examples/blodra.s` with its 300 walks;
- the fold cases;
- `examples/lanes.s`, including the million lanes;
- the loads brought to the haul.

The CPU-parallel run is tested in the container. The GPU run is on a machine with a GPU.

## Where it stands

`s3 bend file.s -o out` builds an s program to Bend and from there to a binary (`-o out.bend`, `.c`, `.js` stop earlier). It needs `bend` on the PATH, or `S3_BEND` naming it (a `main.ts` runs under bun).

Built and the same as the machine:
- 25 of the 30 corpus cases, with files (`r r@ w +w mv`, handles `f +f @f f- f_ _f ?eof`), the shell (`<`) and the seeded random numbers (`#prng`, `` `prng ``, the machine's own generator);
- `examples/lanes.s`, its million-lane fork a map over the list, in parallel;
- `examples/blodra_in.s`, the cube walks read from stdin, all 300 walks;
- the input programs in `core/tests/bend` (`check.sh` runs them): sums from stdin, fib from the arguments (non-tail recursion, 13x the machine), words per line, a fork over numbers from stdin, a command interpreter on `?)`.

A pure fork over a list runs in parallel: the list cut once into runs of 4096 held in a balanced tree, the halves of each node a Bend parallel call.

Not yet:
- threads and tcp (`t -t <t >t *** tcp`): each is a build error naming its site;
- a line whose length comes from input (`std_sh`'s spill of a shell's lines);
- numbers are F32, so `tail.s`'s sum of a million and `std_math`'s random f64 differ in their digits; the precision mode is not built;
- lists are linked lists of boxed values: a fork over numbers runs at about the machine's speed on two cores, behind its SIMD on one.

## s3 native

`s3 native file.s -o out` writes the same residue as Rust and builds it with rustc. Numbers are f64, texts Arc<str>, lists Arc<Vec> moved on their last use and changed in place, lists of numbers Arc<Vec<f64>>. A function calling itself last is a loop; scripts calling each other last fold into one loop at build time. A fold over the residue (shared with the Bend writer) keeps only the parameters a function reads, the outputs a caller reads and the statements whose values are read, and passes V parameters read only as numbers or text unboxed. A worker message that does effects runs on its own thread from `<t` to `>t`; one that does none folds away. All 30 corpus cases, the input programs and the blodra walks match the machine. Bend matches 27: std_math and tail differ in F32, and rs_tcp needs a second thread, which Bend's IO does not have.

### Disjoint product guards

[The product regions example](examples/law-product-regions.s) uses the existing joint-period checker. The reachable products are −4, −3, −1, 0, 1, 3, 4 and 9. Separate declarations omit the gaps and the middle one swaps the order of the axes. A copy of the product remains valid when its source changes. A write to the copy invalidates it. The CLI test `entry_proofs_require_joint` compares all twelve argument counts and removes an interior value or changes the guard while keeping the outside bounds intact.
