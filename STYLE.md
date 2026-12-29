# Writing Slang

Start with [the original state table](https://github.com/SaulDoesCode/slang/blob/21071ff/examples/blodra.s) and [lane examples](https://github.com/SaulDoesCode/slang/blob/21071ff/examples/lanes.s). The table lines up four transitions with the state they describe. The lane examples show input, calculation and destination on one line. The [first math library](https://github.com/SaulDoesCode/slang/blob/1226edc/core/std/math.s) builds rounding and clamping from smaller words. Keep those patterns when adding a library.

## Make the right edge useful

Put operands first and the operation or destination last. Align adjacent definitions when they form a table. Leave space between stages. Use a short comment to explain the shape of a record or the reason for a check.

```slang
{10 8 add}             'gzip.overhead' ><   {header plus CRC and length} //
{16 1024 mul 1024 mul} 'bytecapacity' ><
```

Give a limit one name at the point where its units are known. Derive the remaining space from the field sizes. Keep literal signatures and wire bytes next to a description of their layout.

## Name the operation

A backslash forces a built-in instruction even when the ordinary spelling has a replacement. Bind the instruction once with the existing replacement mechanism. For example, core provides these names.

```slang
{\(} 'frame'    ><
{\)} 'endframe' ><
```

Use `2 frame … endframe` to work on the last two values and preserve the rest. Use `{text}` for data. Keep raw operations in a small binding layer when a collision really matters. Use the existing arithmetic, comparison and list vocabulary before defining another spelling.

## Give values a lifetime

Use `:source`, `:body` or `:checksum` for values private to one call. A quotation evaluated by `if` or `when` runs in another frame. Pass its operands on the line. Use a qualified name such as `gzip.assemble` for a helper and keep shared state explicit when a loop needs it. A leading underscore alone provides no privacy.

```slang
{2 frame :body@ gzip.trailer :trailer@ gzip.header :header@
    {~:header~~:body~~:trailer~} yes
 endframe} 'gzip.assemble' ><
```

Use interpolated text for filenames and payloads. A bare lookup can execute a word. Check the result flag before consuming a fallible operation. Preserve the first diagnostic and test a sentinel below the arguments on success and failure.

## Check the implementation boundary

Trace a public word to the operation doing the work. Record which parts run in Slang and which require a host primitive. Reuse `crc32` and the existing byte operations. Keep format policy in Slang. Test behavior through the CLI and compare compiled output with the interpreter. Report milliseconds with the workload, build mode and timing boundary. For LLVM comparisons, use equivalent inputs and check the output before timing.

### Declaring private names

A plain script can start with one list of private bindings. The declaration below gives each call its own number and helper script. A caller with a `count` or `label` keeps its original binding.

```slang
{ ⟨count label⟩private
  4 count#
  { {inner} > } label$
  count~ 4 == count;? //
  label.
  {count ~count~} > } inner$
```

Use this form for several local names. A single `:count` still works. The two spellings address the same call-frame slot. Declarations apply to suffix operations, conditional forms and interpolation. Bare data, literal text and independently called script bodies retain their original meaning. Use explicit `:name` when passing a local list name as data. Put the declaration before comments or other instructions. A body with lane marks can call a separately declared plain script.

See [the nested example](examples/private.s) and [the three execution modes](tools/check_private.py). These are frame locals. See the module pattern below for sharing private helpers.

For an indexed read or a length, put the colon on the destination. A bare list name is still data. A missed read keeps the destination's previous value.

```slang
{1 frame :index@
    0 :sample#
    samples :index~ :sample [l]
    :sample~
 endframe} 'sampleAt' ><
```

Use [a pipeline](examples/signal-window.s) when the operations apply to a whole line. Give the callback a word name if it explains the calculation, as in `samples spill {magnitude floorLevel~ gt} filter {square} map sum >`.

### Passing numbers to a script or word

Declare the frame size before binding its arguments. Pop from right to left. Use a separate numeric binding for a value you plan to update. A value popped with `@` keeps lookup precedence over a later `#` with the same spelling.

```slang
std/core.s.
{ 1 frame :value@ :value~ 3 * =~ endframe } 'triple' ><
{ 2 frame :right@ :left@ :left~ :right~ - =~ endframe } difference$
9 4 difference. triple >
```

This prints 15. With a single argument, use two dots to pass it to a script. A single dot treats it as a repeat count. A named word such as `triple` takes its arguments directly. See [the nested example](examples/frames.s) and [the direct compiler's current limits](BACKENDS.md#numeric-calls-in-slangc).

Leave the results in the order the caller will consume them. This word returns two neighboring numbers. The caller adds them while keeping the earlier 10 on the line, then subtracts the sum from 10.

```slang
std/core.s.
{ 1 frame :value@ :value~ dup inc endframe } 'neighbors' ><
10 3 neighbors add sub >
```

This prints 3. The [two-product example](examples/core-arithmetic.s) uses the same convention to keep one intermediate result live while computing the next.

### Returning values across a choice

Keep both result lines the same shape. In [the ordered pair example](examples/ordered-pair.s) the comparison consumes two numbers. The next line supplies both values again. A true comparison swaps them. A false one leaves them in order.

```slang
std/core.s.
{ 2 frame :right@ :left@
    :left~ :right~ gt
    :left~ :right~ swap?
  endframe } 'ordered' ><

9 4 ordered >
```

This prints 4 and 9. In `drop? nip!` the second guard reads the current condition. A nested comparison can change it. Use a single guarded word when the other path already has the desired values.

Use a quotation when an arm contains several steps. Pass the value on the line. A comparison consumes the two numbers above it. Each quotation has its own private bindings.

```slang
std/core.s.
{dup 0 lt {neg} when}                 'magnitude' ><
{dup 10 lt {inc} {2 mul} if}          'step' ><

-12 magnitude step >
```

The result is 24. [The complete example](examples/quoted-branches.s) also uses `unless`. For an early return, put the result below the comparison. The line clear after `<-?` runs only on the continuing path.

```slang
std/core.s.
{ 1 frame :value@
    0 :value~ 0 lt <-? //
    :value~ dup mul
  endframe } 'positiveSquare' ><
```

### Sharing a private helper between exports

[The table module](examples/private-module.s) exports `table.heading.` and `table.rule.` with ordinary script definitions. The file starts by making its shared prelude local. Both exports interpolate that prelude when the module loads. Each call then binds a fresh private `border` script. Only interpolate trusted source you wrote.

```slang
⟨layout⟩private
{ ⟨border⟩private
  { {----------} > } border$ } layout@

{~layout~
  border.
  {Name   Qty} >
  border. } table.heading$

{~layout~
  border.. } table.rule$
```

A caller's own `layout` and `border` survive both calls. A private helper in final position resolves before the caller's locals are cleared. This convention uses the existing script definitions as exports. It copies the prelude into each body and provides no shared mutable module state, import filter or compile-time export list.

### Selecting exports from another file

[The scoped example](examples/scoped.s) imports [a table](examples/table.s) for one quotation. The caller already defines `rule`. The first import leaves it alone, the second shadows it, and the last line calls the original again.

```slang
std/modules.s.
{ {outer rule} > } rule$

{table.s} {heading}      { heading. rule. } using
{table.s} {rule heading} { rule. heading. } using
rule.
```

Declare the export names followed by a quotation and `module`. The import captures the quotation once. Listing the exports leaves its body untouched. Each selected call receives its name on top of the arguments in a fresh frame. Both operations below share a private helper.

```slang
{heading rule}
{ ⟨action border⟩private
  action@
  0 frame
    { {----------} > } border$
    {~action~} {heading} same
    border.?
    {Name   Qty} >? //
    border.
  endframe
} module
```

[The library](core/std/modules.s) checks the public list and selection before running the quotation. Unknown exports, duplicate names and empty lists leave a diagnostic with false status. A successful call leaves the body's results and status. Names use ASCII letters, digits, underscores, periods and hyphens subject to the private declaration rules. Paths also allow slashes. Use trusted Slang files and quotations. Keep the file declarative. Any code outside the quotation still runs on import. The earlier `exports <-!` protocol is supported for files that use it.

Only the selected forwarding scripts are local to the quotation. The selected bindings capture the declared body. A separate nested quotation needs its own import. The CLI interpreter and Studio use a reader. With literal paths and selections, the compiler can resolve the same imports during the build. The standalone program can then run without the module source. Strict native retains its normal source checks at startup. Dynamic imports require source evaluation and cannot run in a freestanding executable. Run `python3 tools/check_modules.py` and `node studio/web/test/library.mjs` to check these modes.

### Checking a literal import graph

From the program's working directory, run `s3 run /path/to/slang/tools/check-imports.s table.s`. The [Slang checker](tools/check-imports.s) uses the compiler's token scanner and the library's selection rules. Give it a declarative module with exactly two brace quotations followed by `module`. It follows literal `using` clauses in the implementation and in nested import bodies. It checks every selection, even when two paths lead to the same declaration. No imported statements run during inspection.

Use paths relative to the working directory. The checker normalizes slash paths lexically. It does not infer dependencies inside arbitrary quotations, generated code or dynamic calls. Keep using the normal runtime for legacy files. The checker is an explicit tool and leaves the runtime's file lookup behavior intact.

For a direct [slangc build](BACKENDS.md#scoped-scripts-and-literal-imports), use relative `.s` paths beneath the working directory. Keep each module to its two literal quotations and the word `module`. The checker and compiler share the declaration reader. The compiler also resolves selected calls and checks whether their bodies can run in the freestanding profile. See [the caller](examples/scoped.s) and [its module](examples/table.s).

The [freestanding checker](BACKENDS.md#freestanding-import-checks) accepts the entry path on stdin. Use `printf 'examples/table.s\n' | target/front/check-imports` from the repository root after building it.
