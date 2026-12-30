{Scale the squared position in a caller that has its own x.
 The curve uses the global x. The private coordinate survives.} //
std/core.s.

{1 frame :value@ :value~ 2 mul endframe} 'twice' ><
7 twice :x#

{x~ x~ * =~ observed#} square$
{square. =~ 1 +} curve$
{small curve fits} {x 0 255} {x~ 16 <<} requires {curve. =~ 256 <<} law

argc~ 16 % =~ :sample#
:sample~ x#
curve. =~ 256 << {fits} >? // {overflow} >! //
=~ twice >
observed~ :x~ add >
{⟨x⟩private 3 x# x~ twice >} show$
show.
:x~ >
