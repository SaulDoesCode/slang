{a picture computed per pixel by lanes: one lane per pixel, as a compute shader runs; s3 native makes each fork a SIMD kernel over all cores} //
512 w#  w~ w~ #px
w~ w~ * =~ count#
{n~ is l} index$  count~ index &&&
⟪is…⟫ i# i~ w~ % =~ 256 - =~ x#  x~ x~ * =~ 37 / =~ 256 % =~ 1 + =~ ⨝ rs into
⟪is…⟫ i# i~ w~ / =~ 256 - =~ y#  y~ y~ * =~ 53 / =~ 256 % =~ 1 + =~ ⨝ gs into
⟪is…⟫ i# i~ w~ % =~ x#  i~ w~ / =~ y#  x~ y~ + =~ 2 / =~ 1 + =~ ⨝ bs into
rs gs bs px=
'shade.png' >px
