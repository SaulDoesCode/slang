{A signed grid coordinate sampled from two periodic counters.
 The common period is twelve and the most negative value occurs last.} //
{x~ 2 +} translate$
{grid} {x -24 0} {x~ 3 % =~ 0 ==} requires {translate. =~ 3 <<} law
argc~ 6 % =~ slow#
argc~ 4 % =~ fast#
slow~ fast~ + =~ sample#
sample~ -3 * =~ x#
0 sample#
translate. =~ 3 << {fits} >? // {overflow} >! //
