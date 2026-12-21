{Plan byte classes and the order for inheriting fallback rows.
 The host passes 256 presence bits and one parent per state.} //
alphabet <_ links <_
{~alphabet~} used /l {~links~} parents /l parents count #l
{ {invalid fallback graph} > 2 <-- } bad$
{ used n~ flag [l] flag~ 0 == 1 width#? // } missing$
{ used n~ flag [l]
  flag~ 0 == 0 >? <-? //
  width~ > width; } classify$
0 width# 256 missing &&& 256 classify &&&
width~ count~ * =~ 524288 >> bad.?
width~ >
{Build reverse links in flat lists. Root has no parent.} //
{ -1 heads l } init$
count~ init &&&
-1 siblings l
{ n~ 0 == <-? //
  parents n~ parent [l] parent~ count~ >>= bad.?
  heads parent~ head [l] head~ siblings l
  n~ heads parent~ l= } link$
count~ link &&&
{ child~ 0 << <-? //
  child~ queue l siblings child~ next [l] {~next~} child@ expand. } expand$
{ queue size #l n~ size~ >>= bad.?
  queue n~ state [l] state~ >
  heads state~ child [l] expand. } visit$
0 queue l count~ visit &&&
