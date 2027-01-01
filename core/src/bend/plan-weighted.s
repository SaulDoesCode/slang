{Reuse the linker's signed little-endian writer, including for
 the minimum integer. Translate each output byte with two lookups.} //
{ byteIndex~ byteValues~ eq <-? //
  digits sixteens~ :head [l] :head~ byteHead l
  digits ones~ :tail [l] :tail~ byteTail l
  1 remainingSteps# advanceWord.
  byteIndex; cacheBytes.. } cacheBytes$
{ splitHalf.
  byteHead halfLow~ :first [l]  :first~ output l
  byteTail halfLow~ :second [l] :second~ output l
  byteHead halfHigh~ :third [l] :third~ output l
  byteTail halfHigh~ :last [l]  :last~ output l } writeHexHalf$
{ splitWord. lowerHalf~ halfValue# writeHexHalf.
  upperHalf~ halfValue# writeHexHalf. } writeSigned$
{ rowIndex~ walkStates~ eq <-? //
  10 32 output l
  lefts rowIndex~ value [l] writeSigned.
  rights rowIndex~ value [l] writeSigned.
  output :used #l :used~ 65536 ge flushRows.? //
  rowIndex; writePairs.. } writePairs$

mode <_ {~mode~} {weighted} = badLayout.! //
readLayout.
leftLine <_ {~leftLine~} lefts /l lefts leftCount #l
leftCount~ walkStates~ eq badLayout.! //
rightLine <_ {~rightLine~} rights /l rights rightCount #l
rightCount~ walkStates~ eq badLayout.! //

prepareWords. resetWord. 0 byteIndex# cacheBytes.
publishLayout. 0 rowIndex# writePairs. flushRows.
