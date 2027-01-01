{Reuse the linker's signed little-endian writer, including for
 the minimum integer. Translate each output byte with two lookups.} //
{ byteIndex~ byteValues~ eq <-? //
  digits sixteens~ :head [l] :head~ byteHead l
  digits ones~ :tail [l] :tail~ byteTail l
  1 remainingSteps# advanceWord.
  byteIndex; cacheBytes.. } cacheBytes$
{ byteIndex~ 8 eq <-? //
  image byteIndex~ :octet [l]
  byteHead :octet~ :head [l] :head~ output l
  byteTail :octet~ :tail [l] :tail~ output l
  byteIndex; writePair.. } writePair$
{ rowIndex~ walkStates~ eq <-? //
  image l-
  lefts rowIndex~ value [l] dword.
  rights rowIndex~ value [l] dword.
  10 32 output l 0 byteIndex# writePair.
  output :used #l :used~ 65536 ge flushRows.? //
  rowIndex; writePairs.. } writePairs$

mode <_ {~mode~} {weighted} = badLayout.! //
readLayout.
leftLine <_ {~leftLine~} lefts /l lefts leftCount #l
leftCount~ walkStates~ eq badLayout.! //
rightLine <_ {~rightLine~} rights /l rights rightCount #l
rightCount~ walkStates~ eq badLayout.! //

prepareWords. preparePowers. resetWord. 0 byteIndex# cacheBytes.
publishLayout. 0 rowIndex# writePairs. flushRows.
