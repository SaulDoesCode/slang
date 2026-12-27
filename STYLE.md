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
