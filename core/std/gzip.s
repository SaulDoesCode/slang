{std/gzip.s  One deterministic gzip member from hex or text.} //
0 \( _gzip.s~ 1 \= \) <-?
0 \( 1 _gzip.s#
std/bytes.s.
{2 \( _bo \fs_gunzip {~_bo~} \)} 'gunzipfilelimit' ><
{67108864 gunzipfilelimit} 'gunzipfile' ><
{1 \( _gzinput@ {~_gzinput~} deflatebytes
 {_gzbody@ {~_gzbody~} bytelen 16777198 gt
  {{gzip-too-large} no}
  {{~_gzinput~} crc32 le32 _gzcrc@ {~_gzinput~} bytelen le32 _gzlen@
   {1f8b08000000000000ff~_gzbody~~_gzcrc~~_gzlen~} yes} if
  {} _gzbody@} when {} _gzinput@ \)} 'gzipbytes' ><
{asbytes gzipbytes} 'gziptext' ><
{2 \( _gzout@ _gzin@ {~_gzin~} 0 0 readbytes
 {gzipbytes {_gzfile@ {~_gzout~} {-} {~_gzfile~} publishbytes {} _gzfile@} when} when \)} 'gzipfile' ><
\)
