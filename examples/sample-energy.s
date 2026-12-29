{Keep samples above the noise floor for a second pass.
 The initial zero also gives the empty selection a total.} //
std/line.s.

{dup 0 lt {neg} when}       'magnitude' ><
{magnitude floorLevel~ gt}  'audible'   ><
{dup mul}                   'square'    ><

floorLevel <_
input <_
{~input~} samples /l
samples spill {audible} filter selected gather

selected spill >
selected spill {square} map energy gather
0 energy spill {add} fold total#
selected spill count kept#
total~ kept~ >
