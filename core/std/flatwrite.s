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
{_pwexpect@ _pwvalue@ _pwkey@ _pwpath@ 0 _pwwritten# 0 _pwtxn#
 {~_pwpath~} {~_pwkey~} flatpeekb drop
 _fgood {_prtx~ {~_pwexpect~} ne {{stale-transaction} _ffail} when
 _prtx~ 4294967295 ge {{transaction-limit} _ffail} when
 _arlen~ 0 ne {_arx~ 1 eq} unless {{requires-inline-tree} _ffail} when
 _ftype~ 1 eq {{requires-inline-tree} _ffail} when} when
 _fgood {{~_pwvalue~} bytelen _pwwidth@
 {{~_fv~} bytelen {~_pwwidth~} ne {{width-changed} _ffail} when}
 {{invalid-value} _ffail} if} when
 _fgood {_prid~ _pwleaf# _fc~ {~_pwwidth~} sub _pwvaluepos# _pwsave} when _fgood} '_pwpoke' ><
{4 \( _pwpoke \)} 'flatpokeb' ><
{4 \( _pwarg@ asbytes _pwtext@ asbytes {~_pwtext~} {~_pwarg~} _pwpoke \)} 'flatpoke' ><
{0 \( _pwwritten~ \)} 'flatpokewritten' ><
{0 \( _pwtxn~ \)} 'flatpoketxn' ><
\)
