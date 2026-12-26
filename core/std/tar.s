{POSIX ustar regular files. Fixed mode 0644, owner zero, Unix epoch.
 The header checksum includes eight spaces in the checksum field.} //
0 \( _tar.s~ 1 \= \) <-?
0 \( 1 _tar.s#
std/entries.s.
std/gzip.s.
{0 \( {} _terr@ 0 _tn# 0 _ttotal# _tnames \l- _tblocks \l- yes \)} 'tarnew' ><
{0 \( _tn~ \)} 'tarcount' ><
{0 \( {~_terr~} \)} 'tarerror' ><
{{~_terr~} {} same} '_tok' ><
{_tnames n~ _told \[l]
 {~_told~} {~_tname~} entrycheck {drop} {_terr@} if} _tunique$
{_toct~ 8 mod _tdigit# _toct~ _tdigit~ sub 8 div _toct#
 {~_tdigit~~_tdigits~} _tdigits@} _tdigitstep$
{2 \( _twidth@ _toct# {} _tdigits@ {~_twidth~} _tdigitstep \&&&
 {~_tdigits~} asbytes \)} '_toctal' ><
{_thist _ti~ _tv \[l] _ti; _thist _ti~ _tf \[l] _ti;
 _tv~ _tf~ mul _tsum~ add _tsum#} _tsumstep$
{{~_tname~} 100 padbytes _thead@
 _tsize~ 11 _toctal _tlen@
 {~_thead~303030303634340030303030303030003030303030303000~_tlen~00303030303030303030303000} _thead@
 30 101 padbytes _ttype@
 {~_ttype~7573746172003030} 356 padbytes _ttail@
 {~_thead~2020202020202020~_ttail~} bytehist _tpairs@
 {~_tpairs~} _thist \/l _thist _thn \#l 0 _ti# 0 _tsum#
 _thn~ 2 div _tsumstep \&&& _tsum~ 6 _toctal _tcheck@
 {~_thead~~_tcheck~0020~_ttail~} _tblocks \l
 {~_tdata~} _tpad~ padbytes _tblocks \l
 {~_tname~} _tnames \l _tn; _tnext~ _ttotal#} '_tstore' ><
{2 \( _tdata@ _tfile@
 _tok {{~_tfile~} entryname {_tname@} {_terr@} if} when
 _tok {{~_tname~} bytelen 100 gt {{name-too-long} _terr@} when} when
 _tok {_tn~ _tunique \&&&} when
 _tok {{~_tdata~} bytelen {_tsize#} {drop {invalid-hex} _terr@} if} when
 _tok {_tsize~ 512 _tsize~ 512 mod sub 512 mod add _tpad#
  _ttotal~ 512 add _tpad~ add _tnext#
  _tnext~ 1024 add 16777216 gt {{archive-too-large} _terr@} {_tstore} if} when
 {} _tdata@ _tok \)} 'taradd' ><
{asbytes taradd} 'tartext' ><
{2 \( _tpath@ _tentry@ _tok {{~_tpath~} 0 0 readbytes
 {_tcontent@ {~_tentry~} {~_tcontent~} taradd {} _tcontent@}
 {_terr@} if} when _tok \)} 'tarfile' ><
{0 \( _tok {_tblocks _tall {} \l/ {~_tall~} _ttotal~ 1024 add padbytes {} _tall@}
 {{} no} if \)} 'tarbytes' ><
{tarbytes {gzipbytes} when} 'tgzbytes' ><
{_tpayload@ _tok {{~_tdest~} {-} {~_tpayload~} publishbytes {drop} {_terr@} if}
 {} if {} _tpayload@ _tok} '_twrite' ><
{1 \( _tdest@ tarbytes _twrite \)} 'tarsave' ><
{1 \( _tdest@ _tok {tgzbytes {_twrite} {_terr@ no} if} when \)} 'tgzsave' ><
tarnew
\)
