{A short exit returns two samples. Otherwise append the
 difference only when the input row has a value.} //
std/line.s.
{1 frame :unused@ row spill {sub} fold endframe} 'total' ><
{1 frame :v@
  5 6 :v~ 0 lt <-? //
  7 8 :v~ 0 eq <-? //
  2 :v~ 1 total endframe} 'samples' ><
{1 frame :v@ 4 :v~ samples endframe} 'wrap' ><
-1 wrap > 1 wrap > 0 wrap >
4 4 row l 1 wrap > -1 wrap >
row l- 8 3 row l 0 wrap > 1 wrap >
