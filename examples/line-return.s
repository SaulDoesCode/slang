{Carry a saved prefix through two frames. The fold can return
 nothing, zero or a nonzero difference.} //
std/line.s.
{1 frame :unused@ row spill {sub} fold endframe} 'total' ><
{1 frame :v@ :v~ :v~ inc endframe} 'pair' ><
{1 frame :v@ 7 :v~ 1 total pair endframe} 'samples' ><
{1 frame :v@ 2 :v~ samples endframe} 'wrap' ><

3 wrap >
8 3 row l 3 wrap >
row l- 4 4 row l 3 wrap row gather
row spill >
