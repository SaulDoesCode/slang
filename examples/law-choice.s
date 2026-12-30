{A checked curve selects a numeric line for the caller.
 Both arms produce one value for the following arithmetic.} //
std/core.s.

{1 frame :value@ :value~ 2 mul endframe} 'twice' ><
{x~ x~ * =~ observed#} square$
{square. =~ 1 +} curve$
{small coordinates} {x 0 7} {curve. =~ 51 <<} law

argc~ 8 % =~ x#
curve. =~ 51 << {observed~ twice} {42} if
3 add >
