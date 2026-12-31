{The helper and its caller both name their input :value.
 Keep the caller's value live across the call and expose
 the helper's write after the next step.} //
std/core.s.
{2 frame :by@ :value@
   :value~ :by~ add :next#
   :next~ seen# :next~
 endframe} 'shift' ><
{1 frame :value@
   :value~ 1 shift :value~ add
 endframe} 'combine' ><

{x~ 1 + =~ x#} step$
{small steps} {x 0 7} {step. =~ 9 <<} law
argc~ 3 mod x#
step. =~ 9 << {x~ combine} {99} if x#
step. =~ 9 << {second} >? // {missB} >! //
x~ seen~ >
