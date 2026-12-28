{The two counters share parity, so their product has the parity of
 the shorter one. Over twelve steps the signed product spans -4 to 9.} //
{x~ y~ +} position$
{aligned} {x -4 9 y 0 3} {x~ 2 % =~ left# y~ 2 % =~ left~ ==} requires {position. =~ 13 <<} law
argc~ 6 % =~ slow#
argc~ 4 % =~ fast#
slow~ 2 - =~ centered#
centered~ fast~ * =~ x#
fast~ y#
0 centered# 0 fast#
position. =~ 13 << {fits} >? // {overflow} >! //
