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
{1 frame bytehist _tpairs@
 {~_tpairs~} _thist \/l _thist _thn \#l 0 _ti# 0 _tsum#
 _thn~ 2 div _tsumstep \&&& _tsum~ endframe} 'tar.checksum' ><
{{~_tname~} 100 padbytes _thead@
 _tsize~ 11 _toctal _tlen@
 {~_thead~303030303634340030303030303030003030303030303000~_tlen~00303030303030303030303000} _thead@
 30 101 padbytes _ttype@
 {~_ttype~7573746172003030} 356 padbytes _ttail@
 {~_thead~2020202020202020~_ttail~} tar.checksum 6 _toctal _tcheck@
 {~_thead~~_tcheck~0020~_ttail~} _tblocks \l
 {~_tdata~} _tpad~ padbytes _tblocks \l
 {~_tname~} _tnames \l _tn; _tnext~ _ttotal#} '_tstore' ><
{2 \( _tdata@ _tfile@
 _tok {{~_tfile~} entryname {_tname@} {_terr@} if} when
 _tok {{~_tname~} bytelen 100 gt {{name-too-long} _terr@} when} when
 _tok {_tn~ _tunique \&&&} when
 _tok {{~_tdata~} bytelen {_tsize#} {drop {invalid-hex} _terr@} if} when
 _tok {_tsize~ tar.round _tpad#
  _ttotal~ 512 add _tpad~ add _tnext#
  _tnext~ 1024 add bytecapacity gt {{archive-too-large} _terr@} {_tstore} if} when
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

{Read regular ustar files one header at a time. The cursor is independent
 of the builder. A successful empty name marks two zero blocks.} //
{512} 'tar.block' ><
{1 frame :size@
    {~:size~} tar.block {~:size~} tar.block mod sub tar.block mod add
 endframe} 'tar.round' ><
{{~tar.failure~} {} same} 'tar.valid' ><
{2 frame :length@ :start@
    {~tar.header~} {~:start~} {~:length~} bytepart
 endframe} 'tar.field' ><

{An octal field may have leading spaces and trailing spaces or NULs.
 Reject non-octal digits and digits following a terminator.} //
{tar.valid not <-?
 {~tar.number~} n~ 1 bytepart levalue tar.ascii#
 tar.ascii~ 32 eq {tar.started~ 1 eq {1 tar.ended#} when} when
 tar.ascii~ 32 eq <-?
 tar.ascii~ 0 eq {1 tar.ended#} when
 tar.ascii~ 0 eq <-?
 tar.ascii~ 48 {>>=} check tar.ascii~ 55 {<<=} check mul
 tar.ended~ 0 {==} check mul
 {1 tar.started# tar.value~ 8 mul tar.ascii~ 48 sub add tar.value#}
 {{invalid-octal} tar.failure@} guard} tar.digit$

{1 frame tar.number@
    0 tar.started# 0 tar.ended# 0 tar.value#
    {~tar.number~} bytelen tar.digit &&&
    tar.started~ 0 eq {{invalid-octal} tar.failure@} when
    tar.value~
 endframe} 'tar.octal' ><

{148 8 tar.field tar.octal tar.expected#
 0 148 tar.field :before@ 156 356 tar.field :after@
 {~:before~2020202020202020~:after~} tar.checksum
 tar.expected~ ne {{bad-checksum} tar.failure@} when} 'tar.verify' ><

{1 frame :field@
    {~:field~} 00 findbytes :end#
    {~:field~} 0 :end~ :end~ 0 lt {drop drop} {bytepart} if
 endframe} 'tar.trim' ><

{345 155 tar.field tar.trim :prefix@
 0 100 tar.field tar.trim :leaf@
 {~:prefix~} {~:leaf~} {~:prefix~} {} same
 {nip} {:leaf@ :prefix@ {~:prefix~2f~:leaf~}} if
 astext {dup entryname {drop} {tar.failure@ drop} if}
 {drop {invalid-name} tar.failure@} if
 tar.valid {tar.current@} when} 'tar.filename' ><

{257 8 tar.field {7573746172003030} differ {{unsupported-tar} tar.failure@} when
 156 1 tar.field :type@
 {~:type~} 30 differ {{~tar.header~} 156 1 bytepart 00 differ
 {{unsupported-type} tar.failure@} when} when
 tar.valid {124 12 tar.field tar.octal tar.length#} when
 tar.valid {tar.filename} when
 tar.valid {tar.payload~ tar.length~ tar.round add tar.position#} when} 'tar.regular' ><

{{~tar.path~} tar.payload~ tar.block readbytes
 {{~tar.zero~} differ {{missing-end-block} tar.failure@} when}
 {tar.failure@} if} 'tar.end' ><

{0 frame
    {} tar.current@ 0 tar.length#
    tar.valid
    {{~tar.path~} tar.position~ tar.block readbytes
     {tar.header@ tar.position~ tar.block add tar.payload#
      {~tar.header~} {~tar.zero~} same
      {tar.end} {tar.verify tar.valid {tar.regular} when} if}
     {tar.failure@} if} when
    tar.valid {{~tar.current~} yes} {{~tar.failure~} no} if
 endframe} 'tarnext' ><

{1 frame tar.path@ 0 tar.position# {} tar.failure@
    {} tar.block padbytes tar.zero@ tarnext
 endframe} 'taropen' ><
{0 frame tar.length~ endframe} 'tarsize' ><

{Never pass a zero count to readbytes. Its zero means read to EOF.} //
{2 frame tar.count@ tar.start@
    {~tar.current~} {} differ
    {{~tar.start~} le32 drop { {~tar.count~} le32 drop } when
     {{~tar.start~} {~tar.count~} add tar.length~ le
      {{~tar.count~} 0 eq {{} yes}
       {{~tar.path~} tar.payload~ {~tar.start~} add {~tar.count~} readbytes} if}
      {{outside-member} no} if}
     {{invalid-range} no} if}
    {{no-current-member} no} if
 endframe} 'tarpart' ><
{call-taropen} tar.failure@ {} tar.current@ 0 tar.length#
tarnew
\)
