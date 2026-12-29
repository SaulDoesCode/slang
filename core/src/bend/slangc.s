{Validate raw UTF-8 before reading operands. Constrain the first
 continuation to exclude overlong forms, surrogates and values
 beyond the last Unicode scalar.} //
{ 128 continuationLow# 191 continuationHigh# } ordinaryContinuation$
{ inputByte~ continuationLow~ << invalid.? //
  inputByte~ continuationHigh~ >> invalid.? //
  remaining~ 1 - =~ remaining# ordinaryContinuation. } continuation$
{ 160 continuationLow# } shortestThree$
{ 159 continuationHigh# } beforeSurrogates$
{ 144 continuationLow# } shortestFour$
{ 143 continuationHigh# } lastScalar$
{ inputByte~ 128 << <-? //
  inputByte~ 194 << invalid.? //
  1 remaining# inputByte~ 224 << <-? //
  2 remaining#
  inputByte~ 224 == shortestThree.? //
  inputByte~ 237 == beforeSurrogates.? //
  inputByte~ 240 << <-? //
  3 remaining#
  inputByte~ 240 == shortestFour.? //
  inputByte~ 244 == lastScalar.? //
  inputByte~ 244 >> invalid.? // } leadingByte$
{ offsetInSource~ sourceLength~ == <-? //
  chars offsetInSource~ inputByte [l]
  remaining~ pendingBytes#
  pendingBytes~ 0 == leadingByte.? //
  pendingBytes~ 0 == continuation.! //
  offsetInSource; validateSource.. } validateSource$

{The installer appends the shared command and reserved word tables
 after the source, in the same format as the diagnostic reader.} //
{ mapCommands. readProgram. compileImage.
  0 writerIndex# checkWriters. finishImage. image byte_stdout } assemble$
constants. prepareOperands.
chars byte_stdin chars sourceLength #l
ordinaryContinuation. 0 remaining# 0 offsetInSource# validateSource.
remaining~ 0 == invalid.! //
