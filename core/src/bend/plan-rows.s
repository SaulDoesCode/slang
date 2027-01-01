{Read sparse rows from the stage protocol. Each row begins with
 its edge count. Keep missing cells distinct from a target of zero.
 Output starts only after the entire graph has passed validation.} //

{ flagAt~ 256 eq <-? //
  fileBytes flagAt~ :flag [l]
  :flag~ 0 lt badOrder.? //
  :flag~ 1 gt badOrder.? //
  flagAt; checkAlphabet.. } checkAlphabet$
{ rowIndex~ walkStates~ eq <-? //
  parents rowIndex~ :parent [l] :parent~ fileBytes l
  rowIndex; copyParents.. } copyParents$
{ alphabet <_ {~alphabet~} fileBytes /l fileBytes :length #l
  :length~ 256 eq badOrder.! //
  0 orderFlags# 0 flagAt# checkAlphabet.
  links <_ {~links~} parents /l parents walkStates #l
  walkStates~ 32768 gt badOrder.? //
  256 parentStart# 0 rowIndex# copyParents. orderWalk.
  mask <_ {~mask~} stops /l stops :size #l
  :size~ walkStates~ eq badOrder.! // } readHeader$

{ cellIndex~ orderCells~ eq <-? //
  cellIndex~ walkStride~ lt {0} {-1} if :default#
  :default~ targets l cellIndex; emptyTable.. } emptyTable$
{Apply edges in reverse so the first duplicate wins.} //
{ fieldAt~ 1 eq <-? //
  fieldAt~ dec fieldAt# fields fieldAt~ :dest [l]
  fieldAt~ dec fieldAt# fields fieldAt~ :byte [l]
  :byte~ 0 lt badOrder.? //
  :byte~ 256 ge badOrder.? //
  fileBytes :byte~ :present [l] :present~ 1 eq badOrder.! //
  :dest~ 0 lt badOrder.? //
  :dest~ walkStates~ ge badOrder.? //
  columnStart~ :byte~ add :key# fileBytes :key~ :column [l]
  rowStart~ :column~ add :at# :dest~ targets :at~ l=
  readEdges.. } readEdges$
{ rowIndex~ walkStates~ eq <-? //
  line <_ {~line~} fields /l fields rowLength #l
  rowLength~ 0 eq badOrder.? //
  fields 0 :degree [l]
  :degree~ 0 lt badOrder.? //
  :degree~ 256 gt badOrder.? //
  :degree~ 2 mul inc rowLength~ eq badOrder.! //
  rowIndex~ walkStride~ mul rowStart# rowLength~ fieldAt# readEdges.
  rowIndex; readRows.. } readRows$

{ parentStartAt~ column~ add :from# targets :from~ :dest [l]
  :dest~ targets cellIndex~ l= } inheritCell$
{ column~ walkStride~ eq <-? //
  rowStart~ column~ add cellIndex# targets cellIndex~ :current [l]
  :current~ 0 lt inheritCell.? //
  column; resolveColumns.. } resolveColumns$
{ visit~ walkStates~ eq <-? //
  queueStart~ visit~ add :at# fileBytes :at~ :state [l]
  parents :state~ :parent [l]
  :state~ walkStride~ mul rowStart#
  :parent~ walkStride~ mul parentStartAt#
  0 column# resolveColumns.
  visit; resolveRows.. } resolveRows$

{Cache four hex digits per state. The low octet comes first.
 The high nibble includes the stop bit.} //
{ 0 ones# sixteens; } carryLow$
{ 0 sixteens# highOnes; } carryHigh$
{ 0 highOnes# highSixteens; } carryTop$
{ rowIndex~ walkStates~ eq <-? //
  stops rowIndex~ :stop [l]
  :stop~ 0 lt badOrder.? //
  :stop~ 1 gt badOrder.? //
  :stop~ 8 mul highSixteens~ add :upper#
  digits sixteens~ :a [l] :a~ lowHead l
  digits ones~ :b [l] :b~ lowTail l
  digits :upper~ :c [l] :c~ highHead l
  digits highOnes~ :d [l] :d~ highTail l
  ones; ones~ 16 eq carryLow.? //
  sixteens~ 16 eq carryHigh.? //
  highOnes~ 16 eq carryTop.? //
  rowIndex; cacheWords.. } cacheWords$

{ flagAt~ 256 eq <-? //
  columnStart~ flagAt~ add :at# fileBytes :at~ :class [l] :class~ >
  flagAt; writeClasses.. } writeClasses$
{ visit~ walkStates~ eq <-? //
  queueStart~ visit~ add :at# fileBytes :at~ :state [l] :state~ >
  visit; writeOrder.. } writeOrder$
{ column~ walkStride~ eq <-? //
  targets cellIndex~ :dest [l]
  32 output l
  lowHead :dest~ :a [l] :a~ output l
  lowTail :dest~ :b [l] :b~ output l
  highHead :dest~ :c [l] :c~ output l
  highTail :dest~ :d [l] :d~ output l
  column; cellIndex; writeCells.. } writeCells$
{ output byte_stdout output l- } flushRows$
{ rowIndex~ walkStates~ eq <-? //
  10 output l 0 column# writeCells.
  output :size #l :size~ 65536 ge flushRows.? //
  rowIndex; writeRows.. } writeRows$

readHeader.
0 cellIndex# emptyTable. 0 rowIndex# readRows.
1 visit# resolveRows.
48 49 50 51 52 53 54 55 56 57 97 98 99 100 101 102 digits l
0 ones# 0 sixteens# 0 highOnes# 0 highSixteens# 0 rowIndex# cacheWords.
0 flagAt# writeClasses. walkStride~ > 0 visit# writeOrder.
0 cellIndex# 0 rowIndex# writeRows. flushRows.
