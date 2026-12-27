{Two clocks with a shared origin always agree on parity.
 Keep the sum and difference even after resetting the source.} //
{x~ y~ +} twice$
{same parity} {x 0 8 y -3 5} {x~ 2 % =~ 0 ==} requires {twice. =~ 14 <<} law
argc~ 6 % =~ slow#
argc~ 4 % =~ fast#
slow~ fast~ + =~ x#
x~ fast~ - =~ saved#
saved~ fast~ - =~ y#
99 fast#
twice. =~ 14 << {fits} >? // {overflow} >! //
