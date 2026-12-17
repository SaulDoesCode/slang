{std/curve.s  scalar ranges, easing and bounded motion} //
0 \( _curve.s~ 1 \= \) <-?
0 \( 1 _curve.s#
std/math.s.

{0 1 clamp} 'saturate' ><   {x → x clipped to the unit interval} //
{_cub@ _cua@ {~_cua~} sub {~_cub~} {~_cua~} sub
 dup 0 eq {drop drop 0} {div} if} 'unlerp' ><   {x a b → fraction along a to b, zero for equal endpoints} //
{_cod@ _coc@ unlerp _cot@ {~_coc~} {~_cod~} {~_cot~} lerp} 'remap' ><   {x a b c d → map a..b to c..d, allowing extrapolation} //
{_cod@ _coc@ unlerp saturate _cot@ {~_coc~} {~_cod~} {~_cot~} lerp} 'remapclamp' ><   {x a b c d → bounded remap} //

{saturate dup sq swap 2 mul 3 swap sub mul} 'smooth' ><   {t → cubic ease with flat endpoints} //
{saturate _cst@ {~_cst~} sq {~_cst~} mul
 {~_cst~} 6 mul 15 sub {~_cst~} mul 10 add mul} 'smoother' ><   {t → quintic ease with flat first and second derivatives at both ends} //
{unlerp smooth} 'smoothstep' ><   {x a b → eased fraction along a to b} //
{unlerp smoother} 'smootherstep' ><   {x a b → quintic eased fraction along a to b} //
{0 max _cdelta@ over sub {~_cdelta~} neg {~_cdelta~} clamp add} 'approach' ><   {current target step → move toward target without overshooting} //

{frac 2 mul 1 sub abs 1 swap sub} 'pingpong' ><   {phase → triangle, one cycle per unit} //
{frac 0.5 add frac 0.5 sub} 'wrapturn' ><   {turns → signed turns in [-0.5,0.5)} //
{swap sub wrapturn} 'turndelta' ><   {from to → shortest signed displacement in turns} //
{_cft@ over swap turndelta {~_cft~} mul add frac} 'turnlerp' ><   {from to t → interpolate across the wrap, returning [0,1)} //
\)
