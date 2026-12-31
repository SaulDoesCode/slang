{A short line has two samples. A third sample can be zero.
 The fold is needed only outside the first three inputs.} //
std/line.s.
{1 frame :unused@ row spill {sub} fold endframe} 'difference' ><
{1 frame :value@
   2 3 :value~ 2 lt <-? //
   2 3 0 :value~ 4 lt <-? //
   2 3 :value~ difference
 endframe} 'samples' ><
{1 frame :value@ :value~ samples count endframe} 'width' ><

{x~ 1 + =~ x#} step$
{small steps} {x 0 7} {step. =~ 9 <<} law
argc~ 3 mod x#
step. =~ 9 << {x~ width} {99} if x#
step. =~ 9 << {second} >? // {missB} >! //
x~ >
