{Sequential ZIP and gzip reads. Each call returns a hex window or
 a diagnostic. Only successful empty output certifies the whole stream.} //
std/inflate.s.
0 frame _streams.s~ 1 = endframe <-?
0 frame 1 _streams.s#
{64 1024 mul 1024 mul} 'archivebudget' ><
{call-stream-open} inflate.error@
{inflate.ok {{} yes} {{~inflate.error~} no} if} 'inflate.status' ><

{Gzip optional fields occur in extra, filename, comment and CRC order.} //
{1 frame :flag@ gzip.flags~ :flag~ 2 mul mod :flag~ ge endframe} 'gzip.has' ><
{ inflate.ok not <-? //
  8 inflate.bits 0 eq <-? //
  gzip.skipString.. } gzip.skipString$
{ inflate.at~ gzip.headerStart~ sub gzip.headerBytes#
  {~inflate.path~} gzip.headerStart~ gzip.headerBytes~ readbytes
  {crc32 65536 mod gzip.headerCRC#
   16 inflate.bits gzip.headerCRC~ ne {{bad-header-crc} inflate.stop} when}
  {inflate.stop} if } gzip.checkHeader$
{ inflate.member inflate.at~ gzip.headerStart#
  16 inflate.bits 35615 ne {{bad-gzip-magic} inflate.stop} when
  8 inflate.bits 8 ne {{bad-gzip-method} inflate.stop} when
  8 inflate.bits gzip.flags#
  gzip.flags~ 32 ge {{reserved-gzip-flags} inflate.stop} when
  inflate.ok not <-? //
  6 inflate.at~ add inflate.at#   {timestamp, extra flags and OS} //
  4 gzip.has {16 inflate.bits inflate.at~ add inflate.at#} when
  8 gzip.has {gzip.skipString.} when
  16 gzip.has {gzip.skipString.} when
  2 gzip.has {gzip.checkHeader.} when
  inflate.at~ 8 add inflate.end~ gt {{truncated-gzip} inflate.stop} when } gzip.begin$
{A stream limits expansion. A whole-file read also limits the
 compressed extent before the first header is read.} //
{3 frame gzip.inputLimit@ inflate.budget@ gzip.path@
   {Reset the decoder even if the extent probe fails. A failed
    open must never expose the previous member's cursor or history.} //
   {} gzip.problem@
   {~gzip.path~} byteextent {gzip.size@} {gzip.problem@ 0 gzip.size@} if
   {~gzip.path~} 0 {~gzip.size~} {~inflate.budget~} inflate.open
   {gzip} inflate.mode@
   {~gzip.problem~} {} differ {{~gzip.problem~} inflate.stop} when
   {~gzip.size~} 4294967295 eq {{file-too-large} inflate.stop} when
   {~gzip.size~} {~gzip.inputLimit~} gt {{archive input exceeds budget} inflate.stop} when
   inflate.ok {gzip.begin.} when clear
   inflate.status
 endframe} 'gzip.open' ><
{4294967295 gzip.open} 'gzipstream' ><
{dup gzip.open}        'gzip.fileopen' ><

{ inflate.align
  32 inflate.bits inflate.crc~ ne {{bad-crc} inflate.stop} when
  32 inflate.bits inflate.written~ ne {{bad-size} inflate.stop} when
  inflate.ok not <-? //
  inflate.at~ inflate.end~ lt gzip.begin.? // } gzip.finish$
{ inflate.at~ inflate.end~ ne {{bad-extent} inflate.stop} when
  inflate.written~ inflate.expectedSize~ ne {{bad-size} inflate.stop} when
  inflate.crc~ le32 {~inflate.expectedCRC~} differ {{bad-crc} inflate.stop} when } inflate.finishZip$

{One pass advances a block, checks its trailer and prepares the
 next member. Whole reads and single-window reads share the pass.} //
{ {~inflate.mode~} {gzip} same {gzip.finish.} {inflate.finishZip.} if } inflate.finish$
{ inflate.step. inflate.ok not <-? //
  inflate.done~ 1 eq inflate.finish.? // } inflate.advance$
{ inflate.ok not <-? //
  inflate.done~ 1 eq <-? //
  inflate.advance.
  inflate.usedOut~ 0 gt <-? //
  inflate.next.. } inflate.next$
{0 frame {} inflate.out@ inflate.next.
    inflate.ok {{~inflate.out~} yes} {{~inflate.error~} no} if
 endframe} 'inflatechunk' ><

{Keep windows private until the last trailer passes. An empty
 member can be followed by more data, so check the done flag.} //
{ inflate.ok not <-? //
  inflate.done~ 1 eq <-? //
  inflate.advance.
  inflate.usedOut~ 0 gt {~inflate.out~} inflate.windows l? //
  inflate.collect.. } inflate.collect$
{0 frame inflate.windows l- inflate.collect. clear
    inflate.ok
      {inflate.windows inflate.joined {} l/ inflate.windows l- {~inflate.joined~} {} inflate.joined@ yes}
      {inflate.windows l- {~inflate.error~} no} if
 endframe} 'inflateall' ><
endframe
