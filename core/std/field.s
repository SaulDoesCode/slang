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

{Repeat about the origin. Keep the integer cell for per-tile variation.
 A zero period leaves the coordinate alone.} //
{abs _tfp@ {~_tfp~} 0 eq {0}
 {dup {~_tfp~} div round _tfi@
  {~_tfi~} {~_tfp~} mul sub {~_tfi~}} if} 'tileaxis' ><  {x period → local cell} //
{tileaxis _tfid@ {~_tfid~} 2 mod 1 eq neg? {~_tfid~}} 'mirroraxis' ><

{Keep the outer bounds fixed as the corner radius grows.} //
{_tfr@ 0 max _tfh@ 0 max _tfw@
 {~_tfr~} 0 {~_tfw~} {~_tfh~} min clamp _tfr@
 {~_tfw~} {~_tfr~} sub {~_tfh~} {~_tfr~} sub sdbox
 {~_tfr~} sub} 'sdroundbox' ><  {x y halfWidth halfHeight radius → distance} //

{Polynomial smooth minimum. Beyond the blend width use the nearer shape.} //
{_tfk@ _tfb@ _tfa@ {~_tfa~} {~_tfb~} min
 {~_tfk~} 0 gt
 {{~_tfa~} {~_tfb~} sub abs {~_tfk~} div 1 swap sub 0 max sq
  {~_tfk~} 0.25 mul mul sub} when} 'sdblend' ><  {a b width → smooth union} //
\)
