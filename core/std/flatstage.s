{std/flatstage.s  One packed checkpoint followed by synced raw batches.
 All offsets are bytes. The length checksum distinguishes a torn payload
 from a corrupted size. No frame is applied before validation.} //
0 \( _flatstage.s~ 1 \= \) <-?
0 \( 1 _flatstage.s#
std/flatsdb.s.
std/sys.s.

{_stop@ _stcount; {~_stop~} bytelen _stpending~ add _stpending#
 _stpending~ 1048568 le {_stcount~ 4095 le} when {{~_stop~} _stops \l} when} '_strecord' ><
{{~_fkey~} bytelen le16 _stkl@ {~_fval~} bytelen le16 _stvl@
 {00~_stkl~~_stvl~~_fkey~~_fval~} _strecord} '_stput' ><
{{~_fkey~} bytelen le16 _stkl@ {01~_stkl~0000~_fkey~} _strecord} '_stdel' ><
{0 _stpending# 0 _stcount# _stops \l-} '_stclean' ><
{_fstart _stlive~ 1 ne {{no-stage} _ffail} when} '_stcheck' ><
{_stcheck _stready _fgood {_sttail~ 0 gt {{repair-tail} _ffail} when} when} '_stwritable' ><
{0 \( _stlive~ 1 eq {_stseq~} {0} if \)} 'flatstageseq' ><
{0 \( _stlive~ 1 eq {_stwater~} {0} if \)} 'flatstagepacked' ><
{0 \( _stlive~ 1 eq {_sttail~} {0} if \)} 'flatstagetail' ><
{0 \( _stlive~ 1 eq {_stcount~} {0} if \)} 'flatstagepending' ><

{0 \( _stlive~ 1 eq {_stlog~} {0} if \)} 'flatstagebacklog' ><

{_stpayload@ {~_stpayload~} bytelen le32 _stlen@
 {~_stlen~} crc32 le32 _stguard@ {~_stpayload~} crc32 le32 _stsum@
 {~_stlen~~_stguard~~_stsum~~_stpayload~}} '_stframe' ><
{_stimage@ le32 _sttx@ {~_sttx~~_stimage~} _stframe _sthead@
 {464c415453544731~_sthead~}} '_stheader' ><
{_fstart _stfile@ 0 {} _stheader _stnew@
 {~_stfile~} {-} {~_stnew~} publishbytes
 {drop flatdbshared {~_stnew~} _stbase@ {~_stfile~} _stpath@
  0 _stlog# 0 _sttail# 0 _stseq# 0 _stwater# 1 _stlive#} {_ffail} if _fgood} '_stcreate' ><
{1 \( _stcreate \)} 'flatstagecreate' ><

{_stops n~ _stop \[l] {~_stchunk~~_stop~} _stchunk@
 n~ 64 mod 63 eq {{~_stbody~~_stchunk~} _stbody@ {} _stchunk@} when} _stjoin$
{_stseq~ inc le32 _sttx@ _stcount~ le32 _stn@
 {~_sttx~~_stn~} _stbody@ {} _stchunk@ _stcount~ _stjoin \&&&
 {~_stbody~~_stchunk~} _stframe _stextra@
 {~_stpath~} {~_stbase~} {~_stextra~} appendbytes
 {drop {~_stbase~~_stextra~} _stbase@ _stseq; _stpending~ 20 add _stlog~ add _stlog# monoms _stchanged# _stclean} {_ffail} if
 {} _stchunk@ {} _stbody@ {} _stpayload@ {} _stextra@} '_stappend' ><
{0 \( _stwritable _fgood {_stseq~ 4294967295 ge {{sequence-limit} _ffail} when
 _stpending~ 1048568 gt {{batch-too-large} _ffail} when
 _stcount~ 4095 gt {{batch-too-large} _ffail} when} when
 _fgood {_stcount~ 0 gt {_stappend} when} when _fgood \)} 'flatstagecommit' ><

{_stnew@ {~_stpath~} {~_stbase~} {~_stnew~} publishbytes
 {drop {~_stnew~} _stbase@ 0 _sttail#} {_ffail} if} '_streplace' ><
{0 \( _stcheck _stready _fgood {_sttail~ 0 gt
 {{~_stbase~} 0 {~_stbase~} bytelen _sttail~ sub bytepart _streplace} when} when _fgood \)} 'flatstagerepair' ><
{_dbtxn~ _stprevtx# _dbkeep~ _stprevkeep# _dbsaving~ _stprevsaving#
 _dbhits~ _stprevhits# _dbwrites~ _stprevwrites# _dbedited~ _stprevedit#
 {~_fbase~} _stprevbase@
 0 _stlive# flatdbcommit 1 _stlive#
 _fgood {_stseq~ {~_fbase~} _stheader _streplace} when
 _fgood {_stseq~ _stwater# 0 _stlog#}
 {{~_stprevbase~} _fbase@ _stprevtx~ _dbtxn# _stprevkeep~ _dbkeep#
 _stprevsaving~ _dbsaving# _stprevhits~ _dbhits# _stprevwrites~ _dbwrites#
 _stprevedit~ _dbedited# 0 _findex# 0 _dbfast#} if
 {} _stprevbase@ {} _stimage@ {} _sthead@ {} _stpayload@ {} _stnew@} '_stpack' ><
{0 \( _stwritable _fgood {_stcount~ 0 gt {{uncommitted-edits} _ffail} when} when
 _fgood {_stseq~ _stwater~ gt {_stpack} when} when _fgood \)} 'flatstagepack' ><

{{invalid-stage} _ffail} '_stbad' ><
{_sttotal~ _stpos~ sub _stshort#} '_sttorn' ><
{_stwidth# {~_stinput~} _stpos~ _stwidth~ bytepart} '_stpeek' ><
{_stwidth# {~_stdata~} _stcursor~ _stwidth~ bytepart _sttaken@ _stcursor~ _stwidth~ add _stcursor# {~_sttaken~}} '_sttake' ><
{12 _stpeek _stfields@
 {~_stfields~} 0 4 bytepart _stlength@
 {~_stlength~} crc32 {~_stfields~} 4 4 bytepart levalue ne {_stbad} when
 {~_stlength~} levalue _stbytes#
 _stbytes~ 1048576 gt {_stbad} when _stbytes~ 4 lt {_stbad} when
 _fgood {_stbytes~ 12 add _sttotal~ _stpos~ sub gt {_sttorn}
 {_stpos~ 12 add _stpos# _stbytes~ _stpeek _stdata@
 {~_stdata~} crc32 {~_stfields~} 8 4 bytepart levalue ne {_stbad} when
 _stpos~ _stbytes~ add _stpos# 0 _stcursor#} if} when} '_streadframe' ><
{_sttotal~ _stpos~ sub 12 lt {_sttorn} {_streadframe} if} '_stnext' ><
{_stbytes~ _stcursor~ sub 5 lt {_stbad}
 {1 _sttake levalue _sttag# 2 _sttake levalue _stk# 2 _sttake levalue _stv#
 _sttag~ 1 gt {_stbad} when _stk~ 1000 gt {_stbad} when
 _sttag~ 1 eq {_stv~ 0 ne {_stbad} when} when
 _stk~ _stv~ add _stbytes~ _stcursor~ sub gt {_stbad} when
 _fgood {_stk~ _sttake _stkey@ _sttag~ 0 eq {_stv~ _sttake _stval@ {~_stkey~} {~_stval~} flatputb} {{~_stkey~} flatdelb} if} when} if} '_stedit' ><
{_fgood {_stedit} when} _steditone$
{_stbytes~ 8 lt {_stbad}
 {4 _sttake levalue _stlast~ inc ne {_stbad} when
 4 _sttake levalue _stnum# _stnum~ 1 lt {_stbad} when _stnum~ 4095 gt {_stbad} when
 _fgood {_stnum~ _steditone \&&& _stcursor~ _stbytes~ ne {_stbad} when _stlast;} when} if} '_streplay' ><
{_stnext _fgood {_stshort~ 0 eq {_streplay} when} when} '_stbatch' ><

{Validate the embedded root with the shared encoder. Keep the current
 workspace and its pending operations until the whole log succeeds.} //
{_stbytes~ 4 sub _stextent#
 _stextent~ 4096 mod 0 ne {_stbad} when
 _stextent~ 24576 lt {_stbad} when _stextent~ 540672 gt {_stbad} when
 _fgood {_stextent~ _sttake _dbinput@ _stextent~ 4096 div _dbextent#
 0 _dbfast# 0 _findex# _dbchoose
 _fgood {_shactive~ 1 ne {_stbad} when} when} when} '_stroot' ><
{_fkeys n~ _stkold \[l] _fvalues n~ _stvold \[l]
 {~_stkold~} _stkeys \l {~_stvold~} _stvalues \l} _stsaveone$
{_stkeys n~ _stkold \[l] _stvalues n~ _stvold \[l]
 {~_stkold~} _fkeys \l {~_stvold~} _fvalues \l} _strestoreone$
{_fn~ _stoldn# _fwide~ _stwide# _stlive~ _stattached# _dbedited~ _stedited#
 _stkeys \l- _stvalues \l- _fn~ _stsaveone \&&&
 0 _stlive# 0 _dbfast# 0 _findex#} '_stsave' ><
{_stsave _fkeys \l- _fvalues \l- 0 _fn# 1 _fwide#
 _stinitial~ 0 gt {_dbtotal~ _fn# _fn~ _finstall \&&&} when} '_stbegin' ><
{_fkeys \l- _fvalues \l- _stoldn~ _fn# _fn~ _strestoreone \&&&
 _stattached~ _stlive# _stwide~ _fwide# _stedited~ _dbedited#} '_strestore' ><
{_stpos~ _stresume# _sttotal~ _stpos~ sub _stshort~ sub _stremain#
 _stpos~ _stlogstart~ sub _stlog# monoms _stchanged#
 _stlast~ _stseq# _stshort~ _sttail# 1 _stlive#} '_stprogress' ><
{_stclean 0 _dbhits# 0 _dbwrites# 0 _fcursor# 0 _gemvalid# {} _fpath@
 _stinitial~ 0 gt
 {_ardone _dbtx~ _dbtxn# _dbpg~ 2 add _dbkeep# {~_dbinput~} _fbase@}
 {0 _dbtxn# 0 _dbkeep# 0 _dbsaving# 1 _dbshared# 1 _dbpool# 1 _dbsq# 1 _dbx# {} _fbase@} if
 _stinitial~ _stlast~ ne {1 _dbedited#} {0 _dbedited#} if
 {~_stinput~} _stbase@ {~_stfile~} _stpath@ _stinitial~ _stwater#
 _stprogress} '_staccept' ><
{_stlast~ _stbudget~ add _stlimit#
 {_fgood {_stshort~ 0 eq} when {_stpos~ _sttotal~ lt} when
 {_stlast~ _stlimit~ lt} when} {_stbatch} while} '_strun' ><
{_stbegin _strun
 _fgood {_staccept} {_strestore} if
 _stkeys \l- _stvalues \l-} '_stscan' ><
{_stinput@ {~_stinput~} bytelen _sttotal# 0 _stshort# 0 _stpos#
 _sttotal~ 24 lt {_stbad} when
 _fgood {8 _stpeek 464c415453544731 differ {_stbad} when} when
 _fgood {8 _stpos# _stnext _stshort~ 0 gt {_stbad} when} when
 _fgood {4 _sttake levalue _stinitial# _stinitial~ _stlast#
 _stinitial~ 0 eq {_stbytes~ 4 ne {_stbad} when} {_stroot} if} when
 _fgood {_stpos~ _stlogstart# _stscan} when {} _stinput@ {} _stdata@} '_stdecode' ><
{0 \( 4294967296 _stbudget# \) _stdecode} '_stload' ><
{1 \( _fstart _stfile@ {~_stfile~} 0 0 readbytes {_stload} {_ffail} if _fgood \)} 'flatstageopen' ><
{0 \( _stcheck _stready _fgood {{~_stpath~} _stfile@ {~_stbase~} _stload} when _fgood \)} 'flatstagerollback' ><
{0 \( _stlive~ 1 eq {{~_stbase~} bytelen} {0} if \)} 'flatstagebytes' ><

{Keep a byte offset into a pinned snapshot. Only complete verified batches
 become visible. A short tail is classified when its frame is reached.} //
{0 \( _stlive~ 1 eq {_stremain~} {0} if \)} 'flatstageremaining' ><
{{invalid-replay-budget} _ffail} '_stbadbudget' ><
{1 \( le32 {levalue _stbudget# _stbudget~ 1 lt {_stbadbudget} when}
 {drop _stbadbudget} if \)} '_stbudgetcheck' ><
{2 \( _fstart _stbudgetcheck _stfile@
 _fgood {{~_stfile~} 0 0 readbytes {_stdecode} {_ffail} if} when _fgood \)} 'flatstageopenstep' ><

{_stsave _stseq~ _stlast# 0 _stshort# _stpos~ _stlog~ sub _stlogstart#
 _strun _fgood {{~_stinput~} _stbase@ _stprogress} {_strestore} if
 _stkeys \l- _stvalues \l- {} _stinput@ {} _stdata@} '_stextend' ><
{1 \( _stcheck _fgood {_stbudgetcheck} {drop} if
 _fgood {_stremain~ 0 gt
 {{~_stbase~} _stinput@ _stresume~ _stpos# _stpos~ _stremain~ add _sttotal# _stextend} when} when _fgood \)} 'flatstageadvance' ><

{Refresh only a clean view. A replacement or shrink requires explicit open.
 Verify all previously seen bytes before trusting the in-memory index.} //
{_stinput@ {~_stbase~} bytelen _stpos#
 {~_stbase~} {~_stinput~} commonbytes _stpos~ ne {{stage-replaced} _ffail}
 {{~_stinput~} bytelen _sttotal# _sttotal~ _stpos~ gt {_stextend} when} if
 {} _stinput@} '_strefresh' ><
{1 \( _stwritable _fgood {_stbudgetcheck} {drop} if
 _fgood {_stcount~ 0 gt {{uncommitted-edits} _ffail} when} when
 _fgood {{~_stpath~} 0 0 readbytes {_strefresh} {_ffail} if} when _fgood \)} 'flatstagerefresh' ><
\)
