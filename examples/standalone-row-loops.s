{Two input lines select how many states and how many edge pairs to visit.
 Each count is the number of words on its line.} //
states <_ edges <_
{~states~} names /l names count #l
{~edges~} overrides /l overrides degree #l
{0000 0100 0200} {0300 0400 0500} {0600 0700 0800} rows l
0 0 1 parents l
0 1 2 classes l
{0680} {0700} {0880} words l
{The first and third edge both set column zero. Visit the first last.} //
3 0 1 1 2 0 0 fields l
{ 0 target@ 0 label@ 0 column@ {0000} word@
  fields cursor~ target [l] cursor:
  fields cursor~ label [l] cursor:
  classes {~label~} column [l] words {~target~} word [l]
  {~word~} row {~column~} l= } edge$
{ n~ state# 0 parent@ {0000 0000 0000} base@
  parents state~ parent [l] rows {~parent~} base [l]
  {~base~} row /l
  degree~ 2 * =~ cursor#
  degree~ edge &&&
  row packed l/ {~packed~} rows state~ l= } inherit$
count~ inherit &&&
rows 2 result [l] {~result~} >
