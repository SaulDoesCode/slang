{Read the walk protocol. The two signed weight columns determine the
 number of states. Successor rows may end with a trailing space.} //
{ {invalid fallback graph} > 2 <-- } invalid$
{ column~ width~ == <-? //
  targets column~ target [l]
  target~ 0 << invalid.? //
  target~ states~ >>= invalid.? //
  target~ edges l
  column; readedges.. } readedges$
{ state~ states~ == <-? //
  row <_ {~row~} targets /l
  targets size #l
  size~ width~ == invalid.! //
  -1 heads l -1 older l 0 labels l 0 prior l
  0 column# readedges.
  state; readstates.. } readstates$

{The previous label stays separate from the projected edges. This leaves
 room for a full 256-column table. On the last pass use raw indices.} //
{ cursor~ liveCells~ == <-? //
  edges cursor~ destination [l]
  destination~ projected l
  cursor; copyedges.. } copyedges$
{ cursor~ liveCells~ == <-? //
  edges cursor~ destination [l]
  labels destination~ label [l]
  label~ projected l
  cursor; project.. } project$
{ state~ states~ == <-? //
  labels state~ label [l]
  label~ prior state~ l=
  -1 heads state~ l=
  state; snapshot.. } snapshot$

{Reduce signed weights before multiplication. Every hash collision
 reaches the full equality check. Only representatives enter the chain.
 Each projected ID is smaller than the state count. The weighted sum
 is bounded by width times the cell count, at most 256 times 524288.
 Take one remainder per row after adding the prior class contribution.} //
{ column~ width~ == <-? //
  start~ column~ + =~ cursor#
  projected cursor~ part [l]
  column~ 1 + =~ factor#
  factor~ part~ * =~ term#
  mixed~ term~ + =~ mixed#
  column; hashrow.. } hashrow$
{ initial~ 0 == <-? //
  lefts probe~ otherleft [l]
  rights probe~ otherright [l]
  left~ otherleft~ == <-! //
  right~ otherright~ == <-! //
  1 matched# } equalweights$
{ column~ width~ == <-? //
  start~ column~ + =~ cursor#
  offset~ column~ + =~ other#
  projected cursor~ part [l]
  projected other~ counterpart [l]
  part~ counterpart~ == <-! //
  column; compare.. } compare$
{ prior probe~ otherlabel [l]
  label~ otherlabel~ == <-! //
  probe~ width~ * =~ offset#
  0 column# compare.
  column~ width~ == <-! //
  1 matched# } equalrows$
{ probe~ 0 << <-? //
  0 matched#
  initial~ 1 == equalweights.? //
  initial~ 0 == equalrows.? //
  matched~ 1 == <-? //
  older probe~ previous [l]
  previous~ probe#
  lookup.. } lookup$
{ lefts state~ left [l] rights state~ right [l]
  left~ states~ % =~ first#
  right~ states~ % =~ second#
  first~ 257 * =~ mixed#
  mixed~ second~ + =~ mixed#
  mixed~ states~ % =~ bucket# } weightkey$
{ prior state~ label [l]
  label~ 257 * =~ mixed#
  state~ width~ * =~ start#
  0 column# hashrow.
  mixed~ states~ % =~ bucket# } rowkey$
{ head~ older state~ l=
  state~ heads bucket~ l=
  groups~ labels state~ l=
  groups; } insert$
{ labels probe~ found [l]
  found~ labels state~ l= } reuse$
{ state~ states~ == <-? //
  initial~ 1 == weightkey.? //
  initial~ 0 == rowkey.? //
  heads bucket~ head [l]
  head~ probe# lookup.
  probe~ 0 << insert.? //
  probe~ 0 >>= reuse.? //
  state; classify.. } classify$
{ 0 state# snapshot.
  0 groups# 0 state# classify. } partition$
{ projected l- 0 cursor# copyedges. partition. } exact$
{When every state has the same target in two consecutive columns,
 the second column adds no information to any later partition.
 Compare actual targets, including the last state. A projected label
 alone can still split. Keep the original cell count for the budget.} //
{ check~ cells~ >>= <-? //
  check~ 1 - =~ neighbor#
  edges check~ rightTarget [l]
  edges neighbor~ leftTarget [l]
  rightTarget~ leftTarget~ == <-! //
  check~ width~ + =~ check#
  sameColumn.. } sameColumn$
{ column~ retained l kept; } keep$
{ column~ width~ == <-? //
  column~ check# sameColumn.
  check~ cells~ << keep.? //
  column; columns.. } columns$
{ column~ kept~ == <-? //
  retained column~ original [l]
  base~ original~ + =~ source#
  edges source~ nextTarget [l]
  nextTarget~ edges liveCells~ l=
  liveCells; column; moveRow.. } moveRow$
{ base~ cells~ == <-? //
  0 column# moveRow.
  base~ width~ + =~ base# compact.. } compact$
{ considered~ 1 == <-? //
  1 considered#
  width~ 1 == <-? //
  {Amortize the comparison and copy over at least four possible passes.} //
  cells~ 4 * =~ minimum#
  budget~ minimum~ << <-? //
  0 retained l 1 kept# 1 column# columns.
  kept~ width~ == <-? //
  0 liveCells# 0 base# compact.
  kept~ width# } prune$

{ groups~ 1 == <-? //
  groups~ states~ == <-? //
  groups~ before#
  projected l- 0 cursor# project. partition.
  groups~ before~ == <-? //
  budget~ cells~ - =~ budget#
  budget~ cells~ << exact.? //
  budget~ cells~ << <-? //
  prune. refine.. } refine$
{ state~ states~ == <-? //
  labels state~ label [l] label~ >
  state; report.. } report$

protocol <_ {~protocol~} {refine} = invalid.! //
inputWidth <_ inputWidth~ width#
width~ 1 << invalid.? //
width~ 256 >> invalid.? //
leftline <_ {~leftline~} lefts /l
lefts states #l
states~ 1 << invalid.? //
states~ 32768 >> invalid.? //
states~ width~ * =~ cells#
cells~ 524288 >> invalid.? //
rightline <_ {~rightline~} rights /l
rights size #l
size~ states~ == invalid.! //
0 state# readstates.
cells~ liveCells# 0 considered#
1048576 budget#
1 initial# partition.
0 initial# refine.
0 state# report.
