{POSIX ustar regular files. Fixed mode 0644, owner zero, Unix epoch.
 The header checksum includes eight spaces in the checksum field.} //
std/entries.s.
std/gzip.s.
0 frame _tar.s~ 1 = endframe <-?
0 frame 1 _tar.s#

{100} 'tar.nameWidth' ><
{155} 'tar.prefixWidth' ><
{2020202020202020} 'tar.blankCheck' ><
{7573746172003030} 'tar.signature' ><

{0 frame {} tar.problem@ 0 tar.entries# 0 tar.total# tar.names l- tar.blocks l- yes endframe} 'tarnew' ><
{0 frame tar.entries~ endframe} 'tarcount' ><
{0 frame {~tar.problem~} endframe} 'tarerror' ><
{{~tar.problem~} {} same} 'tar.ready' ><
{tar.names n~ tar.previous [l]
 {~tar.previous~} {~tar.name~} entrycheck {drop} {tar.problem@} if} tar.compare$
{tar.quotient~ 8 mod tar.remainder# tar.quotient~ tar.remainder~ sub 8 div tar.quotient#
 {~tar.remainder~~tar.digits~} tar.digits@} tar.prepend$
{2 frame tar.width@ tar.quotient# {} tar.digits@ {~tar.width~} tar.prepend &&&
 {~tar.digits~} asbytes endframe} 'tar.encode' ><
{tar.histogram tar.index~ tar.byte [l] tar.index; tar.histogram tar.index~ tar.frequency [l] tar.index;
 {~tar.byte~} {~tar.frequency~} mul tar.sum~ add tar.sum#} tar.accumulate$
{1 frame bytehist tar.pairs@
 {~tar.pairs~} tar.histogram /l tar.histogram tar.cells #l 0 tar.index# 0 tar.sum#
 {~tar.cells~} 2 div tar.accumulate &&& tar.sum~ endframe} 'tar.checksum' ><
{A slash can separate the prefix and leaf only if both fields fit.
 Search from the first byte that leaves at most 100 bytes after it.} //
{tar.nameLength~ tar.nameWidth sub dec tar.firstSlash#
 {~tar.name~} tar.firstSlash~ tar.nameWidth inc bytepart 2f findbytes tar.distance#
 tar.distance~ 0 lt {{name-too-long} tar.problem@} when
 tar.firstSlash~ tar.distance~ add tar.cut#
 tar.cut~ tar.prefixWidth gt {{name-too-long} tar.problem@} when
 tar.ready
 {{~tar.name~} 0 tar.cut~ bytepart tar.prefix@
  {~tar.name~} tar.cut~ inc tar.nameLength~ tar.cut~ sub dec bytepart tar.leaf@} when} 'tar.split' ><

{{~tar.name~} bytelen tar.nameLength#
 tar.nameLength~ tar.nameWidth gt
 {tar.nameLength~ tar.prefixWidth tar.nameWidth add inc gt
  {{name-too-long} tar.problem@} {tar.split} if}
 {{} tar.prefix@ {~tar.name~} tar.leaf@} if} 'tar.layout' ><

{Encode mode, uid, gid, size and timestamp as NUL-terminated octal.} //
{0 frame
    {~tar.leaf~} tar.nameWidth padbytes :name@
    {0000644} asbytes :mode@  {0000000} asbytes :owner@
    tar.size~ 11 tar.encode :size@  {00000000000} asbytes :epoch@
    {~:name~~:mode~00~:owner~00~:owner~00~:size~00~:epoch~00} :before@

    {0} asbytes 101 padbytes :regular@
    tar.signature :signature@
    {~:regular~~:signature~} 189 padbytes :metadata@
    {~:metadata~~tar.prefix~} 356 padbytes :after@
    tar.blankCheck :spaces@
    {~:before~~:spaces~~:after~} tar.checksum 6 tar.encode :check@
    {~:before~~:check~0020~:after~} tar.blocks l
 endframe
 {~tar.data~} tar.padded~ padbytes tar.blocks l
 {~tar.name~} tar.names l tar.entries; tar.nextSize~ tar.total#} 'tar.record' ><
{2 frame tar.data@ tar.filename@
 tar.ready {{~tar.filename~} entryname {tar.name@} {tar.problem@} if} when
 tar.ready {tar.layout} when
 tar.ready {tar.entries~ tar.compare &&&} when
 tar.ready {{~tar.data~} bytelen {tar.size#} {drop {invalid-hex} tar.problem@} if} when
 tar.ready {tar.size~ tar.round tar.padded#
  tar.total~ 512 add tar.padded~ add tar.nextSize#
  tar.nextSize~ 1024 add bytecapacity gt {{archive-too-large} tar.problem@} {tar.record} if} when
 {} tar.data@ tar.ready endframe} 'taradd' ><
{asbytes taradd} 'tartext' ><
{2 frame tar.source@ tar.entry@ tar.ready {{~tar.source~} 0 0 readbytes
 {tar.content@ {~tar.entry~} {~tar.content~} taradd {} tar.content@}
 {tar.problem@} if} when tar.ready endframe} 'tarfile' ><
{0 frame tar.ready {tar.blocks tar.joined {} l/ {~tar.joined~} tar.total~ 1024 add padbytes {} tar.joined@}
 {{} no} if endframe} 'tarbytes' ><
{tarbytes {gzipbytes} when} 'tgzbytes' ><
{tar.output@ tar.ready {{~tar.destination~} {-} {~tar.output~} publishbytes {drop} {tar.problem@} if}
 {} if {} tar.output@ tar.ready} 'tar.write' ><
{1 frame tar.destination@ tarbytes tar.write endframe} 'tarsave' ><
{1 frame tar.destination@ tar.ready {tgzbytes {tar.write} {tar.problem@ no} if} when endframe} 'tgzsave' ><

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
 tar.blankCheck :spaces@
 {~:before~~:spaces~~:after~} tar.checksum
 tar.expected~ ne {{bad-checksum} tar.failure@} when} 'tar.verify' ><

{1 frame :field@
    {~:field~} 00 findbytes :end#
    {~:field~} 0 :end~ :end~ 0 lt {drop drop} {bytepart} if
 endframe} 'tar.trim' ><

{A local PAX header describes just the following entry. Record
 lengths include their decimal prefix, one space and the final LF.
 Parse lengths in bytes and decode text only after slicing.} //
{65535} 'tar.paxLimit' ><
{{invalid-pax} tar.failure@} 'tar.badPax' ><
{tar.valid not <-?
 {~tar.record~} n~ 1 bytepart levalue tar.paxDigit#
 {~tar.paxDigit~} 48 lt {tar.badPax} when
 {~tar.paxDigit~} 57 gt {tar.badPax} when
 tar.valid {{~tar.recordSize~} 10 mul {~tar.paxDigit~} add 48 sub tar.recordSize#} when} tar.decimal$

{ {~tar.key~} {path} same {1 tar.hasPath# {~tar.valueBytes~} tar.override@} when
  {~tar.key~} {path} same <-? //
  {~tar.key~} {mtime} same <-? //
  {~tar.key~} {atime} same <-? //
  {~tar.key~} {ctime} same <-? //
  {~tar.key~} {uid} same <-? //
  {~tar.key~} {gid} same <-? //
  {~tar.key~} {uname} same <-? //
  {~tar.key~} {gname} same <-? //
  tar.badPax } tar.attribute$
{ tar.valid not <-?
  {~tar.consumed~} {~tar.length~} eq <-? //
  {~tar.length~} {~tar.consumed~} sub tar.available#
  {~tar.pax~} {~tar.consumed~} {~tar.available~} 6 min bytepart tar.record@
  {~tar.record~} 20 findbytes tar.digitsCount#
  {~tar.digitsCount~} 1 lt {tar.badPax} when
  tar.valid not <-?
  0 tar.recordSize# {~tar.digitsCount~} tar.decimal &&&
  {~tar.recordSize~} {~tar.digitsCount~} 4 add lt {tar.badPax} when
  {~tar.recordSize~} {~tar.available~} gt {tar.badPax} when
  tar.valid not <-?
  {~tar.consumed~} {~tar.digitsCount~} add inc tar.keyStart#
  {~tar.consumed~} {~tar.recordSize~} add tar.consumed#
  {~tar.pax~} {~tar.consumed~} dec 1 bytepart 0a differ {tar.badPax} when
  {~tar.consumed~} {~tar.keyStart~} sub dec tar.pairSize#
  {~tar.pax~} {~tar.keyStart~} {~tar.pairSize~} bytepart tar.pair@
  {~tar.pair~} 3d findbytes tar.separator#
  {~tar.separator~} 1 lt {tar.badPax} when
  tar.valid not <-?
  {~tar.pair~} 0 {~tar.separator~} bytepart astext {tar.key@} {drop tar.badPax} if
  {~tar.pair~} {~tar.separator~} inc {~tar.pairSize~} {~tar.separator~} sub dec bytepart tar.valueBytes@
  {~tar.valueBytes~} astext {drop} {drop tar.badPax} if
  tar.valid {tar.attribute.} when
  tar.records.. } tar.records$
{ {~tar.length~} tar.paxLimit gt {{unsupported-tar} tar.failure@} when
  tar.valid not <-?
  {~tar.length~} 0 gt
    {{~tar.path~} {~tar.payload~} {~tar.length~} readbytes
      {tar.pax@ 0 tar.consumed# tar.records.} {tar.failure@} if} when
  tar.valid not <-?
  {~tar.payload~} {~tar.length~} add tar.paxPaddingStart#
  {~tar.position~} {~tar.paxPaddingStart~} sub tar.paxPadding#
  {~tar.paxPadding~} 0 gt
    {{~tar.path~} {~tar.paxPaddingStart~} {~tar.paxPadding~} readbytes
      {{} {~tar.paxPadding~} padbytes differ {tar.badPax} when} {tar.failure@} if} when } tar.extended$

{345 tar.prefixWidth tar.field tar.trim :prefix@
 0 tar.nameWidth tar.field tar.trim :leaf@
 {~:prefix~} {~:leaf~} {~:prefix~} {} same
 {nip} {:leaf@ :prefix@ {~:prefix~2f~:leaf~}} if
 astext {asbytes} {drop {invalid-name} tar.failure@ {}} if
 {~tar.hasPath~} 1 eq {drop {~tar.override~}} when
 {~tar.folder~} entry.validate
   {tar.nameBytes@ {~tar.folder~} 1 eq
      {{~tar.nameBytes~2f}} {{~tar.nameBytes~}} if astext tar.current@}
   {tar.failure@} if} 'tar.filename' ><

{257 8 tar.field tar.signature differ {{unsupported-tar} tar.failure@} when
 156 1 tar.field tar.type@
 tar.valid {124 12 tar.field tar.octal tar.length#} when
 tar.valid {{~tar.payload~} {~tar.length~} tar.round add tar.position#} when} 'tar.metadata' ><
{ 0 tar.folder# {~tar.type~} 35 same {1 tar.folder#} when
  {~tar.folder~} 1 eq
    {{~tar.length~} 0 ne {{invalid member size} tar.failure@} when}
    {{~tar.type~} 30 differ {{~tar.type~} 00 differ
      {{unsupported-type} tar.failure@} when} when} if
  tar.valid {tar.filename} when } tar.member$
{{~tar.path~} {~tar.payload~} tar.block readbytes
 {{~tar.zero~} differ {{missing-end-block} tar.failure@} when}
 {tar.failure@} if} 'tar.end' ><
{ {~tar.path~} {~tar.position~} tar.block readbytes
    {tar.header@ {~tar.position~} tar.block add tar.payload#
     0 tar.atEnd# {~tar.header~} {~tar.zero~} same {1 tar.atEnd#} when
     {~tar.atEnd~} 0 eq {tar.verify tar.valid {tar.metadata} when} when}
    {tar.failure@} if } tar.nextHeader$
{ tar.valid not <-?
  0 tar.hasPath# tar.nextHeader.
  tar.valid not <-?
  {~tar.atEnd~} 1 eq {tar.end} when
  {~tar.atEnd~} 1 eq <-? //
  {~tar.type~} 78 same
    {tar.extended. tar.valid {tar.nextHeader.} when
     tar.valid {{~tar.atEnd~} 1 eq {tar.badPax} when} when} when
  tar.valid {tar.member.} when } tar.select$
{0 frame
    {} tar.current@ 0 tar.length# tar.select.
    tar.valid {{~tar.current~} yes} {{~tar.failure~} no} if
 endframe} 'tarnext' ><

{1 frame tar.path@ 0 tar.position# 0 tar.payload# {} tar.failure@
    {} tar.block padbytes tar.zero@ tarnext
 endframe} 'taropen' ><
{0 frame {~tar.length~} endframe} 'tarsize' ><

{Never pass a zero count to readbytes. Its zero means read to EOF.} //
{2 frame tar.count@ tar.start@
    {~tar.current~} {} differ
    {{~tar.start~} le32 drop { {~tar.count~} le32 drop } when
     {{~tar.start~} {~tar.count~} add {~tar.length~} le
      {{~tar.count~} 0 eq {{} yes}
       {{~tar.path~} {~tar.payload~} {~tar.start~} add {~tar.count~} readbytes} if}
      {{outside-member} no} if}
     {{invalid-range} no} if}
    {{no-current-member} no} if
 endframe} 'tarpart' ><
{call-taropen} tar.failure@ {} tar.current@ 0 tar.length#
tarnew
endframe
