{std/money.s  Signed minor units for one currency with two decimal places.
 Supply quoted decimal text at the boundary. Errors propagate as money-error.
 Limit magnitude to 15 minor digits so even a sum of two inputs stays exact.} //
0 \( _money.s~ 1 \= \) <-?
0 \( 1 _money.s#
std/text.s.

{1 _mbad#} '_mreject' ><
{_mi~ 0 ne {_mreject} when -1 _msign#} '_mminus' ><
{_mi~ 0 eq {_mreject} when _mwhole~ 0 eq {_mreject} when
 _mpoint~ 0 ne {_mreject} when 1 _mpoint#} '_mdot' ><
{0 \( {0 0 1 1 2 2 3 3 4 4 5 5 6 6 7 7 8 8 9 9} {~_mchar~} -1 \?) _mdigit# \)
 _mdigit~ 0 lt {_mreject} when
 _mpoint~ 1 eq {0 \( _mdec; \)} {0 \( _mwhole; \)} if
 _mval~ 10 mul _mdigit~ add _mval#} '_mnumber' ><
{_mchar@ {~_mchar~} {-} same {_mminus} {{~_mchar~} {.} same {_mdot} {_mnumber} if} if
 0 \( _mi; \)} '_mread' ><
{dup abs 999999999999999 gt {drop {money-error}} when} '_mbound' ><
{0 \( 0 _mi# 0 _mbad# 1 _msign# 0 _mpoint# 0 _mdec# 0 _mwhole# 0 _mval# \)
 chars {_mread} map
 _mwhole~ 0 eq {_mreject} when
 _mdec~ 2 gt {_mreject} when
 _mpoint~ 1 eq {_mdec~ 0 eq {_mreject} when _mplaces~ 0 eq {_mreject} when} when
 _mbad~ 1 eq {{money-error}} {_mval~ _msign~ mul 10 _mplaces~ _mdec~ sub pow mul _mbound} if} '_mscan' ><
{1 \( dup len 17 gt {drop {money-error}} {_mscan} if \)} '_mparse' ><
{0 \( 2 _mplaces# \) _mparse} 'moneyparse' ><  {decimal text → minor units} //
{0 \( 0 _mplaces# \) _mparse} '_mminor' ><
{dup {money-error} differ} 'moneyok' ><  {result → result, ow signals success} //
{_mminor moneyok {
 dup 0 lt {{-}} {{}} if _mprefix@ abs dup 100 mod _mrest@ {~_mrest~} sub 100 div
 {~_mprefix~} swap cat {.} cat {~_mrest~} 10 lt {{0} cat} when {~_mrest~} cat
 } when} 'moneyfmt' ><  {minor units → decimal text} //
{_mminor swap _mminor swap
 dup {money-error} same {drop drop {money-error}} {
 swap moneyok {swap {~_mop~} call _mbound} {drop drop {money-error}} if
 } if} '_mcalc' ><
{0 \( {add} _mop@ \) _mcalc} 'moneyadd' ><  {a b → a+b in minor units} //
{0 \( {sub} _mop@ \) _mcalc} 'moneysub' ><  {a b → a-b in minor units} //
{0 \( {mul} _mop@ \) _mcalc} 'moneytimes' >< {minor units integer quantity → minor units} //
\)
