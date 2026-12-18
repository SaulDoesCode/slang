{std/flatsdb.s  FLATSDB2 v11, KEYS, ARENA and REFS trees.
 Each slot owns alternate page IDs so a commit never reuses pages
 still referenced by the preceding transaction.} //
0 \( _flatsdb.s~ 1 \= \) <-?
0 \( 1 _flatsdb.s#
std/flats.s.
{le32 _dblow@ {~_dblow~00000000}} '_dbid' ><
{_dbkind@ _dbpayload@
 {~_dbkind~0000000000000000000000~_dbpayload~} 4092 padbytes _dbbytes@
 {~_dbbytes~} crc32 le32 _dbcrc@ {~_dbcrc~~_dbbytes~}} '_dbseal' ><
{{database-full} _ffail} '_dbfull' ><
{_dbout \l- 0 _dbcount# {} _dbchecks@ _dbslot~ 2 add _dbpg#} '_dbinit' ><
{_dbout \l _dbpg~ _dbid _dbpid@
 {~_dbchecks~~_dbpid~~_dbcrc~} _dbchecks@
 _dbcount; _dbpg~ 2 add _dbpg# _dbcount~ 64 gt {_dbfull} when} '_dbemit' ><

{Overflow chains hold literal record bytes including tag zero.} //
{_dbremain~ 4072 min _dbtake#
 _dbremain~ _dbtake~ sub _dbremain#
 _dbremain~ 0 gt {_dbpg~ 2 add} {0} if _dbid _dblink@
 {~_dbrec~} _dboff~ _dbtake~ bytepart _dbchunk@
 {~_dblink~~_dbchunk~} 04 _dbseal _dbemit
 _dboff~ _dbtake~ add _dboff#} '_dbchunkwrite' ><
{_dbpg~ _dbid _dbhead@ _dbsize~ _dbid _dblength@
 0 _dboff# _dbsize~ _dbremain#
 {_dbremain~ 0 gt} {_dbchunkwrite} while
 {01~_dblength~~_dbhead~}} '_dbspill' ><
{{} _dbrec@ _arlen~ 0 gt {_arrows n~ _dbrec \[l]} when
 {~_dbrec~} {} same {_fnewv n~ _dbv \[l] {00~_dbv~} _dbrec@} when
 {~_dbrec~} bytelen _dbsize#
 _dbsize~ 1000 gt {_dbspill}
 {_dbsize~ 2 mul var14 _dbtag@ {~_dbtag~~_dbrec~}} if _dbvals \l} '_dbencode' ><
{_fgood {_dbencode} when} _dbencodeone$

{Use an uncompressed upper bound for splits. Compress each finished
 leaf and its parent separately. Separators are right-child minima.} //
{{~_dbkeylist~}} '_dbkeys' ><
{{~_dbvallist~}} '_dbvalues' ><
{_dbkeys _dbfirst~ _dblo \[l] _dbkeys _dbend~ dec _dbhi \[l]
 {~_dblo~} {~_dbhi~} commonbytes 255 min _dbprefix#
 {~_dblo~} 0 _dbprefix~ bytepart _dbpre@} '_dbcommon' ><
{_dbfirst~ n~ add _dbj#
 _dbkeys _dbj~ _dbk \[l] _dbvalues _dbj~ _dbv \[l]
 {~_dbk~} bytelen _dbprefix~ sub _dbsuffix#
 _dbsuffix~ var14 _dbvarwidth@ {~_dbk~} _dbprefix~ _dbsuffix~ bytepart _dbpart@
 _dbpos~ le16 _dbentry@ {~_dbdir~~_dbentry~} _dbdir@
 {~_dbvarwidth~~_dbpart~~_dbv~} _dbrow@
 {~_dbbody~~_dbrow~} _dbbody@ {~_dbrow~} bytelen _dbpos~ add _dbpos#} _dbpack$
{_dbend~ _dbfirst~ sub _dbn# 0 _dbprefix# {} _dbpre@
 _dbn~ 1 gt {_dbcommon} when
 _dbbranch~ 1 eq {{~_dbkid0~} _dbextra@ 0b _dbtype@} {{} _dbextra@ 0a _dbtype@} if
 _dbn~ 2 mul 3 add _dbprefix~ add _dbbranch~ 8 mul add _dbpos#
 {} _dbbody@ {} _dbdir@ _dbn~ _dbpack \&&&
 0 _dbsplit# _dbpos~ 4080 gt {1 _dbsplit# _dbbranch~ 0 eq {_dbfull} when}
 {_dbprefix~ le8 _dbplen@ _dbn~ le16 _dbnum@
 {~_dbplen~~_dbnum~~_dbextra~~_dbpre~~_dbdir~~_dbbody~} {~_dbtype~} _dbseal _dbemit} if} '_dbnode' ><
{_dbpg~ _dbid _dbchild@
 _dbleaves~ 0 eq {{~_dbchild~} _dbkid0@ _dbpg~ _dbroot#}
 {_fnewk _dbfirst~ _dbmin \[l] {~_dbmin~} _dbsep \l {~_dbchild~} _dbkids \l} if
 _dbend~ _dbends \l _dbleaves; _dbnode _dbend~ _dbfirst# 3 _dbused#} '_dbleaf' ><
{_fnewk n~ _dbk \[l] _dbvals n~ _dbv \[l]
 {~_dbk~} bytelen {~_dbv~} bytelen add 4 add _dbcost#
 _dbused~ _dbcost~ add 4080 gt {_dbleaf} when
 _dbused~ _dbcost~ add _dbused# _dbend;} '_dbfit' ><
{_fgood {_dbfit} when} _dbfitone$
{Branch levels append their separators after the leaf directory.
 First try the full prefix-compressed parent to preserve older images.
 Four children always fit with maximum length keys. Never leave a
 singleton group at the end of a level.} //
{_dbremain~ 5 eq {3} {_dbremain~ 4 min} if _dbgroup#
 _dbfirst~ _dbgroup~ add dec _dbend#
 _dbremain~ _dbwidth~ eq
 {_dbpg~ _dbid _dbnextkid@}
 {_dbsep _dbfirst~ dec _dbmin \[l] {~_dbmin~} _dbsep \l
  _dbkids _dbfirst~ dec _dbkid0 \[l] _dbpg~ _dbid _dbkids \l} if
 _dbnode _dbgroups; _dbremain~ _dbgroup~ sub _dbremain#
 _dbend~ inc _dbfirst#} '_dbgroupwrite' ><
{_dbwidth~ _dbremain# 0 _dbgroups#
 {_dbremain~ 0 gt} {_dbgroupwrite} while
 _dbbase~ _dbwidth~ add dec _dbbase# _dbgroups~ _dbwidth#
 {~_dbnextkid~} _dbkid0@} '_dbdivide' ><
{_dbbase~ _dbfirst# _dbbase~ _dbwidth~ add dec _dbend#
 _dbpg~ _dbroot# _dbnode
 _dbsplit~ 1 eq {_dbdivide} {0 _dbwidth#} if} '_dblevel' ><
{1 _dbbranch# 0 _dbbase# _dbleaves~ _dbwidth#
 {_dbsep} _dbkeylist@ {_dbkids} _dbvallist@
 {_dbwidth~ 1 gt} {_dblevel} while} '_dbparents' ><
{{_fnewk} _dbkeylist@ {_dbvals} _dbvallist@
 0 _dbbranch# 0 _dbfirst# 0 _dbend# 3 _dbused# 0 _dbleaves#
 0 _findex# _dbends \l- _dbsep \l- _dbkids \l- _dbvals \l-
 _dbtotal~ _dbencodeone \&&& _fgood {_dbtotal~ _dbfitone \&&&} when
 _fgood {_dbleaf} when
 _fgood {_dbleaves~ 1 gt {_dbparents} when} when} '_dbtree' ><

{Packed profile. Group values by descending size so smaller records
 can borrow any matching range in data already stored. One segment
 per pooled value. REFS counts every chunk touched, even on reuse.} //
{0 _arlen# 0 _arroot# 0 _arrefs# 0 _archunks# 0 _arsaved#
 {} _arbuf@ _arrows \l- _arcounts \l- _arids \l- _arpages \l- _arhits \l-} '_arinit' ><
{_arfrom~ n~ add _ari# _arcounts _ari~ _arc \[l]
 _arc~ inc _arcounts _ari~ \l=} _artouch$
{_aroff~ _aroff~ 4080 mod sub 4080 div _arfrom#
 _aroff~ _arsize~ add dec _arlast#
 _arlast~ _arlast~ 4080 mod sub 4080 div _arfrom~ sub inc _artouch \&&&} '_arcount' ><
{_arlen~ _aroff# _arlen~ _arsize~ add _arlen#
 _arlen~ 248880 gt {_dbfull}
 {{~_arbuf~~_arval~} _arbuf@} if} '_arappend' ><
{{~_arbuf~} {~_arval~} findbytes _aroff#
 _arlogical~ _arsize~ add _arlogical# _arlogical~ 4194304 gt {_dbfull} when
 _aroff~ 0 lt {_arappend} {_arsaved~ _arsize~ add _arsaved#} if
 _fgood {_arsize~ var21 _arwidth@ _aroff~ var21 _araddr@
 {01~_arwidth~01~_araddr~~_arwidth~04} _arrows _aritem~ \l=
 _arcount} when} '_arstore' ><
{_fgood {n~ _aritem# _fnewv _aritem~ _arval \[l]
 {~_arval~} bytelen _arsize#
 _arsize~ _arlow~ ge {_arsize~ _arhigh~ lt {_arstore} when} when} when} _arvisit$
{_arhigh@ _arlow# _dbtotal~ _arvisit \&&&} '_arclass' ><
{{} _arrows \l} _arempty$
{0 _arcounts \l} _arzero$
{n~ _aridx# _aridx~ 4080 mul _arstart#
 {~_arbuf~} _arstart~ _arlen~ _arstart~ sub 4080 min bytepart _archunk@
 _aridx~ le8 _arbyte@ {00000000000000~_arbyte~} _arids \l
 _dbpg~ _dbid _arpage@ {10~_arpage~} _arpages \l
 _arcounts _aridx~ _arc \[l] _arc~ _dbid _arref@ {10~_arref~} _arhits \l
 {~_archunk~} 05 _dbseal _dbemit} _archunkout$
{_arlen~ dec _arlast# _arlast~ _arlast~ 4080 mod sub 4080 div inc _archunks#
 _archunks~ _archunkout \&&&
 {_arids} _dbkeylist@ 0 _dbbranch# 0 _dbfirst# _archunks~ _dbend#
 _dbpg~ _arroot# {_arpages} _dbvallist@ _dbnode
 _dbpg~ _arrefs# {_arhits} _dbvallist@ _dbnode} '_arwrite' ><
{0 _arlogical# _dbtotal~ _arempty \&&& 61 _arzero \&&&
 4080 65536 _arclass 1000 4080 _arclass 256 1000 _arclass
 _fgood {_arlen~ 0 gt {_arwrite} when} when} '_arplan' ><

{One commit-list page covers this bounded snapshot.} //
{_dbtx~ _dbid _dbt@ _dbcount~ le32 _dbentries@
 {0000000000000000~_dbt~~_dbentries~~_dbchecks~} 08 _dbseal _dbout \l
 _dbpg~ _dbid _dblist@ _dbpg~ inc _dbid _dbpages@
 _dbroot~ _dbid _dbr@ _dbtotal~ _dbid _dbitems@
 _arlen~ _dbid _arbytes@ _arroot~ _dbid _artable@ _arrefs~ _dbid _arrefsroot@
 {464c4154534442320b00000000100000~_dbt~~_dbpages~~_arbytes~~_dbitems~~_dbr~~_artable~~_arrefsroot~} 152 padbytes _dbhdr@
 {~_dbhdr~0100000000000000} 184 padbytes _dbhdr@
 {~_dbhdr~~_dblist~} 01 _dbseal _dbmeta@} '_dbfinish' ><
{_dbinit _arinit _arpack~ 1 eq {_arplan} when _fgood {_dbtree} when _fgood {_dbfinish} when} '_dbbuild' ><
{_fkeys n~ _dbk \[l] _fvalues n~ _dbv \[l]
 {~_dbk~} _fnewk \l {~_dbv~} _fnewv \l} _dbcopy$
{_fnewk \l- _fnewv \l- _fn~ _dbtotal# _fn~ _dbcopy \&&&} '_dbsnapshot' ><
{0 \( flatnew 1 _fwide# 0 _dbtxn# 0 _dbkeep# 0 _dbpool# 0 _dbsaving# _fgood \)} 'flatdbnew' ><

{0 \( flatdbnew 1 _dbpool# _fgood \)} 'flatdbpacked' ><
{0 \( _fstart _fwide~ 1 eq {1 _dbpool#} {{use-flatdbnew} _ffail} if _fgood \)} 'flatdbpack' ><
{0 \( _fwide~ 1 eq {_dbsaving~} {0} if \)} 'flatdbsaved' ><
{_arsaved~ _dbsaving# _arpack~ _dbpool#} '_ardone' ><
{Keep only the preceding snapshot and the new one. The file is
 published under the same compare-and-replace lock as a single leaf.} //
{n~ 2 lt {{~_dbmeta~}} {_dbout _dbindex~ _dbpage \[l] _dbindex; {~_dbpage~}} if} '_dbfresh' ><
{n~ _dbkeep~ lt {{~_fbase~} n~ 4096 mul 4096 bytepart} {{} 4096 padbytes} if} '_dbold' ><
{n~ 2 mod _dbslot~ eq {_dbfresh} {_dbold} if _dbpage@
 {~_dbfile~~_dbpage~} _dbfile@} _dbmerge$
{0 _dbindex# {} _dbfile@ _dbpg~ inc _dbkeep~ max _dbmerge \&&&
 {~_fwhere~} {} same {{~_dbfile~} _fbase@} {{~_dbfile~} _fwrite} if
 _fgood {_dbleaves~ 1 gt {1 _findex#} when _ardone _dbtx~ _dbtxn# _dbpg~ inc _dbkeep#} when} '_dbpublish' ><
{_fstart _fwide~ 1 ne {{use-flatdbnew} _ffail} when
 _dbtxn~ 4294967295 ge {{transaction-limit} _ffail} when
 _fgood {_dbtxn~ inc _dbtx# _dbtx~ 2 mod _dbslot# _dbpool~ _arpack# _dbsnapshot _dbbuild
 _fgood {_dbpublish} when} when _fgood} '_dbsave' ><
{1 \( _fwhere@ {-} _fexpected@ {~_fwhere~} {} same {{invalid-path} _ffail} {_dbsave} if _fgood \)} 'flatdbcreate' ><
{0 \( {~_fpath~} _fwhere@ {~_fbase~} _fexpected@ _dbsave \)} 'flatdbcommit' ><
{0 \( _fwide~ 1 eq {_dbtxn~} {0} if \)} 'flatdbtxn' ><

{Decode into scratch lists. Only install a snapshot after reproducing
 its complete page set, including separators, links and commit CRCs.} //
{{invalid-database} _ffail} '_dbbad' ><
{_dbat# _dbat~ _dbextent~ lt
 {{~_dbinput~} _dbat~ 4096 mul 4096 bytepart}
 {_dbbad {}} if} '_dbread' ><
{A valid foreign meta must never be mistaken for a torn write.
 Reject other versions, unsupported tables and wider counters.} //
{{unsupported-database} _ffail} '_dbforeign' ><
{{~_dbm~} 4 28 bytepart {010000000000000000000000464c4154534442320b00000000100000} differ {_dbforeign} when
 {~_dbm~} 36 4 bytepart {00000000} differ {_dbforeign} when
 {~_dbm~} 44 4 bytepart {00000000} differ {_dbforeign} when
 {~_dbm~} 52 4 bytepart {00000000} differ {_dbforeign} when
 {~_dbm~} 68 4 bytepart {00000000} differ {_dbforeign} when
 {~_dbm~} 48 4 bytepart levalue _arlen#
 _arlen~ 248880 gt {_dbforeign} when
 _arlen~ 0 eq {{~_dbm~} 72 16 bytepart {} 16 padbytes differ {_dbforeign} when}
 {_arlen~ dec _arlast# _arlast~ _arlast~ 4080 mod sub 4080 div inc 2 mul _dbwhich~ add 2 add _arroot#
 _arroot~ _dbid _archeck@ _arroot~ 2 add _dbid _archeck2@
 {~_dbm~} 72 16 bytepart {~_archeck~~_archeck2~} differ {_dbforeign} when} if
 {~_dbm~} 88 80 bytepart {} 80 padbytes differ {_dbforeign} when
 {~_dbm~} 168 32 bytepart {01} 32 padbytes differ {_dbforeign} when
 {~_dbm~} 204 3892 bytepart {} 3892 padbytes differ {_dbforeign} when
 {~_dbm~} 32 4 bytepart levalue} '_dbprofile' ><
{_dbwhich# _dbwhich~ _dbread _dbm@
 {~_dbm~} 4 4092 bytepart crc32 {~_dbm~} 0 4 bytepart levalue eq
 {_dbprofile} {0} if} '_dbversion' ><
{_dbcur~ _dbread _dbover@
 _dbrest~ 4072 min _dbamount#
 {~_dbover~} 24 _dbamount~ bytepart _dbpiece@
 {~_dbdata~~_dbpiece~} _dbdata@
 _dbcur~ 2 add _dbcur# _dbrest~ _dbamount~ sub _dbrest#} '_dbpiecein' ><
{4 _ftake levalue _dbrest# 4 _ftake drop
 4 _ftake levalue _dbcur# 4 _ftake drop
 _dbrest~ 1000 le {_dbbad} when _dbrest~ 65536 gt {_dbbad} when
 {} _dbdata@ {_fgood {_dbrest~ 0 gt} when} {_dbpiecein} while} '_dbfollow' ><
{Read the address from one tag-1 segment. Re-encoding checks the
 declared count, length, orientation, offsets and reference tables.} //
{{~_dbdata~} _arpos~ _arfield~ add 1 bytepart levalue 128 ge
 {_arfield;} when} '_armore' ><
{0 _arfield# _armore _arfield~ 1 eq {_armore} when _arfield;
 {~_dbdata~} _arpos~ _arfield~ bytepart unvar21 _arvalnum@
 {{~_arvalnum~}} {_dbbad 0} if} '_arnum' ><
{1 _arpos# _arnum _arsize# _arfield~ 2 add _arpos# _arnum _aroff#
 _arsize~ 256 lt {_dbbad} when _arsize~ 65535 gt {_dbbad} when
 _arlogical~ _arsize~ add _arlogical# _arlogical~ 4194304 gt {_dbbad} when
 _fgood {{~_arbuf~} _aroff~ _arsize~ bytepart _fv@ {_dbbad} unless} when} '_arsegment' ><
{n~ 2 mul 2 add _dbslot~ add _dbread 16 4080 bytepart _archunk@
 {~_arbuf~~_archunk~} _arbuf@} _archunkin$
{0 _arskip# 0 _arlogical# {} _arbuf@
 {~_dbm~} 48 4 bytepart levalue _arlen# 0 _arpack#
 _arlen~ 0 gt {1 _arpack#
 _arlen~ dec _arlast# _arlast~ _arlast~ 4080 mod sub 4080 div inc _archunks#
 _archunks~ 2 add _arskip#
 _arskip~ _dbspan~ ge {_dbbad} when
 _fgood {_archunks~ _archunkin \&&&} when} when} '_arload' ><
{_ftype~ 1 eq {_dbfollow}
 {_ftype~ 2 mod 0 ne {_dbbad} when _ftype~ 2000 gt {_dbbad} when
  _ftype~ 2 div _ftake _dbdata@} if
 {} _fv@ _fgood {{~_dbdata~} 0 1 bytepart {00} same
 {{~_dbdata~} 1 {~_dbdata~} bytelen dec bytepart _fv@} {_arpack~ 1 eq {_arsegment} {_dbbad} if} if} when} '_dbrecord' ><
{_dbtotal~ 0 gt {_fnewk _dbtotal~ dec _dbprev \[l]} when
 _fcheck _fgood {_dbtotal~ _fnum~ add 4095 gt {_dbbad} when} when
 _fgood {_dbtotal~ 0 gt {_fnewk _dbtotal~ _dbg \[l]
 {~_dbprev~} {~_dbg~} byteorder -1 ne {_dbbad} when} when
 _dbtotal~ _fnum~ add _dbtotal#} when} '_dbleafin' ><
{_fgood {n~ _arskip~ add 2 mul 2 add _dbslot~ add _dbread _fraw@
 {~_fraw~} 4 1 bytepart 0a same {_dbleafin} when} when} _dbextract$
{_fgood {_dbout n~ _dbtest \[l] n~ 2 mul 2 add _dbslot~ add _dbread
 {~_dbtest~} differ {_dbbad} when} when} _dbverify$
{_fnewk \l- _fnewv \l- 0 _dbtotal# 1 _freading#
 _arload _fgood {_dbspan~ _arskip~ sub _dbextract \&&&} when 0 _freading#
 _fgood {_dbbuild} when
 _fgood {{~_dbmeta~} {~_dbm~} differ {_dbbad} when} when
 _fgood {_dbcount~ inc _dbverify \&&&} when} '_dbdecode' ><
{_fstart _dbtx~ 2 mod _dbslot# _dbslot~ _dbread _dbm@
 {~_dbm~} 40 4 bytepart levalue _dbsizein#
 _dbsizein~ _dbextent~ gt {_dbbad} when
 _dbsizein~ _dbslot~ sub 3 sub _dbspan#
 _dbspan~ 2 lt {_dbbad} when _dbspan~ 128 gt {_dbbad} when
 _dbspan~ 2 mod 0 ne {_dbbad} when
 _fgood {_dbspan~ 2 div _dbspan# _dbdecode} when} '_dbtry' ><
{0 _dbversion _dbeven# 1 _dbversion _dbodd#
 _dbeven~ 2 mod 0 ne {0 _dbeven#} when
 _dbodd~ 2 mod 1 ne {0 _dbodd#} when
 _dbeven~ _dbodd~ max _dbtx#
 _fgood {_dbtx~ 0 gt {_dbtry
 _fgood {} {_dbeven~ _dbodd~ min _dbtx# _dbtx~ 0 gt {_dbtry} when} if} {_dbbad} if} when} '_dbchoose' ><
{_dbinput@ _fstart {~_dbinput~} bytelen _dblen@
 {{~_dblen~} 4096 mod 0 ne {_dbbad} when
 {~_dblen~} 4096 div _dbextent# _dbextent~ 5 lt {_dbbad} when
 _dbextent~ 132 gt {_dbbad} when} {_dbbad} if
 _fgood {{~_dbinput~} 0 {~_dblen~} bytepart _dbinput@ _dbchoose} when _fgood {_fclear 1 _fwide# _dbtotal~ _fn# _fn~ _finstall \&&&
 _dbleaves~ 1 gt {1 _findex#} when _ardone _dbtx~ _dbtxn# _dbpg~ inc _dbkeep# {~_dbinput~} _fbase@} when _fgood} '_dbload' ><
{0 \( _fstart _fwide~ 1 eq {{~_fbase~} {} differ} when
 {{~_fbase~}} {{no-checkpoint} _ffail {}} if _fgood \)} 'flatdbimage' ><
{1 \( _dbload {{} _fpath@} when _fgood \)} 'flatdbload' ><
{1 \( _fwhere@ _fstart {~_fwhere~} 0 0 readbytes
 {_dbload {{~_fwhere~} _fpath@} when} {_ffail} if _fgood \)} 'flatdbopen' ><
{0 \( _fwide~ 1 eq
 {_dbtxn~ 0 eq {_dbpool~ 1 eq {flatdbpacked} {flatdbnew} if} {{~_fbase~} _dbload} if}
 {{use-flatrollback} _ffail} if _fgood \)} 'flatdbrollback' ><
\)
