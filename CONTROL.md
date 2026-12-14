# Decisions on the line and proxy accessors

A comparison can leave its answer on the line, where it can be stored, passed through a script or consumed immediately. This gives each pending decision its own lifetime. Ordinary comparisons still update `ow` and the existing `?` and `!` suffixes still read it.

## A decision that survives another comparison

```
12 10 {>>} check high#
0 1 ==
high~ {{bright}} {{dim}} guard >
{still false} >! //
```

This prints `bright` and `still false`. The second comparison overwrites `ow`. The decision stored in `high` remains true.

| Form | Behavior |
| --- | --- |
| `a b {op} check` | Replace the last three values with 1 or 0. Keep the rest of the line |
| `flag {yes} {no} guard` | Pop three values. Run one quotation on the remaining line. Numeric zero selects the second quotation |
| `value key {body} … {default} match` | Consume the whole line. Choose the first equal key, otherwise the required default. Run the chosen quotation on an empty line |
| `{read} {write} name proxy` | Consume exactly three values. Define the scripts `name.get` and `name.set` together |

These four words bypass `><` replacements. Put a newly reserved word in braces to use it as data. Existing code that defined a replacement with one of these four names needs a different spelling. There is no second global flag to save on entry or restore on return.

Use `{=}` and `{!=}` for ordinary value equality and inequality. Use `{==}`, `{<<}`, `{>>}`, `{<<=}` and `{>>=}` for numeric comparisons. Operators are quoted so they reach `check` as values. The flag-dependent operators `&` and `;` are excluded. A guard uses ordinary numeric conversion, so nonnumeric text converts to zero.

Selection leaves `ow` alone. The chosen body can change it normally. A failed or successful comparison inside that body cannot cause a second arm to run. The quotations are regular s values, so interpolation used to construct them occurs before selection. Use a bare lookup inside the quotation when a read should happen only after selection.

## Match

```
{soft blue}
  {red}       {255 1 1}
  {soft blue} {90 150 240}
  {1 1 1}
match >
```

This prints `90 150 240`. Keys can contain spaces. Matching uses the same value equality as `{=} check`, so `05` does not match `5`. Duplicate keys choose the first body. Use `{}` for an intentional empty default. A missing default, a missing pair or an incomplete pair fails on arity. Old whitespace tables still work through `?)`.

## Proxy accessors

```
{raw| 2 * =~} {2 / =~ raw#} level proxy
12 level.set..
level.get.. >
```

The setter stores 6 in `raw`. The getter returns 12. As with script definitions, `|` becomes `~` when the body is installed. The two dots pass the line through, including a single numeric argument that a one-dot call would interpret as a repeat count.

Both accessors are ordinary named scripts. A setter may validate, transform, forward or reject a write. A getter may compute from several names. Use a separate backing name to avoid a recursive accessor. Lane writes follow normal lane isolation. Rebinding the same proxy replaces both scripts. A single accessor can also be defined directly with `level.get$` or `level.set$`. Direct reads and writes of `raw` remain ordinary operations. No global read or write hook runs on unrelated names.

## Compilation and checks

The machine evaluates only the selected quotation and uses its existing evaluation cache. The partial evaluator folds known decisions, joins dynamic branches and reuses the original boolean for an immediately consumed check. A dynamic match may expand up to 64 unresolved tests. Dynamic operator names, unknown bodies or incompatible branch exits can require machine fallback. Use [strict compilation](BACKENDS.md) when that matters.

```sh
target/release/s3 run examples/control.s
target/release/s3 native --strict --report tools/llvm/control-match.s -o target/control-match
target/control-match loud
target/release/s3 llvm --strict --report tools/llvm/control.s -o target/control.ll
```

[The numeric lane](tools/llvm/control.s) writes a proxy, doubles its backing value on read and caps the output at 100. On Linux x86-64 with llvmlite 0.50.0, its optimized kernel object matched the following direct version byte for byte. GNU size reported 310 bytes of text for each. This comparison covers a single kernel and excludes the host.

```
{n~ xs l} fill$ 101 fill &&&
⟪xs…⟫ 2 * =~ y# y~ 100 << y~? 100! ⨝ ys into
ys o l/ {~o~} >
```

See the [shared corpus](core/tests/cases/control.s) for nesting, protected spellings and lane isolation, and [Rust tests](core/tests/control.rs) for malformed forms and emitted instructions.
