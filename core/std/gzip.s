{std/gzip.s  One deterministic gzip member from hex or text.} //
std/streams.s.
0 frame _gzip.s~ 1 = endframe <-?
0 frame 1 _gzip.s#

{File budgets count bytes of input and expanded data separately.} //
{2 frame :limit@ :path@
    {~:limit~} le32 drop { {~:limit~} 0 gt } when
    {~:path~} {~:limit~}
    {gzip.fileopen {drop inflateall} when}
    {drop drop {invalid archive budget} no} if
 endframe} 'gunzipfilelimit' ><
{archivebudget gunzipfilelimit} 'gunzipfile' ><

{Magic, DEFLATE, no flags, epoch timestamp, default speed, unknown OS.} //
{1f8b08000000000000ff} 'gzip.header' ><
{10 8 add}             'gzip.overhead' ><   {header plus CRC and length} //

{1 frame :source@
    {~:source~} crc32   le32 :checksum@
    {~:source~} bytelen le32 :length@
    {~:checksum~~:length~}
 endframe} 'gzip.trailer' ><

{2 frame :body@ gzip.trailer :trailer@ gzip.header :header@
    {~:header~~:body~~:trailer~} yes
 endframe} 'gzip.assemble' ><

{dup bytelen gzip.overhead add bytecapacity gt
 {drop drop {gzip-too-large} no} {gzip.assemble} if} 'gzip.member' ><

{1 frame dup deflatebytes {gzip.member} {nip no} if endframe} 'gzipbytes' ><
{asbytes gzipbytes} 'gziptext' ><

{2 frame swap 0 0 readbytes {gzipbytes} when
    {{-} swap publishbytes} {nip no} if
 endframe} 'gzipfile' ><
endframe
