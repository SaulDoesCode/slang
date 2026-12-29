{Read a row of signed samples. Keep the values outside the
 noise floor, then measure their energy and signed difference.} //
std/line.s.

{dup 0 lt {neg} when}   'magnitude' ><
{dup mul}               'square' ><

floorLevel <_
input <_
{~input~} samples /l

samples spill {magnitude floorLevel~ gt} filter {square} map sum >
samples spill {sub} fold >
