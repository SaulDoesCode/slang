{Freestanding grayscale filter. Read the row width and palette
 spacing on separate decimal lines, then consume raw 8-bit samples.
 Spacing 255 gives black and white. Spacing 85 gives four shades.} //
std/core.s.
std/dither.s.

{ 1 <-- } invalidWidth$
{ 0 column# row; } nextRow$
{ position~ count~ eq <-? //
  samples position~ shade [l]
  shade~ column~ row~ spacing~ dither8 result#
  result~ samples position~ l=
  column; position;
  column~ width~ eq nextRow.? //
  render..
} render$

width <_
width~ 1 lt invalidWidth.? //
spacing <_
samples byte_stdin
samples count #l
0 column# 0 row# 0 position#
render.
samples byte_stdout
