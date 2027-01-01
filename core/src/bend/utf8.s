{Validate raw UTF-8 before reading operands. Constrain the first
 continuation to exclude overlong forms, surrogates and values
 beyond the last Unicode scalar.} //
{ 128 continuationLow# 191 continuationHigh# } ordinaryContinuation$
{ inputByte~ continuationLow~ lt invalid.? //
  inputByte~ continuationHigh~ gt invalid.? //
  remaining~ dec remaining# ordinaryContinuation. } continuation$
{ 160 continuationLow# } shortestThree$
{ 159 continuationHigh# } beforeSurrogates$
{ 144 continuationLow# } shortestFour$
{ 143 continuationHigh# } lastScalar$
{ inputByte~ 128 lt <-? //
  inputByte~ 194 lt invalid.? //
  1 remaining# inputByte~ 224 lt <-? //
  2 remaining#
  inputByte~ 224 eq shortestThree.? //
  inputByte~ 237 eq beforeSurrogates.? //
  inputByte~ 240 lt <-? //
  3 remaining#
  inputByte~ 240 eq shortestFour.? //
  inputByte~ 244 eq lastScalar.? //
  inputByte~ 244 gt invalid.? // } leadingByte$
{ 1 hasReplacements# } noteReplacement$
{ offsetInSource~ sourceLength~ eq <-? //
  chars offsetInSource~ inputByte [l]
  inputByte~ grave~ eq noteReplacement.? //
  remaining~ pendingBytes#
  pendingBytes~ 0 eq leadingByte.? //
  pendingBytes~ 0 eq continuation.! //
  offsetInSource; validateSource.. } validateSource$
