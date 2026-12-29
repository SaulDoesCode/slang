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
{A compacted row with just one column can use its state index
 directly. Skip both per-column loops for this common case.} //
{ projected state~ single [l]
  projected probe~ candidate [l]
  single~ candidate~ == <-! //
  1 matched# } equalSingle$
{ prior probe~ otherlabel [l]
  label~ otherlabel~ == <-! //
  width~ 1 == equalSingle.? //
  width~ 1 == <-? //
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
{ projected state~ single [l]
  mixed~ single~ + =~ mixed# } singleKey$
{ state~ width~ * =~ start#
  0 column# hashrow. } manyKey$
{ prior state~ label [l]
  label~ 257 * =~ mixed#
  width~ 1 == singleKey.? //
  width~ 1 >> manyKey.? //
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

{Between partitions the chain heads can hold temporary row or
 column representatives. Snapshot clears them before classification.} //
{ state~ entries~ == <-? //
  -1 heads state~ l= state; clearHeads.. } clearHeads$

{The last partition compares raw destinations. One injective column
 proves all rows different, regardless of their prior labels. Try the
 two ends of a wide row. On a duplicate, leave the labels intact and
 let the full partition compare every cell.} //
{ cursor~ liveCells~ >>= <-? //
  edges cursor~ destination [l]
  heads destination~ seen [l]
  seen~ 0 >>= <-? //
  0 heads destination~ l=
  cursor~ width~ + =~ cursor# uniqueColumn.. } uniqueColumn$
{ 0 state# states~ entries# clearHeads. uniqueColumn. } probeColumn$
{ state~ states~ == <-? //
  state~ labels state~ l=
  state; singletons.. } singletons$
{ 0 cursor# probeColumn.
  cursor~ liveCells~ >>= <-? //
  width~ 1 - =~ cursor# probeColumn. } endpoints$
{ projected l- 0 cursor# copyedges. partition. } exact$

{Two columns are interchangeable only when every raw target agrees.
 Use their first and last states to pick a possible match. Keep one
 representative per bucket so even collisions cost at most one full
 comparison per column. Keep the original width for the round budget.} //
{ check~ cells~ >>= <-? //
  check~ distance~ - =~ neighbor#
  edges check~ rightTarget [l]
  edges neighbor~ leftTarget [l]
  rightTarget~ leftTarget~ == <-! //
  check~ width~ + =~ check#
  sameColumn.. } sameColumn$
{ column~ retained l column~ heads signature~ l= kept; } keep$
{ edges column~ firstTarget [l]
  lastRow~ column~ + =~ lastCell#
  edges lastCell~ lastTarget [l]
  firstTarget~ 257 * =~ combined#
  combined~ lastTarget~ + =~ combined#
  combined~ states~ % =~ signature#
  heads signature~ previousColumn [l]
  previousColumn~ 0 << keep.? //
  previousColumn~ 0 << <-? //
  column~ previousColumn~ - =~ distance# column~ check# sameColumn.
  check~ cells~ << keep.? // } consider$
{ column~ width~ == <-? //
  consider. column; columns.. } columns$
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
  0 state# states~ entries# clearHeads.
  cells~ width~ - =~ lastRow#
  0 kept# 0 column# columns.
  kept~ width~ == <-? //
  0 liveCells# 0 base# compact.
  kept~ width# } prune$

{For wide graphs keep tentative IDs separate from the old classes.
 Try up to three representatives per bucket. A fourth variant falls
 back to the full hash without exposing any tentative IDs.} //
{ cursor~ rowEnd~ == <-? //
  edges cursor~ leftEdge [l]
  edges other~ rightEdge [l]
  labels leftEdge~ leftClass [l]
  labels rightEdge~ rightClass [l]
  leftClass~ rightClass~ == <-! //
  cursor; other; sameRow.. } sameRow$
{A sample picks a bucket only. Class equality and every raw
 destination must agree before two rows can share a final ID.} //
{ cursor~ rowEnd~ == <-? //
  edges cursor~ leftEdge [l] edges other~ rightEdge [l]
  leftEdge~ rightEdge~ == <-! //
  cursor; other; sameRaw.. } sameRaw$
{ labels representative~ otherClass [l]
  oldClass~ otherClass~ == sameRaw.? // } compareRaw$
{ rowStart~ 1 + =~ secondAt# rowEnd~ 1 - =~ lastAt#
  edges rowStart~ firstTarget [l]
  edges secondAt~ secondTarget [l]
  edges lastAt~ lastTarget [l]
  oldClass~ 257 * =~ mixed#
  firstTarget~ 17 * =~ term# mixed~ term~ + =~ mixed#
  mixed~ secondTarget~ + =~ mixed#
  mixed~ lastTarget~ + =~ mixed#
  mixed~ states~ % =~ classId# } sampleRow$
{ projected representative~ existing [l] existing~ projected l } reuseWide$
{ firstRow~ older state~ l=
  state~ heads classId~ l=
  nextGroups~ projected l nextGroups; } insertWide$
{ 1 abandoned# } abandon$
{ representative~ 0 << insertWide.? //
  representative~ 0 << <-? //
  representative~ width~ * =~ other# rowStart~ cursor#
  raw~ 0 == sameRow.? //
  raw~ 1 == compareRaw.? //
  cursor~ rowEnd~ == reuseWide.? //
  cursor~ rowEnd~ == <-? //
  stopOnSplit~ 1 == abandon.? //
  attempts; attempts~ probeLimit~ == abandon.? //
  abandoned~ 1 == <-? //
  older representative~ previousRow [l]
  previousRow~ representative# matchWide.. } matchWide$
{ state~ states~ == <-? //
  labels state~ oldClass [l] oldClass~ classId#
  rowStart~ width~ + =~ rowEnd#
  raw~ 1 == sampleRow.? //
  heads classId~ firstRow [l]
  0 attempts# firstRow~ representative# matchWide.
  abandoned~ 1 == <-? //
  rowEnd~ rowStart# state; wideRows.. } wideRows$
{ 0 state# clearHeads.
  projected l- 0 nextGroups# 0 abandoned#
  0 state# 0 rowStart# wideRows. } tryRows$
{ state~ states~ == <-? //
  projected state~ nextLabel [l] nextLabel~ labels state~ l=
  state; acceptRows.. } acceptRows$
{On the last budgeted pass, a real split forces raw comparison.
 Equal old classes and identical raw rows imply equal projected
 rows. The raw pass can therefore start from the old classes, even
 if the first split was found before finishing the projection.} //
{ 0 state# singletons. states~ groups# } finishWide$
{ 0 state# acceptRows. nextGroups~ groups# } commitRows$
{ 1 finalized#
  0 cursor# endpoints.
  cursor~ liveCells~ >>= finishWide.? //
  cursor~ liveCells~ >>= <-? //
  1 raw# 0 stopOnSplit# states~ entries# tryRows.
  abandoned~ 1 == exact.? //
  abandoned~ 0 == commitRows.? // } finalRows$
{ 1 stopOnSplit# } lastRound$
{ 0 raw# 0 stopOnSplit#
  cells~ 2 * =~ twoRounds#
  budget~ twoRounds~ << lastRound.? //
  groups~ entries# tryRows.
  abandoned~ stopOnSplit~ * =~ forced#
  forced~ 1 == finalRows.? //
  finalized~ 1 == <-? //
  abandoned~ 1 == <-? //
  1 completed#
  nextGroups~ groups~ == <-? //
  commitRows. } directPartition$

{ projected l- 0 cursor# project. partition. } hashedPartition$
{ groups~ 1 == <-? //
  groups~ states~ == <-? //
  groups~ before#
  0 completed# 0 finalized#
  width~ 64 >>= directPartition.? //
  finalized~ 1 == <-? //
  groups~ states~ == <-? //
  completed~ 0 == hashedPartition.? //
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
cells~ liveCells# 0 considered# 3 probeLimit#
1048576 budget#
1 initial# partition.
0 initial# refine.
0 state# report.
