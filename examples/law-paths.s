{Only the selected value becomes the next input to step.
 The final alternative is outside the declared region.} //
std/core.s.
{1 frame :v@ :v~ 2 lt {1} {3} if endframe} 'choose' ><
{x~ 1 + =~ x#} step$
{small steps} {x 0 7} {step. =~ 9 <<} law
argc~ 3 mod x#
step. =~ 9 << {x~ 3 lt {x~ choose} {x~ 3 eq {5} {10} if} if} {99} if x#
step. =~ 9 << {second} >? // {missB} >! //
x~ >
