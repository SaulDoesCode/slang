{Three scores contribute to a rating. Replace the provisional
 final score with this round's result and keep the updated list.} //
std/line.s.
scores l-

{1 frame :result@
   scores l-
   2 1 0 scores l
   :result~ scores -1 l=
   scores spill sum
 endframe} 'rate' ><

{points~ 1 + =~ points#} bonus$
{within budget} {points 0 7} {bonus. =~ 9 <<} law

argc~ 4 mod points#
bonus. =~ 9 << {points~ rate} {99} if points#
bonus. =~ 9 << {within} >? // {over} >! //
points~ >
scores lsum >
