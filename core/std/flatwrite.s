{std/flatwrite.s  Guarded direct replacement for inline v11 trees.
 Keep block copies and changed ranges in the plan, never whole generations.} //
0 \( _flatwrite.s~ 1 \= \) <-?
0 \( 1 _flatwrite.s#
std/flatread.s.
{_pwbytes@ _pwpos# {~_pwbytes~} bytelen _pwn#
 _pwpos~ _pwn~ add _pwend# _pwend~ 4096 gt {_dbbad} when
 _fgood {_pwn~ 0 gt} when
 {{~_fraw~} 0 _pwpos~ bytepart _pwleft@
 {~_fraw~} _pwend~ 4096 _pwend~ sub bytepart _pwright@
 {~_pwleft~~_pwbytes~~_pwright~} _fraw@
 _pwpos~ le16 _pwloc@ _pwn~ le16 _pwlen@
 {~_pwparts~~_pwloc~~_pwlen~~_pwbytes~} _pwparts@ _pwchanges;} when} '_pwedit' ><
{_pwdst@ _pwsrc# _pwsrc~ le16 _pwfrom@ {~_pwdst~} le16 _pwto@
 _pwchanges~ le16 _pwhow@
 {~_pwplan~~_pwfrom~~_pwto~~_pwhow~~_pwparts~} _pwplan@} '_pwemit' ><
{_prslot~ sub _dbslot~ add} '_pwmove' ><
{_fc~ _pwstart# 4 _ftake levalue _pwchild# 4 _ftake levalue 0 ne {_dbbad} when
 _pwchild~ _prslot~ 2 add lt {_dbbad} when _pwchild~ _prslot~ sub 2 mod 0 ne {_dbbad} when
 _pwchild~ _prid~ ge {_dbbad} when _fgood {_pwstart~ _pwchild~ _pwmove le8 _pwedit} when} '_pwlink' ><
{_fgood {n~ _prkeyat _fgood {_pwlink} when} when} _pwsep$
{16 _fc# 1 _ftake levalue _prplen# 2 _ftake levalue _pwkids#
 _pwlink _prplen~ _ftake _prprefix@ _fc~ _prdir#
 _prdir~ _pwkids~ 2 mul add _prstart# _prstart~ 4096 gt {_dbbad} when
 _fgood {_pwkids~ _pwsep \&&&} when} '_pwbranch' ><
{_prslot~ 2 add n~ 2 mul add _prpage _fraw@
 {} _pwparts@ 0 _pwchanges#
 {~_fraw~} 4 1 bytepart _pwkind@
 {~_pwkind~} 0b same {_pwbranch}
 {{~_pwkind~} 0a same {_prid~ _pwleaf~ eq {_pwvaluepos~ {~_pwvalue~} _pwedit} when}
 {{requires-inline-tree} _ffail} if} if
 _fgood {_pwchanges~ 0 gt
 {0 {~_fraw~} 4 4092 bytepart crc32 le32 _pwedit} when
 {~_fraw~} 0 4 bytepart _pwcrc@ _dbpg~ _dbid _pwid@
 {~_dbchecks~~_pwid~~_pwcrc~} _dbchecks@
 _prid~ _dbpg~ _pwemit _dbpg~ 2 add _dbpg# _dbcount;} when} '_pwpage' ><
{_fgood {_pwpage} when} _pwcopy$
{_pwfull@ _pwtoid@ _pwfromid# {00000010~_pwfull~} _pwparts@ 1 _pwchanges# _pwfromid~ {~_pwtoid~} _pwemit} '_pwreplace' ><
{_prtx~ inc _dbtx# _dbtx~ 2 mod _dbslot# _dbinit {} _pwplan@
 {~_prmeta~} 56 4 bytepart levalue _dbtotal#
 {~_prmeta~} 64 4 bytepart levalue _pwmove _dbroot#
 0 _arroot# 0 _arrefs# _prspan~ 2 div _pwcopy \&&&
 _fgood {_dbfinish _dbout 0 _pwlist \[l]
 _prlist~ _dbpg~ {~_pwlist~} _pwreplace
 _prslot~ _dbslot~ {~_dbmeta~} _pwreplace
 {~_prpath~} {~_prguard~} 4096 {~_pwplan~} batchbytes
 {_pwwritten# _dbtx~ _pwtxn#} {_ffail} if} when} '_pwsave' ><
{A direct shared write copies only the selected leaf. Stable logical
 child IDs leave all ancestors and siblings untouched.} //
{_prtx~ inc _dbtx# _dbtx~ 2 mod _dbslot# {} _pwplan@ {} _pwparts@ 0 _pwchanges#
 _prleafphys~ 2 mod 0 eq {_prleafphys~ inc} {_prleafphys~ dec} if _pwnew#
 _pwvaluepos~ {~_pwvalue~} _pwedit
 0 {~_fraw~} 4 4092 bytepart crc32 le32 _pwedit
 _prleafphys~ _pwnew~ _pwemit
 _prleafid~ 2 sub 6 mul 36 add _pwentry#
 {~_prchecks~} 36 _pwentry~ 36 sub bytepart _pwbefore@
 _prspan~ 6 mul 36 add _pwendlist# _pwentry~ 12 add _pwafterpos#
 {~_prchecks~} _pwafterpos~ _pwendlist~ _pwafterpos~ sub bytepart _pwafter@
 _pwnew~ _dbid _pwptr@ {~_fraw~} 0 4 bytepart _pwcrc@
 _dbinit {~_pwbefore~~_pwptr~~_pwcrc~~_pwafter~} _dbchecks@
 _prspan~ 2 div _dbcount# _prspan~ 2 add _dbpg#
 {~_prmeta~} 56 4 bytepart levalue _dbtotal#
 {~_prmeta~} 64 4 bytepart levalue _dbroot#
 {~_prmeta~} 72 4 bytepart levalue _arroot#
 {~_prmeta~} 80 4 bytepart levalue _arrefs#
 _fgood {_dbfinish _dbout 0 _pwlist \[l]
 _prlist~ _dbslot~ 2 add {~_pwlist~} _pwreplace
 _prslot~ _dbslot~ {~_dbmeta~} _pwreplace
 {~_prpath~} {~_prguard~} 4096 {~_pwplan~} batchbytes
 {_pwwritten# _dbtx~ _pwtxn# _dbcount~ dec _pwshared#} {_ffail} if} when} '_pwshare' ><
{_pwexpect@ _pwvalue@ _pwkey@ _pwpath@ 0 _pwwritten# 0 _pwtxn# 0 _pwshared#
 {~_pwpath~} {~_pwkey~} flatpeekb drop
 _fgood {_prtx~ {~_pwexpect~} ne {{stale-transaction} _ffail} when
 _prtx~ 4294967295 ge {{transaction-limit} _ffail} when
 _shactive~ 1 eq
 {{~_dbdata~} 0 1 bytepart 00 differ {{requires-inline-value} _ffail} when}
 {_arlen~ 0 ne {_arx~ 1 eq} unless {{requires-inline-tree} _ffail} when} if
 _ftype~ 1 eq {{requires-inline-tree} _ffail} when} when
 _fgood {{~_pwvalue~} bytelen _pwwidth@
 {{~_fv~} bytelen {~_pwwidth~} ne {{width-changed} _ffail} when}
 {{invalid-value} _ffail} if} when
 _fgood {_prid~ _pwleaf# _fc~ {~_pwwidth~} sub _pwvaluepos# _shactive~ 1 eq {_pwshare} {_pwsave} if} when _fgood} '_pwpoke' ><
{4 \( _pwpoke \)} 'flatpokeb' ><
{4 \( _pwarg@ asbytes _pwtext@ asbytes {~_pwtext~} {~_pwarg~} _pwpoke \)} 'flatpoke' ><
{0 \( _pwwritten~ \)} 'flatpokewritten' ><
{0 \( _pwshared~ \)} 'flatpokeshared' ><
{0 \( _pwtxn~ \)} 'flatpoketxn' ><
{Structural replacements use scratch lists and a guarded disk image.
 The active workspace keeps its keys, edits, cursor and checkpoint.} //
{_uplo~ _uphi~ lt {_uplo~ _uphi~ add _upsum#
 _upsum~ _upsum~ 2 mod sub 2 div _upmid#
 _fnewk _upmid~ _upkey \[l]
 {~_upkey~} {~_pwkey~} byteorder 0 lt {_upmid~ inc _uplo#} {_upmid~ _uphi#} if} when} _upseek$
{0 _uplo# _dbtotal~ _uphi# 12 _upseek \&&&
 _uplo~ _dbtotal~ lt {_fnewk _uplo~ _upkey \[l] {~_upkey~} {~_pwkey~} byteorder 0 eq} when
 {{~_pwvalue~} _fnewv _uplo~ \l=} {{missing} _ffail} if} '_upset' ><
{{~_pwpath~} 0 0 readbytes {_dbinput@} {_ffail} if
 _fgood {{~_dbinput~} bytelen _uplength#
 _uplength~ 4096 mod 0 ne {_dbbad} when _uplength~ 540672 gt {_dbbad} when
 {~_dbinput~} 0 8192 bytepart {~_prguard~} differ {{file-changed} _ffail} when} when
 _fgood {_uplength~ 4096 div _dbextent# _prtx~ _dbtx# _dbtry} when
 _fgood {_upset} when
 _fgood {{~_fbase~} _upbase@ _dbkeep~ _upkeep#
 {~_dbinput~} _fbase@ _dbsizein~ _dbkeep# _dbspan~ _sholdcount#
 0 _shloading# _prtx~ inc _dbtx# _dbbuild
 _fgood {_shpublish} when
 {~_upbase~} _fbase@ _upkeep~ _dbkeep# {} _upbase@} when
 _fgood {{~_pwpath~} {~_dbinput~} {~_dbfile~}
 {~_dbfile~} bytelen _uplength~ eq
 {4096 _dbslot~ patchbytes {_pwwritten#} {_ffail} if}
 {publishbytes {drop {~_dbfile~} bytelen 4096 div _pwwritten#} {_ffail} if} if
 _fgood {_dbtx~ _pwtxn# _dbreused~ _pwshared#} when} when} '_uprebuild' ><
{With no arena a resized value can stay on the same leaf. Repack
 its slot directory and canonical length fields using the tree encoder.} //
{_fnewk \l- _fnewv \l- 1 _freading# _fcheck 0 _freading#
 _fgood {_fnum~ _dbtotal# _upset} when
 _fgood {0 _dbslot# 0 _shloading# 0 _sholdcount# _dbinit
 {_fnewk} _dbkeylist@ {_dbvals} _dbvallist@ _dbvals \l-
 0 _dbbranch# 0 _dbfirst# _dbtotal~ _dbend#
 _dbtotal~ _dbencodeone \&&& _dbnode
 _dbsplit~ 1 eq {_fstart _uprebuild}
 {_fgood {_dbout 0 _pwvalue \[l] 0 _pwvaluepos# _pwshare} when} if} when} '_upresize' ><
{_pwexpect@ _pwvalue@ _pwkey@ _pwpath@ 0 _pwwritten# 0 _pwtxn# 0 _pwshared#
 {~_pwpath~} {~_pwkey~} flatpeekb drop
 _fgood {_shactive~ 1 ne {{requires-shared} _ffail} when
 _prtx~ {~_pwexpect~} ne {{stale-transaction} _ffail} when
 _prtx~ 4294967295 ge {{transaction-limit} _ffail} when} when
 _fgood {{~_pwvalue~} bytelen _pwwidth@
 {{~_pwwidth~} 65535 gt {{value-too-long} _ffail} when} {{invalid-value} _ffail} if} when
 _fgood {{~_dbdata~} 0 1 bytepart 00 same {{~_fv~} bytelen {~_pwwidth~} eq} when
 {_fc~ {~_pwwidth~} sub _pwvaluepos# _pwshare}
 {0 _dbfast# 0 _findex#
 _arlen~ 0 eq {{~_pwwidth~} 1000 lt} when {_upresize} {_uprebuild} if} if} when _fgood} '_upwrite' ><
{4 \( _upwrite \)} 'flatupdateb' ><
{4 \( _pwarg@ asbytes _pwtext@ asbytes {~_pwtext~} {~_pwarg~} _upwrite \)} 'flatupdate' ><
\)
