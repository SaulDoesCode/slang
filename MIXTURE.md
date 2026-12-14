# Mixtures

Load `std/mixture.s.` to experiment with decisions as data. This library is written in s. It adds no reserved syntax and stays out of `std/all.s.`.

```s
std/mixture.s.
{0 gt} {2 mul} {2 add} {shape} mix

3 {shape} decide >
3 {shape} residue >
3 {shape} dualize >
3 {shape} {add 2 div} according >
3 {shape} {0 lt} heresy >
```

At 3 the predicate chooses doubling. The results are 6, 5, the pair 6 5, their mean 5.5, and 5 under the alternate predicate. At 2 both branches yield 4. The decision still has two distinct programs even where their outputs coincide.

## Why keep the decision?

Ray Brassier's [Axiomatic Heresy](https://www.radicalphilosophy.com/article/axiomatic-heresy) treats philosophical decision as material for a different practice of thought. This experiment takes a programming cue from that move. A decision packages a distinction and the two operations it orders. A reader can suspend the original purpose, retain the operations and derive a new observable. For example, nothing in the original predicate asks for the distance between the answers.

Unilateral duality inspires the rule that a reading may depend on its material without acquiring authority to rewrite it. The implementation models that limited property with lane snapshots. It makes no claim that a stored value represents Laruelle's Real.

## Words

Arguments appear left to right before each word. Use a quoted global name such as `{shape}` for a mixture. Each predicate consumes an input and sets the yes flag. Each numeric branch takes one value and returns one. The library relies on that convention.

| Form | Result and execution |
| --- | --- |
| `p t f name mix` | Store three quotations in order. Replaces the named list without running them. |
| `name non` | Return the predicate and both quotations, unopened. |
| `name other clone` | Copy the three quotations to an independent list. Names in quotations still resolve at execution time. |
| `x name decide` | Test a copy of x, then run only the selected branch on x. |
| `x name residue` | Test a copy of x, then run only the rejected branch on x. |
| `x name p heresy` | Use p instead of the stored predicate for this invocation. |
| `x q unilateral` | Return x and q(x) from separate lanes. |
| `x name dualize` | Skip the predicate. Run both branches from the same input in separate lanes and return t(x), f(x) in declaration order. |
| `x name q according` | Dualize, then run q on the pair. |
| `x name difference` | Return t(x) minus f(x). |
| `x name discrepancy` | Return the absolute difference. |
| `x name coincide` | Return 1 for numeric equality at x, otherwise 0. |

A mixture is an ordinary three-entry s list. Reserve its name. Reading a missing or incorrectly sized list triggers the `:invalid-mixture@` stack error. The library does not validate quotation contents or enforce purity. Treat quotation text as executable code.

### What the lanes isolate

```s
std/mixture.s.
9 origin#
3 {0 ( 99 origin# ) 2 mul} unilateral origin~ >
```

The output is `3 6 9`. The second lane temporarily sets origin to 99. The caller still sees 9. A fork replaces the previous join, so collect any results you need before invoking a word that forks.

Use pure quotations for paired readings. External effects such as output and file writes remain visible. Both arms of a dualization run and either can fail. The predicate and chosen branch of `decide`, `residue` or `heresy` run in the ordinary caller environment. The reducer supplied to `according` also runs outside the fork. Calling `decide` followed by `residue` evaluates the predicate twice.

## A waveform made from disagreement

[mixture-wave.s](examples/mixture-wave.s) takes eight phases through a triangle and a square wave. The original predicate switches from one generator to the other halfway through the cycle. The second signal comes from their absolute difference at every phase, independent of that switching rule.

| Phase | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Selected | 2 | 1 | 0 | −1 | −2 | −2 | 2 | 2 |
| Discrepancy | 0 | 1 | 2 | 1 | 0 | 1 | 2 | 1 |

Run the examples and checks from the repository root.

```sh
cargo run --locked -p s3-cli --bin s3 -- run examples/mixture.s
cargo run --locked -p s3-cli --bin s3 -- run examples/mixture-wave.s
cargo test --locked -p s3-core --test mixture
node studio/web/test/mixture.mjs
```
