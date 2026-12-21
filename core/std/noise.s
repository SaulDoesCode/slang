{std/noise.s  Reproducible samples for textures, terrain and animation.
 Each sample depends only on its coordinates and seed.} //
0 \( _noise.s~ 1 \= \) <-?
0 \( 1 _noise.s#
std/curve.s.

{Keep each cube below 2^48 so integer mixing stays exact.} //
{65519 mod dup sq mul 65519 mod} '_noMix' ><
{floor 65519 mod 251 mul 173 add _noKey@
 floor 65519 mod 1031 mul _noY@
 floor 65519 mod {~_noKey~} add _noMix {~_noY~} add 911 add _noMix
 65519 div} 'cellnoise' ><  {x y seed → repeatable value in [0,1) per square} //

{_noRow@ {~_noLeft~} {~_noRow~} {~_noSeed~} cellnoise
 {~_noRight~} {~_noRow~} {~_noSeed~} cellnoise {~_noU~} lerp} '_noLine' ><
{_noSeed@ floor 1 max _noH@ floor 1 max _noW@
 dup frac smoother _noV@ floor {~_noH~} mod _noTop@
 dup frac smoother _noU@ floor {~_noW~} mod _noLeft@
 {~_noLeft~} inc {~_noW~} mod _noRight@
 {~_noTop~} _noLine {~_noTop~} inc {~_noH~} mod _noLine
 {~_noV~} lerp} 'tilenoise' ><  {x y columns rows seed → smooth periodic field} //
{_noS@ 65519 65519 {~_noS~} tilenoise} 'noise2' ><  {x y seed → smooth field} //
{_noS@ 0 {~_noS~} noise2} 'noise1' ><  {time seed → smooth modulation} //

{_noX~ _noYpos~ _noCols~ _noRows~ _noLayer~ tilenoise
 _noAmp~ mul _noSum~ add _noSum# _noNorm~ _noAmp~ add _noNorm#
 _noAmp~ 0.5 mul _noAmp# _noLayer;
 _noX~ 2 mul _noX# _noYpos~ 2 mul _noYpos#
 _noCols~ 2 mul _noCols# _noRows~ 2 mul _noRows#} _noOctave$
{6 \( floor 1 12 clamp _noCount@ 1 \( floor 65519 mod _noLayer# \)
 1 \( floor 1 max _noRows# \) 1 \( floor 1 max _noCols# \) 1 \( _noYpos# \) _noX#
 1 _noAmp# 0 _noSum# 0 _noNorm#
 _noCount~ _noOctave \&&& _noSum~ _noNorm~ div \)} 'tilefbm' ><
{x y columns rows seed octaves → normalized layers with the same seams} //
{_noStrength@ _noWarpKey@ _noWarpH@ _noWarpW@ _noWarpY@ _noWarpX@
 {~_noWarpX~} {~_noWarpY~} {~_noWarpW~} {~_noWarpH~} {~_noWarpKey~} tilenoise
 2 mul 1 sub {~_noStrength~} mul {~_noWarpX~} add
 {~_noWarpX~} {~_noWarpY~} {~_noWarpW~} {~_noWarpH~} {~_noWarpKey~} inc tilenoise
 2 mul 1 sub {~_noStrength~} mul {~_noWarpY~} add} 'tilewarp' ><
{x y columns rows seed strength → displaced x y, periodic displacement in cell units} //
{2 mul 1 sub abs 1 swap sub} 'ridge' ><  {fold a unit field into ridges} //
\)
