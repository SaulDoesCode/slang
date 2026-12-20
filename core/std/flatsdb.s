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
{Shared format. Logical pages 2,4,... map to physical pairs 4/5,6/7,...
 Commit lists live at 2 and 3. A generation selects one copy per pair.} //
{_shlogical# {~_shlist~} _shlogical~ 2 sub 6 mul 36 add 8 bytepart _shentry@
 {~_shentry~} 0 4 bytepart levalue _shphys#
 _shphys~ _shlogical~ 2 add lt {_dbbad} when
 _shphys~ _shlogical~ 3 add gt {_dbbad} when
 {~_shentry~} _shphys~ _dbid differ {_dbbad} when _shphys~} '_shresolve' ><
{_dbpg~ 2 add _shdest#
 _dbcount~ _sholdcount~ lt
 {_dbpg~ _shresolve _shdest#
 {~_fbase~} _shdest~ 4096 mul 4096 bytepart {~_shimage~} same
 {_dbreused;} {_shdest~ 2 mod 0 eq {_shdest;} {_shdest:} if} if} when
 _shdest~} '_shchoose' ><
{_shactive~ 1 eq
 {_shimage@ {~_shimage~} _dbout \l
 _shloading~ 1 eq {_dbpg~ _shresolve} {_shchoose} if}
 {_dbout \l _dbpg~} if _dbid _dbpid@
 {~_dbchecks~~_dbpid~~_dbcrc~} _dbchecks@
 _dbcount; _dbpg~ 2 add _dbpg# _dbcount~ 64 gt {_dbfull} when} '_dbemit' ><

{Overflow chains hold literal record bytes including tag zero.} //
{_dbremain~ 4072 min _dbtake#
 _dbremain~ _dbtake~ sub _dbremain#
 _dbremain~ 0 gt {_dbpg~ 2 add} {0} if _dbid _dblink@
 {~_dbrec~} _dboff~ _dbtake~ bytepart _dbchunk@
 {~_dblink~~_dbchunk~} 04 _dbseal _dbemit
 _dboff~ _dbtake~ add _dboff#} '_dbchunkwrite' ><
{0 _dbsimple# _dbpg~ _dbid _dbhead@ _dbsize~ _dbid _dblength@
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
 _shleaf~ 1 eq {_dbsuffix~ 32 ge} when
 {_arkeys _dbj~ _dbpart \[l] {~_dbpart~} bytelen 1024 add var14 _dbvarwidth@}
 {_dbsuffix~ var14 _dbvarwidth@ {~_dbk~} _dbprefix~ _dbsuffix~ bytepart _dbpart@} if
 _dbpos~ le16 _dbentry@ {~_dbdir~~_dbentry~} _dbdir@
 {~_dbvarwidth~~_dbpart~~_dbv~} _dbrow@
 {~_dbbody~~_dbrow~} _dbbody@ {~_dbrow~} bytelen _dbpos~ add _dbpos#} _dbpack$
{_dbend~ _dbfirst~ sub _dbn# 0 _shleaf#
 _shactive~ 1 eq {{~_dbkeylist~} {_fnewk} same} when {1 _shleaf#} when 0 _dbprefix# {} _dbpre@
 _dbn~ 1 gt {_shleaf~ 0 eq} when {_dbcommon} when
 _dbbranch~ 1 eq {{~_dbkid0~} _dbextra@ 0b _dbtype@} {{} _dbextra@ 0a _dbtype@} if
 _dbn~ 2 mul 3 add _dbprefix~ add _dbbranch~ 8 mul add _dbpos#
 {} _dbbody@ {} _dbdir@ _dbn~ _dbpack \&&&
 0 _dbsplit# _dbpos~ 4080 gt {1 _dbsplit# _dbbranch~ 0 eq {_dbfull} when}
 {_dbprefix~ le8 _dbplen@ _dbn~ le16 _dbnum@
 {~_dbplen~~_dbnum~~_dbextra~~_dbpre~~_dbdir~~_dbbody~} {~_dbtype~} _dbseal _dbemit} if} '_dbnode' ><
{Copy a clean leaf from the validated generation. Leaf bytes have
 no child addresses, so they can move unchanged between banks.} //
{_dbleaves~ 2 mul 2 add _dbtxn~ 2 mod add 4096 mul _dbsrc#
 {~_fbase~} _dbsrc~ 4096 bytepart _dbclean@
 {~_dbclean~} 0 4 bytepart _dbcrc@ {~_dbclean~} _dbemit _dbreused;} '_dbreuse' ><
{_dbpg~ _dbid _dbchild@
 _dbleaves~ 0 eq {{~_dbchild~} _dbkid0@ _dbpg~ _dbroot#}
 {_dbkeys _dbfirst~ _dbmin \[l] {~_dbmin~} _dbsep \l {~_dbchild~} _dbkids \l} if
 _dbquick~ 1 eq {_dbdirty _dbleaves~ _dbchanged \[l]
 _dbchanged~ 0 eq {_dbreuse} {_dbnode} if} {_dbend~ _dbends \l _dbnode} if
 _dbleaves; _dbend~ _dbfirst# 3 _dbused#} '_dbleaf' ><
{_fnewk n~ _dbk \[l] _dbvals n~ _dbv \[l]
 {~_dbk~} bytelen _shcost#
 _shactive~ 1 eq {_shcost~ 32 ge} when
 {_arkeys n~ _shdesc \[l] {~_shdesc~} bytelen _shcost#} when
 _shcost~ {~_dbv~} bytelen add 4 add _dbcost#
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
{During v3 verification keep the stored cuts. Resizing one leaf
 need not move keys from its neighbor. Every page is still re-encoded.} //
{_fgood {_shcuts n~ _shend \[l] _shend~ _dbend#
 _dbend~ _dbfirst~ le {_dbtotal~ 0 gt {_dbbad} when} when
 _fgood {_dbleaf} when} when} _shleafin$
{{_fnewk} _dbkeylist@ {_dbvals} _dbvallist@
 0 _dbbranch# 0 _dbfirst# 0 _dbend# 3 _dbused# 0 _dbleaves#
 0 _findex# _dbends \l- _dbsep \l- _dbkids \l- _dbvals \l-
 _dbtotal~ _dbencodeone \&&&
 _shactive~ 1 eq {_shloading~ 1 eq} when
 {_shcuts _shnleaf \#l _shnleaf~ 0 eq {_dbbad} when _shnleaf~ _shleafin \&&&}
 {_fgood {_dbtotal~ _dbfitone \&&&} when _fgood {_dbleaf} when} if
 _fgood {_dbleaves~ 1 gt {_dbparents} when} when} '_dbtree' ><

{_dbends n~ _dbboundary \[l] _dbboundary~ _dbend# _dbleaf} _dbsameleaf$
{_fn~ _dbtotal# _dbleaves~ _dbprevious# 0 _dbleaves# 0 _dbfirst# 0 _dbbranch#
 {_fkeys} _dbkeylist@ {_dbvals} _dbvallist@ _dbsep \l- _dbkids \l-
 _dbprevious~ _dbsameleaf \&&& _dbleaves~ 1 gt {_dbparents} when} '_dbrefresh' ><

{Packed profile. Group values by descending size so smaller records
 can borrow any matching range in data already stored. REFS counts every chunk touched, even on reuse.} //
{0 _arlen# 0 _arroot# 0 _arrefs# 0 _archunks# 0 _arsaved#
 0 _arsqsize# {} _arsquared@ 0 _arcubesize# {} _arcubed@ {} _arbuf@ _arrows \l- _arcounts \l- _arids \l- _arpages \l- _arhits \l-} '_arinit' ><
{_arfrom~ n~ add _ari# _arcounts _ari~ _arc \[l]
 _arc~ inc _arcounts _ari~ \l=} _artouch$
{_arlenpart~ _aroutlen# 0 _arskipbyte#
 _armode~ 512 ge {_armode~ 1024 ge {3} {2} if _arpower#
 _aroff~ _arpower~ mod _arskipbyte# _aroff~ _arskipbyte~ sub _arpower~ div _aroff#
 _arlenpart~ _arskipbyte~ add _arpower~ add dec _arpair#
 _arpair~ _arpair~ _arpower~ mod sub _arpower~ div _arlenpart#} when} '_arsource' ><
{_arsize~ _arlenpart# _arsource
 _aroff~ _aroff~ 4080 mod sub 4080 div _arfrom#
 _aroff~ _arlenpart~ add dec _arlast#
 _arlast~ _arlast~ 4080 mod sub 4080 div _arfrom~ sub inc _artouch \&&&} '_arcount' ><
{_arlen~ _aroff# _arlen~ _arsize~ add _arlen#
 _arlen~ 248880 gt {_dbfull}
 {{~_arbuf~~_arval~} _arbuf@} if} '_arappend' ><
{Index complete KiB blocks from earlier values. A CRC selects one
 candidate. Only exact byte equality permits a reference. Adjacent
 ranges coalesce before recording chunk counts.} //
{-1 _arindex \l} _arblank$
{Modes 0 through 255 apply a constant XOR. Add 256 to reverse.
 The v11 reader understands flags 1, 2, 3. Only FLATSDBX uses 8 and 9.} //
{_armode~ 256 mod _armask#
 _armode~ 512 mod 256 ge {1} {0} if _arrev#
 _armode~ 512 ge {_arrev~ _armode~ 1024 ge {12} {10} if add le8 _artag@ _armask~ le8 _arbyte@ {~_artag~~_arbyte~}}
 {
 _armask~ 0 eq {_arrev~ 1 eq {01} {04} if}
 {_armask~ 255 eq {_arrev~ 2 add le8}
 {_arrev~ 8 add le8 _artag@ _armask~ le8 _arbyte@ {~_artag~~_arbyte~}} if} if} if} '_arflag' ><
{_aroff~ var21 _araddr@ _arsize~ var21 _arwidth@ _arflag _arflags@
 {~_arparts~~_araddr~~_arwidth~~_arflags~} _arparts@ _arn; _arcount} '_arflush' ><
{_arsize~ 0 gt {_armode~ _arnextmode~ eq
 {_armode~ 512 mod 256 lt {_aroff~ _arsize~ add _arhit~ eq {_arhit~ _arbegin~ ne} when}
 {_arhit~ _arstep~ add _aroff~ eq {_arhit~ _aroff# 1 1 eq} when} if} when
 {_arflush 0 _arsize#} unless} when
 _arsize~ 0 eq {_arhit~ _aroff# _arnextmode~ _armode#} when
 _arsize~ _arstep~ add _arsize#} '_arjoin' ><
{Normalize the first byte for the masked block index. A hit must
 still match every byte under the derived mask.} //
{_arhashbuf@ _arx~ 1 eq
 {{~_arhashbuf~} {~_arhashbuf~} 0 1 bytepart levalue viewbytes}
 {{~_arhashbuf~}} if crc32 521 mod _arbucket#} '_arhash' ><
{{~_arbuf~} _arhit~ 1 bytepart {~_artry~} 0 1 bytepart levalue viewbytes levalue
 _artrial~ add _arnextmode#} '_armasked' ><
{_artrial# _arhit~ 0 lt
 {{~_arpiece~} _artrial~ viewbytes _artry@ {~_artry~} _arhash
 _arindex _arbucket~ _arcandidate \[l]
 _arcandidate~ 0 ge {{~_arbuf~} _arcandidate~ 1024 bytepart {~_artry~}
 _arx~ 1 eq {findxor 0 eq {_arcandidate~ _arhit# _armasked} when}
 {same {_arcandidate~ _arhit# _artrial~ _arnextmode#} when} if} when} when} '_artrialblock' ><
{0 _artrialblock _arorient~ 1 eq {256 _artrialblock
 _arx~ 0 eq {255 _artrialblock 511 _artrialblock} when} when} '_arprobe' ><
{_artrial# _arhit~ 0 lt
 {{~_arval~} _artrial~ viewbytes _artry@
 {~_arbuf~} {~_artry~} _arx~ 1 eq
 {findxor _arhit# _arhit~ 0 ge {_armasked} when}
 {findbytes _arhit# _artrial~ _arnextmode#} if} when} '_artrialfull' ><
{_arsqsize~ _arlen~ ne
 {{~_arbuf~} _arsqsize~ _arlen~ _arsqsize~ sub bytepart squarebytes _arsqadd@
 {~_arsquared~~_arsqadd~} _arsquared@ _arlen~ _arsqsize#} when} '_arexpand' ><
{_arcubesize~ _arbegin~ ne
 {{~_arbuf~} _arcubesize~ _arbegin~ _arcubesize~ sub bytepart cubebytes _arcubeadd@
 {~_arcubed~~_arcubeadd~} _arcubed@ _arbegin~ _arcubesize#} when} '_arcube' ><
{_arviewbase~ 512 eq {{~_arsquared~}} {{~_arcubed~}} if} '_arstream' ><
{_arreverse# _arhit~ 0 lt
 {{~_arneedle~} _arreverse~ viewbytes _artry@
 _arstream {~_artry~} findxor _arhit#
 _arhit~ 0 ge {_arstream _arhit~ 1 bytepart {~_artry~} 0 1 bytepart levalue viewbytes levalue
 _arreverse~ add _arviewbase~ add _arnextmode#} when} when} '_arviewprobe' ><
{_arneedle@ {~_arneedle~} bytelen _arneed#
 _arbegin~ 2 mul _arneed~ ge {512 _arviewbase# 0 _arviewprobe 256 _arviewprobe} when
 _shactive~ 1 eq {_arhit~ 0 lt} when {_arbegin~ 3 mul _arneed~ ge} when
 {_arcube 1024 _arviewbase# 0 _arviewprobe 256 _arviewprobe} when} '_arviews' ><
{0 _armode# {~_arbuf~} {~_arval~} findbytes _arhit#
 _arorient~ 1 eq {_arlen~ _arsize~ ge} when {_arhit~ 0 lt} when
 {_arx~ 1 eq {0 _artrialfull 256 _artrialfull}
 {256 _artrialfull 255 _artrialfull 511 _artrialfull} if
 _arhit~ 0 ge {_arnextmode~ _armode#} when} when
 _arsq~ 1 eq {_arhit~ 0 lt} when {_arlen~ 2 _shactive~ add mul _arsize~ ge} when
 {_arlen~ _arbegin# _arexpand {~_arval~} _arviews
 _arhit~ 0 ge {_arnextmode~ _armode#} when} when _arhit~ _aroff#} '_arsearch' ><
{_arlen~ _arhit# _arlen~ _arstep~ add _arlen#
 _arlen~ 248880 gt {_dbfull} {{~_arbuf~~_arpiece~} _arbuf@} if} '_arplace' ><
{_artotal~ _arwalk~ sub 1024 min _arstep#
 {~_arval~} _arwalk~ _arstep~ bytepart _arpiece@ 0 _arnextmode# 0 _arhit# _arhit:
 _arstep~ 1024 eq {_arprobe} when
 _arsq~ 1 eq {_arhit~ 0 lt} when {_arstep~ 256 ge} when
 {{~_arpiece~} _arviews} when
 _arhit~ 0 lt {_arplace} {_arsaved~ _arstep~ add _arsaved#} if
 _fgood {_arjoin} when _arwalk~ _arstep~ add _arwalk#} '_arblock' ><
{_arbegin~ n~ 1024 mul add _arhere#
 {~_arbuf~} _arhere~ 1024 bytepart _arhash
 _arhere~ _arindex _arbucket~ \l=} _arregister$
{_arlen~ _arbegin~ sub _arnew#
 _arnew~ _arnew~ 1024 mod sub 1024 div _arregister \&&&} '_arremember' ><
{_arsq~ 1 eq {_arexpand} when 0 _arsize# 0 _arwalk#
 {_fgood {_arwalk~ _artotal~ lt} when} {_arblock} while} '_arblocks' ><
{_arsearch
 _arlogical~ _arsize~ add _arlogical# _arlogical~ 4194304 gt {_dbfull} when
 _arsize~ _artotal# _arlen~ _arbegin# 0 _arn# {} _arparts@
 _aroff~ 0 lt
 {_arold~ 0 eq {_artotal~ 2048 ge} when {_arblocks} {_arappend} if}
 {_arsaved~ _arsize~ add _arsaved#} if
 _fgood {_arflush _artotal~ var21 _arwidth@ _arn~ le8 _arnumhex@
 {01~_arwidth~~_arnumhex~~_arparts~} _arrows _aritem~ \l=
 _arold~ 0 eq {_arremember} when} when} '_arstore' ><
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
{Pack keys and values in logical key order. A reference always
 names immutable arena bytes, never another row or another reference.} //
{_fnewk n~ _shkey \[l] {~_shkey~} bytelen 32 ge {32 _shmin#} when} _shclass$
{n~ _aritem# _fnewk _aritem~ _arval \[l]
 {~_arval~} bytelen _arsize#
 _arsize~ 32 ge {_arstore _arrows _aritem~ _shrec \[l]
 {~_shrec~} _arkeys \l {} _arrows _aritem~ \l=} {{} _arkeys \l} if
 _fgood {_fnewv _aritem~ _arval \[l] {~_arval~} bytelen _arsize#
 _arsize~ _shmin~ ge {_arstore} when} when} '_shpair' ><
{_fgood {_shpair} when} _shrow$
{_arkeys \l- 1000 _shmin# _dbtotal~ _shclass \&&& _dbtotal~ _shrow \&&&} '_sharena' ><
{_arindex \l- _arold~ 0 eq {521 _arblank \&&&} when
 0 _arlogical# _dbtotal~ _arempty \&&& 61 _arzero \&&&
 _shactive~ 1 eq {_sharena} {_arsq~ 1 eq {256 65536 _arclass} {4080 65536 _arclass 1000 4080 _arclass 256 1000 _arclass} if} if
 _fgood {_arlen~ 0 gt {_arwrite} when} when} '_arplan' ><

{One commit-list page covers this bounded snapshot.} //
{_dbtx~ _dbid _dbt@ _dbcount~ le32 _dbentries@
 {0000000000000000~_dbt~~_dbentries~~_dbchecks~} 08 _dbseal _dbout \l
 _shactive~ 1 eq {_dbtx~ 2 mod 2 add _dbid _dblist@ _dbpg~ 2 add _dbid _dbpages@}
 {_dbpg~ _dbid _dblist@ _dbpg~ inc _dbid _dbpages@} if
 _dbroot~ _dbid _dbr@ _dbtotal~ _dbid _dbitems@
 _arlen~ _dbid _arbytes@ _arroot~ _dbid _artable@ _arrefs~ _dbid _arrefsroot@
 _shactive~ 1 eq {464c41545344425803000000} {_arx~ 1 eq {_arsq~ 1 eq {464c41545344425802000000} {464c41545344425801000000} if} {464c4154534442320b000000} if} if _dbmagic@
 {~_dbmagic~00100000~_dbt~~_dbpages~~_arbytes~~_dbitems~~_dbr~~_artable~~_arrefsroot~} 152 padbytes _dbhdr@
 {~_dbhdr~0100000000000000} 184 padbytes _dbhdr@
 {~_dbhdr~~_dblist~} 01 _dbseal _dbmeta@} '_dbfinish' ><
{0 _dbfast# 0 _dbquick# 0 _dbreused# 1 _dbsimple# _dbinit _arinit _arpack~ 1 eq {_arplan} when _fgood {_dbtree} when _fgood {_dbfinish} when} '_dbbuild' ><
{_fkeys n~ _dbk \[l] _fvalues n~ _dbv \[l]
 {~_dbk~} _fnewk \l {~_dbv~} _fnewv \l} _dbcopy$
{_fnewk \l- _fnewv \l- _fn~ _dbtotal# _fn~ _dbcopy \&&&} '_dbsnapshot' ><
{0 \( flatnew 1 _fwide# 0 _dbtxn# 0 _dbkeep# 0 _dbshared# 0 _dbsq# 0 _dbx# 0 _dbpool# 0 _dbsaving# 0 _dbwrites# 0 _dbhits# _fgood \)} 'flatdbnew' ><

{0 \( flatdbnew 1 _dbpool# _fgood \)} 'flatdbpacked' ><
{0 \( flatdbpacked 1 _dbx# _fgood \)} 'flatdbxor' ><
{0 \( flatdbxor 1 _dbsq# _fgood \)} 'flatdbsquare' ><
{0 \( flatdbsquare 1 _dbshared# _fgood \)} 'flatdbshared' ><
{0 \( _fstart _fwide~ 1 eq {1 _dbpool#} {{use-flatdbnew} _ffail} if _fgood \)} 'flatdbpack' ><
{0 \( _fwide~ 1 eq {_dbsaving~} {0} if \)} 'flatdbsaved' ><
{0 _dbdirty \l} _dbzero$
{0 _dbedited# _shactive~ _dbshared# _arsq~ _dbsq# _arx~ _dbx# _arsaved~ _dbsaving# _arpack~ _arx~ max _dbpool#
 _dbsimple~ _dbfast# _dbpool~ 1 eq {0 _dbfast#} when
 _dbdirty \l- _dbfast~ 1 eq {_dbleaves~ _dbzero \&&&} when} '_ardone' ><
{0 \( _dbwrites~ \)} 'flatdbwritten' ><
{0 \( _dbhits~ \)} 'flatdbreused' ><
{Keep only the preceding snapshot and the new one. The file is
 published under the same compare-and-replace lock as a single leaf.} //
{n~ 2 lt {{~_dbmeta~}} {_dbout _dbindex~ _dbpage \[l] _dbindex; {~_dbpage~}} if} '_dbfresh' ><
{n~ _dbkeep~ lt {{~_fbase~} n~ 4096 mul 4096 bytepart} {{} 4096 padbytes} if} '_dbold' ><
{n~ 2 mod _dbslot~ eq {_dbfresh} {_dbold} if _dbpage@
 {~_dbfile~~_dbpage~} _dbfile@} _dbmerge$
{{~_fwhere~} {~_fexpected~} {~_dbfile~} 4096 _dbslot~ patchbytes
 {_dbwritten# {~_dbfile~} _fbase@} {_ffail} if} '_dbpatch' ><
{{~_dbfile~} bytelen 4096 div _dbwritten# {~_dbfile~} _fwrite} '_dbreplace' ><
{{~_fexpected~} {-} same {_dbreplace}
 {{~_fexpected~} bytelen {~_dbfile~} bytelen eq {_dbpatch} {_dbreplace} if} if} '_dbdisk' ><
{_dbtx~ 2 mod _dbslot# {} _dbfile@ 0 _dbwritten#
 _dbpg~ 2 add _dbkeep~ max _shmerge \&&&} '_shpublish' ><
{n~ 4 lt
 {n~ 2 mod _dbslot~ eq
 {n~ 2 lt {{~_dbmeta~}} {_dbout _dbcount~ _shpage \[l] {~_shpage~}} if}
 {_dbold} if}
 {n~ _dbpg~ 2 add lt
 {n~ 4 sub _shn# _shn~ _shn~ 2 mod sub 2 div _shi#
 {~_dbchecks~} _shi~ 12 mul 4 bytepart levalue n~ eq
 {_dbout _shi~ _shpage \[l] {~_shpage~}} {_dbold} if} {_dbold} if} if _shpage@
 {~_dbfile~~_shpage~} _dbfile@} _shmerge$
{_shactive~ 1 eq {_shpublish} {0 _dbindex# 0 _dbwritten# {} _dbfile@ _dbpg~ inc _dbkeep~ max _dbmerge \&&&} if
 {~_fwhere~} {} same {{~_dbfile~} _fbase@} {_dbdisk} if
 _fgood {_dbwritten~ _dbwrites# _dbreused~ _dbhits# _dbleaves~ 1 gt {1 _findex#} when _ardone _dbtx~ _dbtxn# _dbpg~ inc _shactive~ add _dbkeep#} when} '_dbpublish' ><
{_fstart _stlive~ 1 eq {{use-flatstagecommit} _ffail} when _fwide~ 1 ne {{use-flatdbnew} _ffail} when
 _dbtxn~ 4294967295 ge {{transaction-limit} _ffail} when
 _fgood {_dbtxn~ inc _dbtx# _dbtx~ 2 mod _dbslot# _dbshared~ _shactive# 0 _shloading# 0 _sholdcount#
 _shactive~ 1 eq {0 _dbslot# _dbtxn~ 0 gt
 {{~_fbase~} _dbtxn~ 2 mod 2 add 4096 mul 4096 bytepart _shlist@
 {~_shlist~} 32 4 bytepart levalue _sholdcount#} when} when
 0 _arold# 1 _arorient# _dbsq~ _arsq# _dbx~ _arx# _dbpool~ _arpack#
 _dbfast~ 1 eq {_arpack~ 0 eq} when
 {1 _dbquick# 0 _dbreused# _dbinit _arinit _dbrefresh _dbfinish}
 {_dbsnapshot _dbbuild} if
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
{{~_dbm~} 4 28 bytepart {010000000000000000000000464c4154534442580300000000100000} same
 {0 _dbwhich#} {{~_dbm~} 4 28 bytepart {010000000000000000000000464c4154534442320b00000000100000} differ
 {{~_dbm~} 4 28 bytepart {010000000000000000000000464c4154534442580100000000100000} differ
 {{~_dbm~} 4 28 bytepart {010000000000000000000000464c4154534442580200000000100000} differ {_dbforeign} when} when} when} if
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
{_shactive~ 1 eq {_shresolve} when _dbread} '_dbdataread' ><
{_dbcur~ _practive~ 1 eq {_prpage} {_dbdataread} if _dbover@
 {~_dbover~} 4 1 bytepart 04 differ {_dbbad} when
 {~_dbover~} 16 8 bytepart _dbrest~ 4072 gt {_dbcur~ 2 add} {0} if _dbid differ {_dbbad} when
 _dbrest~ 4072 min _dbamount#
 {~_dbover~} 24 _dbamount~ bytepart _dbpiece@
 {~_dbdata~~_dbpiece~} _dbdata@
 _dbcur~ 2 add _dbcur# _dbrest~ _dbamount~ sub _dbrest#} '_dbpiecein' ><
{4 _ftake levalue _dbrest# 4 _ftake levalue 0 ne {_dbbad} when
 4 _ftake levalue _dbcur# 4 _ftake levalue 0 ne {_dbbad} when
 _dbrest~ 1000 le {_dbbad} when _dbrest~ 65536 gt {_dbbad} when
 {} _dbdata@ {_fgood {_dbrest~ 0 gt} when} {_dbpiecein} while} '_dbfollow' ><
{Read bounded tag-1 segments. Re-encoding checks the
 declared count, length, orientation, offsets and reference tables.} //
{{~_dbdata~} _arpos~ _arfield~ add 1 bytepart levalue 128 ge
 {_arfield;} when} '_armore' ><
{0 _arfield# _armore _arfield~ 1 eq {_armore} when _arfield;
 {~_dbdata~} _arpos~ _arfield~ bytepart unvar21 _arvalnum@
 {{~_arvalnum~}} {_dbbad 0} if} '_arnum' ><
{_arnum _arreadnum@ _arpos~ _arfield~ add _arpos# {~_arreadnum~}} '_arnext' ><
{{~_dbdata~} _arpos~ 1 bytepart _arcode@ _arpos;
 {04 0 01 256 02 255 03 511 08 512 09 768 0a 1024 0b 1280 0c 1536 0d 1792} {~_arcode~} -1 \?) _armode#
 _armode~ 0 lt {_dbbad} when
 _armode~ 512 ge {_arx~ 1 eq
 {{~_dbdata~} _arpos~ 1 bytepart levalue _arinputmask@ _arpos;
 _armode~ 1024 ge {_arsq~ 1 ne {_dbbad} when _armode~ 1536 ge {_shactive~ 1 ne {_dbbad} when} when}
 {{~_arinputmask~} 1 lt {_dbbad} when {~_arinputmask~} 254 gt {_dbbad} when} if
 _armode~ 512 sub {~_arinputmask~} add _armode#} {_dbbad} if} when
 _armode~ 0 gt {1 _arorient# 0 _arold#} when} '_arreadflag' ><
{_arnext _aroff# _arnext _arlenpart#
 _arlenpart~ 0 eq {_dbbad} when
 _arread~ _arlenpart~ add _arread# _arread~ _arsize~ gt {_dbbad} when
 _arreadflag _arsource _aroff~ _arlenpart~ add _arlen~ gt {_dbbad} when
 _fgood {_practive~ 1 eq {_prslice} {{~_arbuf~} _aroff~ _arlenpart~ bytepart} if
 _armode~ 512 ge {_arpower~ powerbytes _arskipbyte~ _aroutlen~ bytepart} when
 _armode~ 512 mod viewbytes _arpart@
 {~_fv~~_arpart~} _fv@} when} '_arreadpart' ><
{_fgood {_arreadpart} when} _arreadone$
{1 _arpos# _arnext _arsize# _arnext _arn#
 _arsize~ _shactive~ 1 eq {32} {256} if lt {_dbbad} when _arsize~ 65535 gt {_dbbad} when
 _arn~ 1 lt {_dbbad} when _arn~ 64 gt {_dbbad} when
 _arn~ 1 gt {0 _arold#} when
 _arlogical~ _arsize~ add _arlogical# _arlogical~ 4194304 gt {_dbbad} when
 _fgood {0 _arread# _arn~ _arreadone \&&&
 _arread~ _arsize~ ne {_dbbad} when
 {~_dbdata~} bytelen _arpos~ ne {_dbbad} when} when} '_arsegment' ><
{_shwidth# _shwidth~ 1024 le {_dbbad} when _shwidth~ 1040 gt {_dbbad} when
 _fgood {_shwidth~ 1024 sub _ftake _dbdata@ {} _fv@
 {~_dbdata~} 0 1 bytepart 01 same {_arsegment} {_dbbad} if
 {~_fv~} bytelen 1000 gt {_dbbad} when {~_fv~}} {{}} if} '_shdecodekey' ><
{n~ 2 mul 2 add _dbslot~ add _dbdataread 16 4080 bytepart _archunk@
 {~_arbuf~~_archunk~} _arbuf@} _archunkin$
{1 _arold# 0 _arorient# 0 _arx# 0 _arsq# {~_dbm~} 24 1 bytepart 02 same {_shactive~ 1 eq} unless {1 _arsq#} when
 {~_dbm~} 23 1 bytepart 58 same {1 _arx# 1 _arorient# 0 _arold#} when 0 _arskip# 0 _arlogical# {} _arbuf@
 {~_dbm~} 48 4 bytepart levalue _arlen# 0 _arpack#
 _shactive~ 1 eq {1 _arpack#} when _arlen~ 0 gt {1 _arpack#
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
 _dbtotal~ _fnum~ add _dbtotal# _shactive~ 1 eq {_dbtotal~ _shcuts \l} when} when} '_dbleafin' ><
{_fgood {n~ _arskip~ add 2 mul 2 add _dbslot~ add _dbdataread _fraw@
 {~_fraw~} 4 1 bytepart 0a same {_dbleafin} when} when} _dbextract$
{_fgood {_dbout n~ _dbtest \[l]
 _shactive~ 1 eq {n~ _dbcount~ eq} when
 {{~_shlist~}} {n~ 2 mul 2 add _dbslot~ add _dbdataread} if
 {~_dbtest~} differ {_dbbad} when} when} _dbverify$
{_shcuts \l- _fnewk \l- _fnewv \l- 0 _dbtotal# 1 _freading#
 _arload _fgood {_dbspan~ _arskip~ sub _dbextract \&&&} when 0 _freading#
 _fgood {_dbbuild} when
 _fgood {{~_dbmeta~} {~_dbm~} differ {_dbbad} when} when
 _fgood {_dbcount~ inc _dbverify \&&&} when} '_dbdecode' ><
{_fstart _dbtx~ 2 mod _dbslot# _dbslot~ _dbread _dbm@
 {~_dbm~} 40 4 bytepart levalue _dbsizein#
 _dbsizein~ _dbextent~ gt {_dbbad} when
 0 _shactive# 1 _shloading#
 {~_dbm~} 24 1 bytepart 03 same
 {1 _shactive# _dbslot~ 2 add _dbread _shlist@ 0 _dbslot# _dbsizein~ 4 sub _dbspan#}
 {_dbsizein~ _dbslot~ sub 3 sub _dbspan#} if
 _dbspan~ 2 lt {_dbbad} when _dbspan~ 128 gt {_dbbad} when
 _dbspan~ 2 mod 0 ne {_dbbad} when
 _fgood {_dbspan~ 2 div _dbspan# _dbdecode} when} '_dbtry' ><
{0 _dbversion _dbeven# 1 _dbversion _dbodd#
 _dbeven~ 2 mod 0 ne {0 _dbeven#} when
 _dbodd~ 2 mod 1 ne {0 _dbodd#} when
 _dbeven~ _dbodd~ max _dbtx#
 _fgood {_dbtx~ 0 gt {_dbtry
 _fgood {} {_dbeven~ _dbodd~ min _dbtx# _dbtx~ 0 gt {_dbtry} when} if} {_dbbad} if} when} '_dbchoose' ><
{_dbinput@ 0 _dbfast# _fstart {~_dbinput~} bytelen _dblen@
 {{~_dblen~} 4096 mod 0 ne {_dbbad} when
 {~_dblen~} 4096 div _dbextent# _dbextent~ 5 lt {_dbbad} when
 _dbextent~ 132 gt {_dbbad} when} {_dbbad} if
 _fgood {{~_dbinput~} 0 {~_dblen~} bytepart _dbinput@ _dbchoose} when _fgood {_fclear 0 _dbwrites# 0 _dbhits# 1 _fwide# _dbtotal~ _fn# _fn~ _finstall \&&&
 _dbleaves~ 1 gt {1 _findex#} when _ardone _dbtx~ _dbtxn# _dbpg~ inc _shactive~ add _dbkeep# {~_dbinput~} _fbase@} when _fgood} '_dbload' ><
{0 \( _fstart _fwide~ 1 eq {{~_fbase~} {} differ} when
 {{~_fbase~}} {{no-checkpoint} _ffail {}} if _fgood \)} 'flatdbimage' ><
{1 \( _dbload {{} _fpath@} when _fgood \)} 'flatdbload' ><
{1 \( _fwhere@ _fstart {~_fwhere~} 0 0 readbytes
 {_dbload {{~_fwhere~} _fpath@} when} {_ffail} if _fgood \)} 'flatdbopen' ><
{0 \( _stlive~ 1 eq {{use-flatstageopen} _ffail} {_fwide~ 1 eq
 {_dbtxn~ 0 eq {_dbshared~ 1 eq {flatdbshared} {_dbx~ 1 eq {_dbsq~ 1 eq {flatdbsquare} {flatdbxor} if} {_dbpool~ 1 eq {flatdbpacked} {flatdbnew} if} if} if} {{~_fbase~} _dbload} if}
 {{use-flatrollback} _ffail} if} if _fgood \)} 'flatdbrollback' ><
\)
