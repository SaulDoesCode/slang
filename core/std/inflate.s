{Incremental RFC 1951 decoder. The input cursor is the next unread
 byte. At most seven low-order bits survive a field read. One reader
 is active at a time. The first error survives until the next open.} //
std/bytes.s.
0 frame _inflate.s~ 1 = endframe <-?
0 frame 1 _inflate.s#

{32768} 'inflate.historySize' ><
{4096}  'inflate.chunkSize'   ><
{512}   'inflate.inputSize'   ><
{{~inflate.error~} {} same} 'inflate.ok' ><
{1 frame :reason@ inflate.ok {~:reason~} inflate.error@? // endframe} 'inflate.stop' ><

{A cache miss reads only the remaining compressed extent. Stored
 blocks bypass this cache and move the same absolute cursor.} //
{ inflate.at~ inflate.end~ ge {{truncated-input} inflate.stop} when
  inflate.ok not <-? //
  inflate.at~ inflate.base#
  inflate.end~ inflate.at~ sub inflate.inputSize min inflate.available#
  {~inflate.path~} inflate.at~ inflate.available~ readbytes
  {inflate.buffer@} {inflate.stop} if } inflate.refill$
{ inflate.at~ inflate.base~ sub inflate.available~ ge inflate.refill.? //
  inflate.ok not <-? //
  {~inflate.buffer~} inflate.at~ inflate.base~ sub 1 bytepart levalue inflate.octet#
  inflate.at;
  inflate.octet~ 2 inflate.have~ pow mul inflate.acc~ add inflate.acc#
  inflate.have~ 8 add inflate.have# } inflate.pull$
{ inflate.ok not <-? //
  inflate.have~ inflate.need~ ge <-? //
  inflate.pull. inflate.fill.. } inflate.fill$
{1 frame inflate.need# inflate.fill.
    2 inflate.need~ pow inflate.radix#
    inflate.acc~ inflate.radix~ mod inflate.value#
    inflate.acc~ inflate.value~ sub inflate.radix~ div inflate.acc#
    inflate.have~ inflate.need~ sub 0 max inflate.have#
    inflate.value~
 endframe} 'inflate.bits' ><
{0 inflate.have# 0 inflate.acc#} 'inflate.align' ><

{Canonical codes. Order symbols by length then numeric value.
 Read the entries as data. A bare lookup would ask the compiler to
 consider the script definitions in scope for each decoded value.
 The literal and distance alphabets occupy consecutive slices.} //
{16 17 18 0 8 7 9 6 10 5 11 4 12 3 13 2 14 1 15} inflate.order /l
{3 4 5 6 7 8 9 10 11 13 15 17 19 23 27 31 35 43 51 59 67 83 99 115 131 163 195 227 258} inflate.lengths /l
{0 0 0 0 0 0 0 0 1 1 1 1 2 2 2 2 3 3 3 3 4 4 4 4 5 5 5 5 0} inflate.lengthBits /l
{1 2 3 4 5 7 9 13 17 25 33 49 65 97 129 193 257 385 513 769 1025 1537 2049 3073 4097 6145 8193 12289 16385 24577} inflate.distances /l
{0 0 0 0 1 1 2 2 3 3 4 4 5 5 6 6 7 7 8 8 9 9 10 10 11 11 12 12 13 13} inflate.distanceBits /l
{inflate.counts l- inflate.symbols l- 0 inflate.start#} 'inflate.clearTrees' ><
{ 0 inflate.frequencies l } inflate.zero$
{ inflate.codes n~ inflate.start~ add inflate.width [l]
  {~inflate.width~} 0 eq <-? //
  inflate.frequencies {~inflate.width~} inflate.freq [l]
  {~inflate.freq~} inc inflate.frequencies {~inflate.width~} l=
  0 inflate.symbols l } inflate.count$
{ inflate.frequencies n~ inc inflate.freq [l]
  {~inflate.freq~} inflate.counts l
  {~inflate.next~} inflate.positions l
  {~inflate.next~} {~inflate.freq~} add inflate.next#
  inflate.free~ 2 mul {~inflate.freq~} sub inflate.free#
  inflate.free~ 0 lt {{oversubscribed-tree} inflate.stop} when } inflate.level$
{ inflate.codes n~ inflate.start~ add inflate.width [l]
  {~inflate.width~} 0 eq <-? //
  inflate.positions {~inflate.width~} inflate.place [l]
  n~ inflate.symbols {~inflate.place~} l=
  {~inflate.place~} inc inflate.positions {~inflate.width~} l= } inflate.placeSymbol$
{1 frame inflate.size#
    inflate.frequencies l- 16 inflate.zero &&&
    inflate.positions l- 0 inflate.positions l
    inflate.symbols inflate.next #l {~inflate.next~} inflate.firstSymbol#
    inflate.size~ inflate.count &&&
    1 inflate.free# 15 inflate.level &&&
    inflate.free~ 0 gt
      {inflate.complete~ 1 eq {{incomplete-tree} inflate.stop} when
       inflate.frequencies 1 inflate.ones [l] {~inflate.next~} inflate.firstSymbol~ sub {~inflate.ones~} ne {{incomplete-tree} inflate.stop} when} when
    inflate.size~ inflate.placeSymbol &&&
 endframe} 'inflate.tree' ><

{Read the transmitted code most significant bit first, subtracting
 the symbols at each shorter length before descending a level.} //
{ inflate.depth~ 15 == {{invalid-code} inflate.stop} when
  inflate.have~ 0 == inflate.pull.? //
  inflate.ok not <-? //
  {A single code bit needs no variable-width field or power operation.} //
  inflate.acc~ 2 % =~ inflate.bit#
  inflate.acc~ inflate.bit~ - =~ 2 / =~ inflate.acc#
  inflate.have:
  inflate.code~ 2 * =~ inflate.bit~ + =~ inflate.code#
  inflate.counts inflate.treeBase~ inflate.depth~ add inflate.freq [l]
  inflate.depth;
  inflate.code~ {~inflate.freq~} << <-? //
  inflate.code~ {~inflate.freq~} - =~ inflate.code#
  inflate.index~ {~inflate.freq~} + =~ inflate.index#
  inflate.descend.. } inflate.descend$
{ 0 inflate.depth# 0 inflate.code# 0 inflate.symbol#
  inflate.descend. inflate.ok not <-? //
  inflate.symbols inflate.index~ inflate.code~ add inflate.chosen [l]
  {~inflate.chosen~} inflate.symbol# } inflate.decode$
{0 inflate.treeBase# 0 inflate.index# inflate.decode.} 'inflate.literal' ><
{15 inflate.treeBase# {~inflate.distanceStart~} inflate.index# inflate.decode.} 'inflate.distance' ><

{ {~inflate.widthValue~} inflate.codes l } inflate.repeat$
{2 frame inflate.widthValue@ inflate.amount@
    {~inflate.amount~} inflate.repeat &&&
 endframe} 'inflate.run' ><
{inflate.clearTrees 0 inflate.complete#
 inflate.literalCount~ inflate.tree
 inflate.symbols inflate.distanceStart #l
 inflate.literalCount~ inflate.start# inflate.distanceCount~ inflate.tree} 'inflate.pair' ><
{inflate.codes l-
 144 8 inflate.run 112 9 inflate.run 24 7 inflate.run 8 8 inflate.run
 32 5 inflate.run 288 inflate.literalCount# 32 inflate.distanceCount# inflate.pair} 'inflate.fixed' ><

{ inflate.order n~ inflate.entry [l]
  3 inflate.bits inflate.codes {~inflate.entry~} l= } inflate.codeLength$
{ inflate.ok not <-? //
  inflate.codes inflate.used #l
  {~inflate.used~} inflate.required~ eq <-? //
  inflate.literal inflate.ok not <-? //
  1 inflate.copies# inflate.symbol~ inflate.repeated#
  inflate.symbol~ 16 eq
    {{~inflate.used~} 0 eq {{missing-previous-length} inflate.stop} when
     inflate.codes -1 inflate.previous [l] {~inflate.previous~} inflate.repeated#
     2 inflate.bits 3 add inflate.copies#} when
  inflate.symbol~ 17 eq {0 inflate.repeated# 3 inflate.bits 3 add inflate.copies#} when
  inflate.symbol~ 18 eq {0 inflate.repeated# 7 inflate.bits 11 add inflate.copies#} when
  inflate.copies~ {~inflate.used~} add inflate.required~ gt {{long-repeat} inflate.stop} when
  inflate.ok not <-? //
  inflate.copies~ inflate.repeated~ inflate.run
  inflate.expand.. } inflate.expand$
{ 5 inflate.bits 257 add inflate.literalCount#
  5 inflate.bits 1 add inflate.distanceCount#
  4 inflate.bits 4 add inflate.codeCount#
  inflate.literalCount~ 286 gt {{invalid-literal-count} inflate.stop} when
  inflate.ok not <-? //
  inflate.codes l- 19 0 inflate.run inflate.codeCount~ inflate.codeLength &&&
  inflate.clearTrees 1 inflate.complete# 19 inflate.tree
  inflate.codes l- inflate.literalCount~ inflate.distanceCount~ add inflate.required#
  inflate.expand. inflate.ok not <-? //
  inflate.codes 256 inflate.terminator [l]
  {~inflate.terminator~} 0 eq {{missing-terminator} inflate.stop} when
  inflate.pair } inflate.dynamic$

{A match may copy bytes it just produced. Double the known prefix
 until it covers the requested length, even for distance one.} //
{ inflate.known~ inflate.take~ ge <-? //
  {~inflate.piece~~inflate.piece~} inflate.piece@
  inflate.known~ 2 mul inflate.known#
  inflate.grow.. } inflate.grow$
{ inflate.take~ inflate.left~ gt {{expansion-limit} inflate.stop} when
  inflate.ok not <-? //
  {~inflate.out~~inflate.piece~} inflate.out@
  inflate.usedOut~ inflate.take~ add inflate.usedOut#
  inflate.left~ inflate.take~ sub inflate.left# } inflate.append$
{Most matches point into the current output. Read that slice directly.
 A match crossing a checkpoint needs only the tail of the history and
 the beginning of the current window. Overlap is handled by grow.} //
{ {~inflate.out~} inflate.usedOut~ inflate.back~ sub inflate.known~ bytepart inflate.piece@ } inflate.local$
{ {~inflate.history~} inflate.from~ inflate.known~ bytepart inflate.piece@ } inflate.prior$
{ inflate.back~ inflate.usedOut~ le inflate.local.? <-? //
  inflate.kept~ inflate.from~ sub inflate.tail#
  inflate.known~ inflate.tail~ le inflate.prior.? <-? //
  {~inflate.history~} inflate.from~ inflate.tail~ bytepart inflate.prefix@
  {~inflate.out~} 0 inflate.known~ inflate.tail~ sub bytepart inflate.suffix@
  {~inflate.prefix~~inflate.suffix~} inflate.piece@ } inflate.copy$
{ inflate.symbol~ 285 gt {{reserved-length} inflate.stop} when
  inflate.ok not <-? //
  inflate.symbol~ 257 sub inflate.lengthCode#
  inflate.lengths inflate.lengthCode~ inflate.minimum [l]
  inflate.lengthBits inflate.lengthCode~ inflate.extra [l]
  {~inflate.extra~} inflate.bits {~inflate.minimum~} add inflate.take#
  inflate.distance
  inflate.symbol~ 29 gt {{reserved-distance} inflate.stop} when
  inflate.ok not <-? //
  inflate.distances inflate.symbol~ inflate.minimum [l]
  inflate.distanceBits inflate.symbol~ inflate.extra [l]
  {~inflate.extra~} inflate.bits {~inflate.minimum~} add inflate.back#
  inflate.kept~ inflate.usedOut~ add inflate.back~ sub inflate.from#
  inflate.from~ 0 lt {{invalid-distance} inflate.stop} when
  inflate.ok not <-? //
  inflate.take~ inflate.back~ min inflate.known#
  inflate.copy.
  inflate.known~ inflate.take~ lt
    {inflate.grow. {~inflate.piece~} 0 inflate.take~ bytepart inflate.piece@} when
  inflate.append. } inflate.match$
{ inflate.literal inflate.ok not <-? //
  inflate.symbol~ 256 eq {0 inflate.active#} when
  inflate.active~ 0 eq <-? //
  inflate.symbol~ 256 lt
    {1 inflate.take# inflate.symbol~ le8 inflate.piece@ inflate.append.}
    {inflate.match.} if } inflate.compressed$

{Stored blocks and uncompressed ZIP entries share the bulk copy.} //
{ inflate.remaining~ 65535 inflate.usedOut~ sub min inflate.take#
  inflate.take~ 0 gt
   {{~inflate.path~} inflate.at~ inflate.take~ readbytes
    {inflate.piece@ inflate.append.
     inflate.at~ inflate.take~ add inflate.at#
     inflate.remaining~ inflate.take~ sub inflate.remaining#}
    {inflate.stop} if} when
  inflate.remaining~ 0 eq {0 inflate.active#} when } inflate.stored$
{ inflate.align 16 inflate.bits inflate.remaining#
  16 inflate.bits inflate.remaining~ add 65535 ne {{invalid-stored-length} inflate.stop} when
  inflate.at~ inflate.remaining~ add inflate.end~ gt {{truncated-block} inflate.stop} when } inflate.uncompressed$
{ 1 inflate.bits inflate.final# 2 inflate.bits inflate.kind#
  1 inflate.active#
  inflate.kind~ 0 eq {inflate.uncompressed.} when
  inflate.kind~ 1 eq {inflate.fixed} when
  inflate.kind~ 2 eq {inflate.dynamic.} when
  inflate.kind~ 3 eq {{reserved-block} inflate.stop} when } inflate.block$
{ inflate.ok not <-? //
  inflate.usedOut~ inflate.chunkSize ge <-? //
  inflate.active~ 0 eq
    {inflate.final~ 1 eq {1 inflate.done#} {inflate.block.} if} when
  inflate.done~ 1 eq <-? //
  inflate.ok not <-? //
  inflate.kind~ 0 eq {inflate.stored.} {inflate.compressed.} if
  inflate.pump.. } inflate.pump$

{A checkpoint owns only the last 32 KiB. Preserve the bit cursor,
 current code tables and partial stored-block length across pulls.} //
{ {~inflate.out~} inflate.crc~ crc32extend inflate.crc#
  inflate.written~ inflate.usedOut~ add inflate.written#
  inflate.kept~ inflate.usedOut~ add inflate.availableOut#
  inflate.availableOut~ inflate.historySize min inflate.kept#
  {~inflate.history~~inflate.out~} inflate.availableOut~ inflate.kept~ sub
    inflate.kept~ bytepart inflate.history@ } inflate.checkpoint$
{inflate.align 0 inflate.final# 0 inflate.active# 0 inflate.done# 0 inflate.remaining# 0 inflate.kind#
 {} inflate.history@ 0 inflate.kept# 0 inflate.crc# 0 inflate.written#} 'inflate.member' ><
{4 frame inflate.limit@ inflate.extent@ inflate.origin@ inflate.path@
   {} inflate.error@ 0 inflate.base# 0 inflate.available#
   {~inflate.limit~} le32 drop {{invalid-expansion-limit} inflate.stop} unless
   {~inflate.limit~} inflate.left# {~inflate.origin~} inflate.at# inflate.at~ {~inflate.extent~} add inflate.end#
   inflate.member
 endframe} 'inflate.open' ><
{ {} inflate.out@ 0 inflate.usedOut# inflate.pump.
  inflate.ok not <-? //
  inflate.checkpoint. } inflate.step$
{0 frame inflate.step.
    inflate.ok {{~inflate.out~} yes} {{~inflate.error~} no} if
 endframe} 'inflate.pullBlock' ><
endframe
