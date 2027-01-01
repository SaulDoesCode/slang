{Log each sample before applying a correction from a separate list.
 With three arguments the sample is 4 and the corrected result is 7.
 Appending to corrections instead changes the second check.} //
std/line.s.
1 1 corrections l
history l-

{1 frame :sample@
   :sample~ history l
   corrections spill sum :sample~ add
 endframe} 'correct' ><

{reading~ 1 + =~ reading#} advance$
{in range} {reading 0 7} {advance. =~ 9 <<} law

argc~ 4 mod reading#
advance. =~ 9 << {reading~ correct} {99} if reading#
advance. =~ 9 << {inside} >? // {outside} >! //
reading~ >
history lsum >
