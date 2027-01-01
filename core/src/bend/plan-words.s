{ {invalid state layout} > 2 <-- } badLayout$
{ 32768 stopBit# 256 byteValues#
  48 49 50 51 52 53 54 55 56 57 97 98 99 100 101 102 digits l } wordSettings$

{Cache four hex digits per state. The low octet comes first.
 The high nibble includes the stop bit.} //
{ 0 ones# sixteens; } carryLow$
{ 0 sixteens# highOnes; } carryHigh$
{ 0 highOnes# highSixteens; } carryTop$
{ remainingSteps~ 0 eq <-? //
  ones; ones~ 16 eq carryLow.? //
  sixteens~ 16 eq carryHigh.? //
  highOnes~ 16 eq carryTop.? //
  remainingSteps~ dec remainingSteps# advanceWord.. } advanceWord$
{ 0 ones# 0 sixteens# 0 highOnes# 0 highSixteens# } resetWord$
{ rowIndex~ walkStates~ eq <-? //
  stops rowIndex~ :stop [l]
  :stop~ 0 lt badLayout.? //
  :stop~ 1 gt badLayout.? //
  :stop~ 8 mul highSixteens~ add :upper#
  digits sixteens~ :a [l] :a~ lowHead l
  digits ones~ :b [l] :b~ lowTail l
  digits :upper~ :c [l] :c~ highHead l
  digits highOnes~ :d [l] :d~ highTail l
  stateStep~ remainingSteps# advanceWord.
  rowIndex; cacheWords.. } cacheWords$

{ resetWord. 0 rowIndex# cacheWords. } prepareWords$
{ 32 output l
  lowHead wordIndex~ :a [l] :a~ output l
  lowTail wordIndex~ :b [l] :b~ output l
  highHead wordIndex~ :c [l] :c~ output l
  highTail wordIndex~ :d [l] :d~ output l } appendWord$
{ output byte_stdout output l- } flushRows$
