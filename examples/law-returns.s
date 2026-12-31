{The helper writes seen before testing its return. On a miss
 it replaces that write. The caller adds its own input either way.} //
std/core.s.
{1 frame :value@
   6 seen#
   2 :value~ 2 eq <-? //
   :value~ inc :next#
   :next~ seen# :next~
 endframe} 'shift' ><
{1 frame :value@
   :value~ shift :value~ add
 endframe} 'combine' ><

{x~ 1 + =~ x#} step$
{small steps} {x 0 7} {step. =~ 9 <<} law
argc~ 3 mod x#
step. =~ 9 << {x~ combine} {99} if x#
step. =~ 9 << {second} >? // {missB} >! //
x~ seen~ >
