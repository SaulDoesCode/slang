{Two uses of the same seed. Render a seamless topographic tile and a
 short scale-based phrase. Run in a writable folder. No file replacement.} //
std/noise.s.
std/sequence.s.
std/color.s.
std/music.s.
std/media.s.
37 key#

{Sample at pixel centers. Warp a four-cell square before layering.
 Draw thin contours along the high ridges.} //
{n~ 0.5 add 24 div {~v~} 4 4 key~ 0.72 tilewarp
 4 4 key~ 3 tilefbm altitude@
 0.003 0.012 0.045 0.018 0.48 0.49 {~altitude~} 0.27 0.64 smoothstep rgbmix
 1 0.49 0.16 {~altitude~} 0.54 0.8 smoothstep rgbmix
 1 0.92 0.65 {~altitude~} 11 mul frac ridge 0.86 1 smoothstep rgbmix
 rgbhex ink@ {~row~~ink~} row@} pixel$
{n~ 0.5 add 24 div v@ {} row@ 96 pixel &&& {~art~~row~} art@} paint$
{} art@ 96 paint &&&
96 96 {~art~} ppmbytes
 {picture@ {tidelands.ppm} {-} {~picture~} publishbytes {drop {Created tidelands.ppm}} when} when >

{Sixteen sixteenth notes at 100 bpm. A five-hit bass pattern under
 a seven-hit upper voice. The last sample of each step fades to zero.} //
0 2 3 7 10 pentatonic \l
{n~ {~leadHz~} mul pingpong 2 mul 1 sub {~lead~} mul
 n~ {~bassHz~} mul pingpong 2 mul 1 sub {~bass~} mul add
 n~ 12 div saturate mul 1199 n~ sub 1199 div sq mul
 pcm16 pcm@ {~chunk~~pcm~} chunk@} tick$
{n~ 7 16 2 pulseat 0.42 mul lead@
 n~ 5 16 0 pulseat 0.46 mul bass@
 n~ 4 div key~ noise1 10 mul floor 60 pentatonic scalenote notehz 8000 div leadHz@
 n~ 5 2 cyclestep 36 pentatonic scalenote notehz 8000 div bassHz@
 {} chunk@ 1200 tick &&& {~song~~chunk~} song@} step$
{} song@ 16 step &&&
8000 1 {~song~} wavbytes
 {track@ {tidelands.wav} {-} {~track~} publishbytes {drop {Created tidelands.wav}} when} when >
