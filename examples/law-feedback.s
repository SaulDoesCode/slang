{The first step writes x. Double that value through a numeric
 frame and use it as the input to the next checked call.} //
std/core.s.
{1 frame :v@ :v~ 2 mul endframe} 'twice' ><
{x~ 1 + =~ x#} step$
{small steps} {x 0 7} {step. =~ 9 <<} law
argc~ 3 mod x#
step. =~ 9 << {x~ twice} {99} if x#
step. =~ 9 << {second} >? // {missB} >! //
x~ >
