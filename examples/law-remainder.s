{Two clocks share an origin. The second supplies a variable
 divisor that stays positive over their twelve-step cycle.} //
{x~ y~ -} gap$
{inside} {x 0 3 y 1 4} {x~ y~ <<} requires {gap. =~ 0 <<} law
argc~ 6 % =~ slow#
argc~ 4 % =~ fast#
slow~ 2 - =~ offset#
fast~ 1 + =~ stride#
offset~ stride~ % =~ position#
position~ x# stride~ y#
0 position# 0 stride#
gap. =~ 0 << {fits} >? // {overflow} >! //
