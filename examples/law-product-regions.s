{The two counters share parity. The product skips 2 and 5 through 8.
 Each range has its own guard. The middle one lists y first.} //
{x~ y~ +} position$
{low}    {x -4 1 y 0 3} {x~ 2 % =~ parity# y~ 2 % =~ parity~ ==} requires {position. =~ 13 <<} law
{middle} {y 0 3 x 3 4}  {x~ 2 % =~ parity# y~ 2 % =~ parity~ ==} requires {position. =~ 13 <<} law
{high}   {x 9 9 y 0 3}  {y~ 3 ==} requires {position. =~ 13 <<} law

argc~ 6 % =~ slow#
argc~ 4 % =~ fast#
slow~ 2 - =~ centered#
centered~ fast~ * =~ product#
product~ x#  fast~ y#
0 product#   0 fast#
position. =~ 13 << {fits} >? // {overflow} >! //
