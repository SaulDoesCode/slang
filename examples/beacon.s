{Run from a writable directory. Existing files are never replaced.} //
std/music.s.
std/color.s.
std/field.s.
std/media.s.

{A hollow brass ring and a glowing diamond on a dark background.} //
12 21 35 rgblinear bgB@ bgG@ bgR@
232 158 62 rgblinear fgB@ fgG@ fgR@
2 sqrt diagonal@
{n~ 31.5 sub xpos@
 {~bgR~} {~bgG~} {~bgB~} {~fgR~} {~fgG~} {~fgB~}
 {~xpos~} {~ypos~} 23 sdcircle 2 sdstroke
 {~xpos~} abs {~ypos~} abs add 14 sub {~diagonal~} div sdunion
 1 sdcover rgbmix rgbhex pixel@ {~row~~pixel~} row@} drawpixel$
{n~ 31.5 sub ypos@ {} row@ 64 drawpixel &&&
 {~image~~row~} image@} drawrow$
{} image@ 64 drawrow &&&
64 64 {~image~} ppmbytes
 {icon@ {beacon.ppm} {-} {~icon~} publishbytes {drop {Created beacon.ppm}} when} when >

{Two overlapping triangle tones. Time is in frames at 16 kHz.} //
76 notehz 16000 div lowStep@
83 notehz 16000 div highStep@
{{~clock~} mul pingpong 2 mul 1 sub} 'tone' ><
{n~ 100 mul start@ {} block@ 100 frame &&& {~sound~~block~} sound@} hundred$
{n~ {~start~} add clock@ {~lowStep~} tone {~clock~} 1200 48 700 0.6 2400 adsr mul
 {~highStep~} tone {~clock~} 1200 sub 900 48 500 0.5 2700 adsr mul
 add 0.35 mul pcm16 sample@ {~block~~sample~} block@} frame$
{} sound@ 48 hundred &&&
16000 1 {~sound~} wavbytes
 {chime@ {beacon.wav} {-} {~chime~} publishbytes {drop {Created beacon.wav}} when} when >
