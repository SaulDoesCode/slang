{Sequential ZIP and gzip reads. Each call returns a hex window or
 a diagnostic. Only successful empty output certifies the whole stream.} //
std/inflate.s.
0 frame _streams.s~ 1 = endframe <-?
0 frame 1 _streams.s#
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
{2 frame inflate.budget@ gzip.path@
   {~gzip.path~} byteextent
   {gzip.size@
    {~gzip.path~} 0 gzip.size~ {~inflate.budget~} inflate.open
    {gzip} inflate.mode@
    gzip.size~ 4294967295 eq {{file-too-large} inflate.stop} when
    inflate.ok {gzip.begin.} when}
   {inflate.error@} if
   inflate.status
 endframe} 'gzipstream' ><

{ inflate.align
  32 inflate.bits inflate.crc~ ne {{bad-crc} inflate.stop} when
  32 inflate.bits inflate.written~ ne {{bad-size} inflate.stop} when
  inflate.ok not <-? //
  inflate.at~ inflate.end~ lt gzip.begin.? // } gzip.finish$
{ inflate.at~ inflate.end~ ne {{bad-extent} inflate.stop} when
  inflate.written~ inflate.expectedSize~ ne {{bad-size} inflate.stop} when
  inflate.crc~ le32 {~inflate.expectedCRC~} differ {{bad-crc} inflate.stop} when } inflate.finishZip$

{ inflate.ok not <-? //
  inflate.done~ 1 eq <-? //
  inflate.pullBlock drop inflate.ok not <-? //
  inflate.done~ 1 eq
   {{~inflate.mode~} {gzip} same {gzip.finish.} {inflate.finishZip.} if} when
  inflate.usedOut~ 0 gt <-? //
  inflate.next.. } inflate.next$
{0 frame {} inflate.out@ inflate.next.
    inflate.ok {{~inflate.out~} yes} {{~inflate.error~} no} if
 endframe} 'inflatechunk' ><

{Collect only verified output. Keep one list of windows until the final
 trailer passes. Joining once avoids copying the growing result at each pull.} //
{ inflatechunk inflate.window@
  inflate.ok not <-? //
  {~inflate.window~} {} same <-? //
  {~inflate.window~} inflate.windows l
  inflate.collect.. } inflate.collect$
{0 frame inflate.windows l- inflate.collect.
    inflate.ok
      {inflate.windows inflate.joined {} l/ inflate.windows l- {~inflate.joined~} {} inflate.joined@ yes}
      {inflate.windows l- {~inflate.error~} no} if
 endframe} 'inflateall' ><
endframe
