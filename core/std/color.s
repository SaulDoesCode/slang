{std/color.s  Display bytes at the edges, normalized linear RGB for mixing.} //
0 \( _color.s~ 1 \= \) <-?
0 \( 1 _color.s#
std/curve.s.
std/bytes.s.

{saturate dup 0.04045 le {12.92 div} {0.055 add 1.055 div 2.4 pow} if} 'srgblinear' ><
{saturate dup 0.0031308 le {12.92 mul} {1 2.4 div pow 1.055 mul 0.055 sub} if} 'linearsrgb' ><
{255 div srgblinear} '_colIn' ><
{linearsrgb 255 mul round} '_colOut' ><
{_colB@ _colG@ _colIn {~_colG~} _colIn {~_colB~} _colIn} 'rgblinear' ><  {R G B bytes → linear r g b} //
{_colB@ _colG@ _colOut {~_colG~} _colOut {~_colB~} _colOut} 'rgbbytes' ><  {linear r g b → R G B bytes} //
{rgbbytes le8 _colB@ le8 _colG@ le8 _colR@ {~_colR~~_colG~~_colB~}} 'rgbhex' ><
{0.0722 mul _colY@ 0.7152 mul {~_colY~} add _colY@ 0.2126 mul {~_colY~} add} 'luminance' ><
{saturate _colT@ _colB2@ _colG2@ _colR2@ _colB1@ _colG1@
 {~_colR2~} {~_colT~} lerp
 {~_colG1~} {~_colG2~} {~_colT~} lerp
 {~_colB1~} {~_colB2~} {~_colT~} lerp} 'rgbmix' ><  {background RGB foreground RGB opacity → linear RGB} //
\)
