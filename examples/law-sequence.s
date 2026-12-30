{Each call advances x. The next comparison must use the updated
 coordinate and the intervening addition.} //
std/core.s.
{x~ 1 + =~ x#} step$
{small steps} {x 0 7} {step. =~ 9 <<} law

argc~ 4 mod :sample#
:sample~ inc x#
step. =~ 9 << {first} >? // {missA} >! //
x~ 1 add x#
step. =~ 9 << {second} >? // {missB} >! //
step. =~ 9 << {third} >? // {missC} >! //
x~ >
