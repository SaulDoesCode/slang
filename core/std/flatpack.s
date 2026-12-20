{std/flatpack.s  Pack an immutable committed prefix in a separate Slang
 machine. Only the owner can publish. A worker never receives the path.} //
0 \( _flatpack.s~ 1 \= \) <-?
0 \( 1 _flatpack.s#
std/flatstage.s.
0 _bgactive#

{The message contains only hex and a constant word. Replies are data.
 Success carries four counters and a complete checksummed checkpoint.} //
{_fstart _stload
 _fgood {0 _stlive# flatdbcommit} when
 _fgood {_dbtxn~ le32 _bgt@ _dbkeep~ le32 _bgk@ _dbsaving~ le32 _bgs@ _dbhits~ le32 _bgh@
 _stseq~ {~_fbase~} _stheader _bgcheckpoint@
 {00~_bgt~~_bgk~~_bgs~~_bgh~~_bgcheckpoint~} out@}
 {flaterror asbytes _bgwhy@ {01~_bgwhy~} out@} if} '_bgwork' ><

{0 \( _bgactive~ \)} 'flatpackbusy' ><
{_bgid~ \-t 0 _bgactive# {} _bgprefix@ {} _bgreply@ {} _bgpath@} '_bgstop' ><
{0 \( _fstart _bgactive~ 1 eq {_bgstop} when _fgood \)} 'flatpackcancel' ><
{0 \( _stwritable _fgood {_bgactive~ 1 eq {{pack-in-progress} _ffail} when} when
 _fgood {_stseq~ _stwater~ gt
 {{~_stbase~} _bgprefix@ {~_stpath~} _bgpath@ _stseq~ _bgseq#
 {std/flatpack.s} \t threads~ _bgid#
 {~_bgprefix~ _bgwork} _bgid~ \<t 1 _bgactive#} when} when _fgood \)} 'flatpackstart' ><

{{pack-conflict} _ffail} '_bgconflict' ><
{_stwritable _fgood {{~_bgpath~} {~_stpath~} differ {_bgconflict} when
 _stseq~ _bgseq~ lt {_bgconflict} when
 {~_bgprefix~} bytelen _bgcut#
 {~_bgprefix~} {~_stbase~} commonbytes _bgcut~ ne {_bgconflict} when} when} '_bgcheck' ><
{_bgcheck _fgood
 {{~_stbase~} bytelen _bgcut~ sub _bgtail#
 _bgtail~ _bgsize~ add 17 sub 16777216 gt {{file-too-large} _ffail} when
 _fgood {{~_bgreply~} 17 _bgsize~ 17 sub bytepart _bgroot@
 _bgtail~ 0 gt
 {{~_stbase~} _bgcut~ _bgtail~ bytepart _bgsuffix@ {~_bgroot~~_bgsuffix~}}
 {{~_bgroot~}} if _streplace} when
 _fgood {{~_bgreply~} 41 _bgsize~ 41 sub bytepart _fbase@ _bgseq~ _stwater# _bgtail~ _stlog#
 {~_bgreply~} 1 4 bytepart levalue _dbtxn#
 {~_bgreply~} 5 4 bytepart levalue _dbkeep#
 {~_bgreply~} 9 4 bytepart levalue _dbsaving#
 {~_bgreply~} 13 4 bytepart levalue _dbhits#
 0 _dbwrites# 0 _dbfast# 0 _findex#
 _stseq~ _bgseq~ eq {_stcount~ 0 eq} when {0 _dbedited#} {1 _dbedited#} if} when
 {} _bgroot@ {} _bgsuffix@ {} _stnew@} when} '_bgpublish' ><
{{invalid-pack-result} _ffail} '_bgbad' ><
{{~_bgreply~} bytelen _bglen@
 {{~_bglen~} 0 add _bgsize#
 _bgsize~ 1 lt {_bgbad}
 {{~_bgreply~} 0 1 bytepart _bgtag@
 {~_bgtag~} 01 same
 {{~_bgreply~} 1 _bgsize~ dec bytepart astext _ffail}
 {{~_bgtag~} 00 same {_bgsize~ 24617 ge} when {_bgsize~ 540713 le} when
 {_bgsize~ 41 sub 4096 mod 0 eq} when
 {{~_bgreply~} 17 8 bytepart 464c415453544731 same} when
 {{~_bgreply~} 25 4 bytepart levalue _bgsize~ 37 sub eq} when
 {{~_bgreply~} 37 4 bytepart levalue _bgseq~ eq} when
 {_bgpublish} {_bgbad} if} if} if}
 {_bgbad} if} '_bgfinish' ><
{_bgwait# _fstart _bgactive~ 1 eq
 {_bgid~ _bgwait~ _bgreply \t_read
 {_bgfinish _bgstop}
 {{~_bgreply~} {worker-busy} differ {{~_bgreply~} _ffail _bgstop} when} if} when _fgood} '_bgreceive' ><
{0 \( 0 _bgreceive \)} 'flatpackpoll' ><
{0 \( 1 _bgreceive \)} 'flatpackwait' ><

{Cooperative scheduling. Run at most one publication or launch per tick.
 A fresh commit restarts the idle clock even if a worker is in flight.} //
{_stseq~ _stwater~ sub {~_bgbatches~} ge
 {yes} {_stlog~ {~_bgbudget~} ge {yes} {_bgtime~ _stchanged~ sub {~_bgidle~} ge} if} if} '_bgdue' ><
{{invalid-pack-policy} _ffail} '_bgpolicyerror' ><
{le32 {drop} {drop _bgpolicyerror} if} '_bgunsigned' ><
{_bgbudget@ _bgbatches@ _bgidle@ _fstart
 {~_bgidle~} _bgunsigned {~_bgbatches~} _bgunsigned {~_bgbudget~} _bgunsigned
 _fgood {{~_bgbatches~} 1 lt {_bgpolicyerror} when
 {~_bgbudget~} 1 lt {_bgpolicyerror} when} when
 _fgood {_bgactive~ 1 eq {0 _bgreceive}
 {_stwritable _fgood {_stseq~ _stwater~ gt
 {monoms _bgtime# _bgdue {flatpackstart} when} when} when} if} when _fgood} '_bgstep' ><
{3 \( _bgstep \)} 'flatpackstep' ><
{0 \( 300 256 1048576 _bgstep \)} 'flatpacktick' ><
\)
