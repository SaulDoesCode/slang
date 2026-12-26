{Two checked regions cover every reachable pair of remainders.} //
{x~ y~ *} area$
{low}  {x 0 1 y 0 4} {area. =~ 13 <<} law
{The second strip starts where the first ended.} //
{high} {y 0 4 x 2 3} {area. =~ 13 <<} law
argc~ 5 % =~ y#
{The order of the assignments is independent of the axes.} //
argc~ 4 % =~ x#
area. =~ 13 << {fits} >? // {overflow} >! //
