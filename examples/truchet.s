{A repeatable 6 by 6 Truchet print. Change seed to reroute the arcs.
 Run in a writable directory with a fresh truchet.ppm name.} //
std/field.s.
std/noise.s.
std/color.s.
std/media.s.

37 seed#
12 29 51 rgblinear seaB@ seaG@ seaR@
246 185 91 rgblinear inkB@ inkG@ inkR@

{Each tile connects all four edge midpoints. Reflect one axis to
 choose which neighbors connect. Both arcs share the same radius.} //
{n~ 7.5 sub 16 tileaxis column@ xpos@
 {~column~} {~lineid~} seed~ cellnoise 0.5 lt
 { {~xpos~} neg xpos@ } when
 {~xpos~} 8 add {~ypos~} 8 add 8 sdcircle abs
 {~xpos~} 8 sub {~ypos~} 8 sub 8 sdcircle abs
 min 3 sdstroke
 {~xpos~} {~ypos~} 1.5 1.5 0.75 sdroundbox 1.5 sdblend
 1 sdcover coverage@
 {~seaR~} {~seaG~} {~seaB~} {~inkR~} {~inkG~} {~inkB~}
 {~coverage~} rgbmix rgbhex pixel@ {~row~~pixel~} row@} drawpixel$
{n~ 7.5 sub 16 mirroraxis lineid@ ypos@
 {} row@ 96 drawpixel &&& {~image~~row~} image@} drawrow$
{} image@ 96 drawrow &&&
96 96 {~image~} ppmbytes
 {printdata@ {truchet.ppm} {-} {~printdata~} publishbytes
  {drop {Created truchet.ppm}} when} when >
