{Choose a signed stride from -4 through -2 or 2 through 4.
 Neither range includes zero, so its square is a valid modulus.} //
std/core.s.

position <_
position~ 0 lt
    {position~ 3 mod 4 sub}
    {position~ 3 mod 2 add} if stride#

stride~ dup mul width#
position~ width~ mod >
