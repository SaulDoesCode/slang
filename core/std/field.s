{std/field.s  Planar signed distances. Negative inside, zero on the edge.
 Pass local coordinates and nonnegative half sizes.} //
0 \( _field.s~ 1 \= \) <-?
0 \( 1 _field.s#
std/vec.s.
std/curve.s.

{_sdr@ vlen {~_sdr~} 0 max sub} 'sdcircle' ><  {x y radius → distance} //
{_sdhy@ _sdhx@ abs {~_sdhy~} 0 max sub _sdy@
 abs {~_sdhx~} 0 max sub _sdx@
 {~_sdx~} 0 max {~_sdy~} 0 max vlen
 {~_sdx~} {~_sdy~} max 0 min add} 'sdbox' ><  {x y halfWidth halfHeight → distance} //
{_sdr@ _sdey@ _sdex@ _sdby@ _sdbx@ vdup
 {~_sdbx~} {~_sdby~} {~_sdex~} {~_sdey~} vclosest vdist
 {~_sdr~} 0 max sub} 'sdcapsule' ><  {x y ax ay bx by radius → distance} //
{min} 'sdunion' ><  {a b → either shape} //
{max} 'sdintersect' ><  {a b → common region} //
{neg max} 'sdcut' ><  {a b → a with b removed} //
{0 max _sdw@ abs {~_sdw~} 0.5 mul sub} 'sdstroke' ><  {distance width → centered outline distance} //
{dup 0 gt {div 0.5 swap sub saturate} {drop 0 le {1} {0} if} if}
 'sdcover' ><  {distance pixelWidth → linear edge coverage, hard edge for zero width} //
\)
