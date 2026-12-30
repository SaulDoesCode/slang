{Keep positive samples. The difference has no value when none survive.
 The total always includes the supplied starting value.} //
std/line.s.

{1 frame :first@
   :first~ samples spill {0 gt} filter
 endframe} 'positives' ><

{1 frame :first@
   :first~ positives {sub} fold
 endframe} 'difference' ><

{1 frame :start@
   :start~ selected spill {add} fold
 endframe} 'total' ><

head <_
input <_
{~input~} samples /l
head~ positives selected gather
selected spill >
head~ difference >
0 total >
