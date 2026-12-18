{std/integers.s  Exact little-endian unsigned cubes.
 Keep uncarried base-256 coefficients until the last pass. At 64
 bytes each coefficient is bounded by 64 * 64 * 255^3, below 2^36.
 No conversion of a complete wide integer to a floating point cell.} //
0 \( _integers.s~ 1 \= \) <-?
0 \( 1 _integers.s#
std/bytes.s.

{{~_icinput~} _icbase~ n~ add 1 bytepart levalue _icdigits \l} _icread$
{0 _icsq \l} _icsqzero$
{0 _icthird \l} _iczero$
{_icdigits n~ _icb \[l] _ici~ n~ add _icpos#
 _icsq _icpos~ _ics \[l]
 _ica~ _icb~ mul _ics~ add _icsq _icpos~ \l=} _icsquare$
{_icsq n~ _icb \[l] _ici~ n~ add _icpos#
 _icthird _icpos~ _ics \[l]
 _ica~ _icb~ mul _ics~ add _icthird _icpos~ \l=} _icmultiply$
{n~ _ici# _icdigits _ici~ _ica \[l]
 _ica~ 0 ne {_icwidth~ _icsquare \&&&} when} _icrow$
{n~ _ici# _icdigits _ici~ _ica \[l]
 _ica~ 0 ne {_icwidth~ 2 mul _icmultiply \&&&} when} _icrow3$
{_icthird n~ _icraw \[l] _icraw~ _iccarry~ add _iccell#
 _iccell~ 256 mod _iclow# _iccell~ _iclow~ sub 256 div _iccarry#
 _iclow~ le8 _icbyte@ {~_icword~~_icbyte~} _icword@} _icemit$
{n~ _icwidth~ mul _icbase#
 _icdigits \l- _icsq \l- _icthird \l-
 _icwidth~ _icread \&&& _icwidth~ 2 mul _icsqzero \&&&
 _icwidth~ 3 mul _iczero \&&& _icwidth~ _icrow \&&& _icwidth~ _icrow3 \&&&
 0 _iccarry# {} _icword@ _icwidth~ 3 mul _icemit \&&&
 {~_icresult~~_icword~} _icresult@} _icchunk$
{{integer-width-error} no} '_icerror' ><
{_icwidth~ 1 ge {_icwidth~ 64 le} when
 {{~_icinput~} bytelen _iclen@ {{~_iclen~} 4096 le} when
 {{~_iclen~} _icwidth~ mod 0 eq} when
 {{} _icresult@ {~_iclen~} _icwidth~ div _icchunk \&&& {~_icresult~} yes}
 {_icerror} if} {_icerror} if} '_icrun' ><
{2 \( _icarg@ _icinput@ {~_icarg~} le8 _icvalid@
 {{~_icvalid~} levalue _icwidth# _icrun} {_icerror} if \)} 'cubewords' ><
{1 \( dup bytelen cubewords \)} 'cubeint' ><
\)
