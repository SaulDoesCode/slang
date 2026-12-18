{std/flatgem.s  Lazy value index for the current FlatsDB workspace.
 Order by score, measured length, then unsigned key bytes.} //
0 \( _flatgem.s~ 1 \= \) <-?
0 \( 1 _flatgem.s#
std/flatsdb.s.

{The host counts bytes. Slang gives the histogram its interpretation.} //
{_gbyte~ _gbase~ sub _gcount~ mul _gordval~ add _gordval#
 _gletters~ _gcount~ add _gletters#} '_gletter' ><
{n~ 2 mul _gi# _ghist _gi~ _gbyte \[l] _ghist _gi~ inc _gcount \[l]
 _gbyte~ inc _gcount~ mul _gbs~ add _gbs#
 _gbytes~ _gcount~ add _gbytes#
 _gbyte~ 65 ge {_gbyte~ 90 le {64 _gbase# _gletter} when} when
 _gbyte~ 97 ge {_gbyte~ 122 le {96 _gbase# _gletter} when} when} _gpaircount$
{0 _gordval# 0 _gletters# 0 _gbs# 0 _gbytes#
 {~_gvalue~} bytehist _gpairs@ {~_gpairs~} {} differ
 {{~_gpairs~} _ghist \/l _ghist _glen \#l _glen~ 2 div _gpaircount \&&&} when} '_gmeasure' ><
{_gmode~ 1 eq {_gordval~} {_gletters~ 27 mul _gordval~ sub} if
 65536 mul _gletters~ add} '_galpha' ><
{_gmode~ 3 eq {_gbs~} {_gbytes~ 257 mul _gbs~ sub} if
 65536 mul _gbytes~ add} '_gbinary' ><
{n~ _grow# _fvalues _grow~ _gvalue \[l] _gmeasure
 _gmode~ 3 lt {_galpha} {_gbinary} if _granks \l _grow~ _gorder \l} _gindexrow$

{Stable bottom-up merge. Equal ranks retain the original key order.} //
{_gorder _gl~ _gleft \[l] _gleft~ _gtemp \l _gl;} '_gtakeleft' ><
{_gorder _gr~ _gright \[l] _gright~ _gtemp \l _gr;} '_gtakeright' ><
{_gorder _gl~ _gleft \[l] _gorder _gr~ _gright \[l]
 _granks _gleft~ _grankl \[l] _granks _gright~ _grankr \[l]
 _grankl~ _grankr~ le {_gtakeleft} {_gtakeright} if} '_gcompare' ><
{_gl~ _gm~ ge {_gtakeright}
 {_gr~ _ge~ ge {_gtakeleft} {_gcompare} if} if} _gmergeone$
{_gstart~ _gl# _gl~ _gwidth~ add _fn~ min _gm# _gm~ _gr#
 _gr~ _gwidth~ add _fn~ min _ge#
 _ge~ _gstart~ sub _gmergeone \&&& _ge~ _gstart#} '_gmerge' ><
{_gtemp n~ _gcopyid \[l] _gcopyid~ _gorder n~ \l=} _gcopy$
{0 _gstart# _gtemp \l- {_gstart~ _fn~ lt} {_gmerge} while
 _fn~ _gcopy \&&& _gwidth~ 2 mul _gwidth#} '_gpass' ><
{_granks \l- _gorder \l- _fn~ _gindexrow \&&&
 1 _gwidth# {_gwidth~ _fn~ lt} {_gpass} while _gmode~ _gemvalid#} '_gbuild' ><

{Two lower bounds enclose the inclusive score interval.} //
{_gl~ _gr~ lt {_gl~ _gr~ add _gs#
 _gs~ _gs~ 2 mod sub 2 div _gm#
 _gorder _gm~ _gid \[l] _granks _gid~ _grank \[l]
 _grank~ _gtarget~ lt {_gm~ inc _gl#} {_gm~ _gr#} if} when} _gprobe$
{65536 mul _gtarget# 0 _gl# _fn~ _gr# 12 _gprobe \&&& _gl~} '_gbound' ><
{_gfirst~ n~ add _gpos# _gorder _gpos~ _gid \[l]
 _granks _gid~ _grank \[l] _fkeys _gid~ _gkey \[l]
 _grank~ _grank~ 65536 mod sub 65536 div _gresults \l
 _gtext~ 1 eq {{~_gkey~} astext {_gresults \l} {drop {invalid-utf8} _ffail} if}
 {{~_gkey~} _gresults \l} if} _gresult$
{{os 1 ordinal 1 rs 2 reverse 2 bs 3 bytesum 3 ibs 4 inverse 4} {~_gmname~} 0 \?) _gmode#
 _gmode~ 0 eq {{invalid-measure} _ffail} when} '_gmeasureid' ><
{One sorted measure per immutable checkpoint sidecar. The header binds
 row IDs to a transaction and the exact snapshot bytes by CRC.} //
{_fwide~ 1 ne {{use-flatdbnew} _ffail} when
 _dbtxn~ 0 eq {{no-checkpoint} _ffail} when
 _fgood {_dbedited~ 0 ne {{uncommitted-edits} _ffail} when} when
 _fgood {_dbtxn~ le32 _gtx@ _fn~ le16 _grows@ {~_fbase~} crc32 le32 _gbasecrc@
 {4647454d01~_gtx~~_grows~~_gbasecrc~} _ghead@} when} '_gcheckpoint' ><
{_gorder n~ _gid \[l] _granks _gid~ _grank \[l]
 _gid~ le16 _growid@ _grank~ 65536 mod _gsize# _gsize~ le16 _gsizehex@
 _grank~ _gsize~ sub 65536 div le32 _gscorehex@
 {~_gbody~~_growid~~_gsizehex~~_gscorehex~} _gbody@} _gpack$
{2 \( _gmname@ _gpath@ _fstart _gmeasureid _fgood {_gcheckpoint} when
 _fgood {_gemvalid~ _gmode~ ne {_gbuild} when
 _gmode~ le8 _gwhich@ {~_ghead~~_gwhich~} _gbody@ _fn~ _gpack \&&&
 {~_gbody~} crc32 le32 _gcrc@
 {~_gpath~} {-} {~_gcrc~~_gbody~} publishbytes {drop} {_ffail} if} when _fgood \)} 'flatgemsave' ><
{{invalid-index} _ffail} '_gbad' ><
{-1 _granks \l} _gblank$
{n~ 8 mul 16 add _gpos#
 {~_gbody~} _gpos~ 2 bytepart levalue _gunid#
 {~_gbody~} _gpos~ 2 add 2 bytepart levalue _gsize#
 {~_gbody~} _gpos~ 4 add 4 bytepart levalue _gscore#
 _gunid~ _fn~ ge {_gbad} when
 _gscore~ _gsize~ _gmode~ 3 lt {26} {256} if mul gt {_gbad} when
 _gscore~ _gsize~ lt {_gbad} when
 _gscore~ 65536 mul _gsize~ add _gunrank#
 _fgood {_granks _gunid~ _gseen \[l] _gseen~ 0 ge {_gbad} when
 n~ 0 gt {_gunrank~ _gprev~ lt {_gbad} when
 _gunrank~ _gprev~ eq {_gunid~ _gprevrow~ le {_gbad} when} when} when
 _gunrank~ _granks _gunid~ \l= _gunid~ _gorder \l _gunrank~ _gprev# _gunid~ _gprevrow#} when} '_gunpackrow' ><
{_fgood {_gunpackrow} when} _gunpack$
{{~_gfile~} bytelen _fn~ 8 mul 20 add ne {_gbad} when
 _fgood {{~_gfile~} 4 _fn~ 8 mul 16 add bytepart _gbody@
 {~_gbody~} crc32 le32 {~_gfile~} 0 4 bytepart differ {_gbad} when} when
 _fgood {{~_gbody~} 0 15 bytepart {~_ghead~} differ {{stale-index} _ffail} when
 {~_gbody~} 15 1 bytepart levalue _gmode#
 _gmode~ 1 lt {_gbad} when _gmode~ 4 gt {_gbad} when} when
 _fgood {0 _gemvalid# _granks \l- _gorder \l-
 _fn~ _gblank \&&& _fn~ _gunpack \&&& _fgood {_gmode~ _gemvalid#} when} when} '_grestore' ><
{1 \( _gpath@ _fstart _gcheckpoint _fgood
 {{~_gpath~} 0 0 readbytes {_gfile@ _grestore} {_ffail} if} when _fgood \)} 'flatgemload' ><
{0 \( _gemvalid~ \)} 'flatgemcached' ><
{_ghi@ _glo@ _gmname@ _fstart _gresults \l-
 _gmeasureid
 {~_glo~} le32 drop {{invalid-range} _ffail} unless
 {~_ghi~} le32 drop {{invalid-range} _ffail} unless
 _glo~ _ghi~ gt {{invalid-range} _ffail} when
 _fgood {_gemvalid~ _gmode~ ne {_gbuild} when
 _glo~ _gbound _gfirst# _ghi~ inc _gbound _gfirst~ sub _gresult \&&&} when
 _fgood {} {_gresults \l-} if} '_gquery' ><
{3 \( 0 _gtext@ _gquery \) _gresults spill _fgood} 'flatgemb' ><
{3 \( 1 _gtext@ _gquery \) _gresults spill _fgood} 'flatgem' ><
\)
