{std/flatread.s  Direct committed reads. No installation into the working lists.
 Validate the selected path against its commit list. A complete audit still
 requires flatdbopen.} //
0 \( _flatread.s~ 1 \= \) <-?
0 \( 1 _flatread.s#
std/flatsdb.s.
{4096 mul _praddr# _prreads; {~_prpath~} _praddr~ 4096 readbytes
 {} {drop _dbbad {}} if} '_prraw' ><
{_prbuf@ {~_prbuf~} 4 4092 bytepart crc32 {~_prbuf~} 0 4 bytepart levalue eq} '_prcrc' ><
{_prid# _prid~ _prbase~ sub 2 sub _prdelta#
 _prdelta~ 0 lt {_dbbad} when _prdelta~ _prspan~ ge {_dbbad} when
 _prdelta~ 2 mod 0 ne {_dbbad} when
 _fgood {_prid~ _shactive~ 1 eq {_shresolve} when _prphys# _prphys~ _prraw _prcrc {_prphys~ _dbid _prexpect@
 {~_prbuf~} 0 4 bytepart _prsum@
 {~_prchecks~} _prdelta~ 6 mul 36 add 12 bytepart {~_prexpect~~_prsum~} differ {_dbbad} when}
 {_dbbad} if {~_prbuf~}} {{}} if} '_prpage' ><
{_proffset~ 4080 mod _prin#
 _proffset~ _prin~ sub 4080 div 2 mul 2 add _prbase~ add _prchunk#
 _prchunk~ _prcached~ ne {_prchunk~ _prpage _prcache@ _prchunk~ _prcached#
 {~_prcache~} 4 1 bytepart 05 differ {_dbbad} when} when
 4080 _prin~ sub _prleft~ min _prtake#
 {~_prcache~} 16 _prin~ add _prtake~ bytepart _prbytes@
 {~_prrange~~_prbytes~} _prrange@ _proffset~ _prtake~ add _proffset#
 _prleft~ _prtake~ sub _prleft#} '_prpart' ><
{_aroff~ _proffset# _arlenpart~ _prleft# {} _prrange@
 {_fgood {_prleft~ 0 gt} when} {_prpart} while {~_prrange~}} '_prslice' ><

{The commit list binds each physical page to this transaction.} //
{{~_prmeta~} 40 4 bytepart levalue dec _prlist#
 _shactive~ 1 eq {0 _prbase# _prlist~ 3 sub _prspan# _prslot~ 2 add _prlist#}
 {_prslot~ _prbase# _prlist~ _prslot~ sub 2 sub _prspan#} if
 _prspan~ 2 lt {_dbbad} when _prspan~ 128 gt {_dbbad} when
 _prspan~ 2 mod 0 ne {_dbbad} when
 {~_prmeta~} 200 8 bytepart _prlist~ _dbid differ {_dbbad} when
 _fgood {_prlist~ _prraw _prcrc
 {{~_prbuf~} _prchecks@ {~_prbuf~} _shlist@ _prtx~ _dbid _prtid@ _prspan~ 2 div le32 _prcnt@
 {~_prchecks~} 4 32 bytepart {08} 20 padbytes _prhead@
 {~_prhead~~_prtid~~_prcnt~} differ {_dbbad} when} {_dbbad} if} when} '_prcommit' ><
{_prpos# {~_fraw~} _prdir~ _prpos~ 2 mul add 2 bytepart levalue 16 add _fc#
 _fc~ _prstart~ lt {_dbbad} when
 _fvar _prsuffix# _shactive~ 1 eq {_prbranch~ 0 eq} when {_prsuffix~ 1024 gt} when
 {_prsuffix~ _shdecodekey}
 {_prsuffix~ _prplen~ add 1000 gt {_dbbad} when
 _prsuffix~ _ftake _prtail@ {~_prprefix~~_prtail~}} if {~_prkey~} byteorder _prcmp#} '_prkeyat' ><
{_prlo~ _prhi~ add _prsumidx# _prsumidx~ _prsumidx~ 2 mod sub 2 div _prmid#
 _prmid~ _prkeyat _prcmp~ 0 gt {_prmid~ _prhi#} {_prmid~ inc _prlo#} if} '_prprobe' ><
{_prnode~ _prpage _fraw@ _prphys~ _prleafphys# _prnode~ _prleafid#
 {~_fraw~} 4 1 bytepart _prkind@ 0 _prbranch#
 {~_prkind~} 0b same {1 _prbranch#} {{~_prkind~} 0a differ {_dbbad} when} if
 16 _fc# 1 _ftake levalue _prplen# 2 _ftake levalue _prhi#
 _prbranch~ 1 eq {4 _ftake levalue _prchild# 4 _ftake levalue 0 ne {_dbbad} when} when
 _prplen~ _ftake _prprefix@ _fc~ _prdir# _prdir~ _prhi~ 2 mul add _prstart#
 _prstart~ 4096 gt {_dbbad} when 0 _prlo#
 {_fgood {_prlo~ _prhi~ lt} when} {_prprobe} while
 _fgood {_prlo~ 0 gt {_prlo~ dec _prkeyat} when
 _prbranch~ 1 eq
 {_prlo~ 0 gt {4 _ftake levalue _prchild# 4 _ftake levalue 0 ne {_dbbad} when} when
 _prchild~ _prnode~ ge {_dbbad} when _prchild~ _prnode#}
 {0 _prnode# _prlo~ 0 gt {_prcmp~ 0 eq} when
 {_fvar _ftype# _ftype~ 0 eq {_dbbad} when _fgood {_dbrecord} when}
 {{missing} _ffail} if} if} when} '_prstep' ><
{_dbwhich# _dbwhich~ _prraw _prcrc
 {{~_prbuf~} _dbm@ _dbprofile} {0} if} '_prversion' ><
{0 _prversion _preven# {~_prbuf~} _prfirst@ 1 _prversion _prodd# {~_prfirst~~_prbuf~} _prguard@
 _preven~ 2 mod 0 ne {0 _preven#} when _prodd~ 2 mod 1 ne {0 _prodd#} when
 _preven~ _prodd~ max _prtx# _prtx~ 0 eq {_dbbad} when
 _fgood {_prtx~ 2 mod _prslot# _prslot~ 0 eq {{~_prfirst~}} {{~_prbuf~}} if _prmeta@
 {~_prmeta~} 32 8 bytepart _prtx~ _dbid differ {_dbbad} when
 {~_prmeta~} 64 4 bytepart levalue _prnode# _prnode~ 0 eq {_dbbad} when
 {~_prmeta~} 48 4 bytepart levalue _arlen# 0 _arpack# _arlen~ 0 gt {1 _arpack#} when
 0 _shactive# {~_prmeta~} 24 1 bytepart 03 same {1 _shactive#} when
 0 _arsq# {~_prmeta~} 24 1 bytepart 02 same {_shactive~ 1 eq} unless {1 _arsq#} when
 0 _arx# {~_prmeta~} 23 1 bytepart 58 same {1 _arx#} when
 0 _arlogical# 0 _prcached# _prcommit} when
 {_fgood {_prnode~ 0 gt} when} {_prstep} while
 _fgood {_prslot~ _prraw {~_prmeta~} differ {{file-changed} _ffail} when} when} '_prlookup' ><
{2 \( _prkey@ _prpath@ _fstart 0 _prreads# 0 _prtx#
 {~_prkey~} bytelen _prlen@ {{~_prlen~} 1000 gt {{key-too-long} _ffail} when}
 {{invalid-key} _ffail} if
 _fgood {1 _practive# _prlookup 0 _practive#} when
 _fgood {{~_fv~}} {{}} if _fgood \)} 'flatpeekb' ><
{2 \( asbytes flatpeekb {astext {} {drop {} {invalid-utf8} _ffail} if} when _fgood \)} 'flatpeek' ><
{0 \( _prreads~ \)} 'flatpeekreads' ><
{0 \( _prtx~ \)} 'flatpeektxn' ><
\)
