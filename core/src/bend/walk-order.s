{Byte classes and stable parent order for both walk compilers.
 fileBytes contains 256 presence bits at orderFlags and one parent
 per state at parentStart. Append the classes, reverse links and
 breadth-first queue in that order. The caller owns the rows.} //
{ {invalid fallback graph} > 2 <-- } badOrder$
{ 1 walkStride# } reserveDefault$
{ orderByte~ 256 == <-? //
  orderFlags~ orderByte~ + =~ orderAt#
  fileBytes orderAt~ orderBit [l]
  orderBit~ 0 == reserveDefault.? //
  orderByte; findGap.. } findGap$
{ 0 fileBytes l } defaultColumn$
{ walkStride~ fileBytes l walkStride; } assignColumn$
{ orderByte~ 256 == <-? //
  orderFlags~ orderByte~ + =~ orderAt#
  fileBytes orderAt~ orderBit [l]
  orderBit~ 0 == defaultColumn.? //
  orderBit~ 0 == assignColumn.! //
  orderByte; assignColumns.. } assignColumns$

{Use zero as the end of a sibling chain. Root cannot be a child.
 Prepending children visits siblings in descending state order.} //
{ orderState~ walkStates~ == <-? //
  0 fileBytes l orderState; reserveHeads.. } reserveHeads$
{ orderState~ walkStates~ == <-? //
  parentStart~ orderState~ + =~ orderAt#
  fileBytes orderAt~ orderParent [l]
  orderParent~ 0 << badOrder.? //
  orderParent~ walkStates~ >>= badOrder.? //
  orderHeads~ orderParent~ + =~ orderAt#
  fileBytes orderAt~ orderHead [l] orderHead~ fileBytes l
  orderState~ fileBytes orderAt~ l=
  orderState; linkChildren.. } linkChildren$
{ orderChild~ 0 == <-? //
  orderChild~ fileBytes l
  orderNext~ orderChild~ + =~ orderAt#
  fileBytes orderAt~ orderSibling [l] orderSibling~ orderChild#
  enqueueChildren.. } enqueueChildren$
{ orderState~ walkStates~ == <-? //
  queueStart~ orderState~ + =~ orderAt#
  fileBytes orderEnd #l orderAt~ orderEnd~ >>= badOrder.? //
  fileBytes orderAt~ orderNode [l]
  orderHeads~ orderNode~ + =~ orderAt#
  fileBytes orderAt~ orderFirst [l] orderFirst~ orderChild# enqueueChildren.
  orderState; visitParents.. } visitParents$

{ walkStates~ 1 << badOrder.? //
  walkStates~ 32768 >> badOrder.? //
  fileBytes parentStart~ orderRoot [l] orderRoot~ 0 == badOrder.! //
  0 walkStride# 0 orderByte# findGap.
  fileBytes columnStart #l 0 orderByte# assignColumns.
  walkStride~ walkStates~ * =~ orderCells# orderCells~ 524288 >> badOrder.? //
  fileBytes orderHeads #l 0 orderState# reserveHeads.
  fileBytes orderNext #l 0 fileBytes l 1 orderState# linkChildren.
  fileBytes queueStart #l 0 fileBytes l 0 orderState# visitParents. } orderWalk$
