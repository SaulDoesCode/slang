{std/zip.s  Deterministic single-disk ZIP archives with optional DEFLATE.
 Files are hex byte strings. Names are relative UTF-8 paths.
 A failed addition blocks publication until the next zipnew.} //
0 \( _zip.s~ 1 \= \) <-?
0 \( 1 _zip.s#
std/entries.s.

{0 \( {} _zerr@ 0 _zn# 0 _zoff# 0 _zdirsize# 0 _zlen# 0 _zcompress#
 _znames \l- _zlocal \l- _zcentral \l- yes \)} 'zipnew' ><
{0 \( _zn~ \)} 'zipcount' ><
{0 \( {~_zerr~} \)} 'ziperror' ><
{{~_zerr~} {} same} '_zok' ><
{_znames n~ _zold \[l]
 {~_zold~} {~_zname~} entrycheck {drop} {_zerr@} if} _zunique$
{{~_zfilename~} entryname
 {_zname@ {~_zname~} bytelen _zlen#
  _zlen~ 65535 gt {{invalid-name} _zerr@} when
  _zok {_zn~ _zunique \&&&} when} {_zerr@} if} '_zvalidate' ><
{1 _zcompress#} 'zipcompress' ><
{0 _zcompress#} 'zipstore' ><
{{0000} _zmethod@ {~_zdata~} _zbody@ {~_zsize~} _zpacked#
 _zcompress~ 1 eq
 {{~_zdata~} deflatebytes
  {_ztry@ {~_ztry~} bytelen _ztrial#
   _ztrial~ _zpacked~ lt
   {{0800} _zmethod@ {~_ztry~} _zbody@ _ztrial~ _zpacked#} when
   {} _ztry@} {drop} if} when} '_zpack' ><

{Store the same size, CRC and UTF-8 bytes in the local and central records.
 The fixed DOS timestamp is 1980-01-01 at midnight.} //
{{~_zdata~} crc32 le32 _zcrc@
 {~_zsize~} le32 _zsz@ _zlen~ le16 _znl@ _zoff~ le32 _zpos@
 _zpacked~ le32 _zcs@
 {14000008~_zmethod~00002100~_zcrc~~_zcs~~_zsz~~_znl~0000} _zcommon@
 {504b0304~_zcommon~~_zname~~_zbody~} _zlocal \l
 {504b01021400~_zcommon~00000000000000000000~_zpos~~_zname~} _zcentral \l
 {~_zname~} _znames \l _zn;
 _znext~ _zoff# _zdirnext~ _zdirsize#} '_zstore' ><
{_zpack _zoff~ 30 add _zlen~ add _zpacked~ add _znext#
 _zdirsize~ 46 add _zlen~ add _zdirnext#
 _znext~ _zdirnext~ add 22 add 16777216 gt
 {{archive-too-large} _zerr@} {_zstore} if} '_zappend' ><
{2 \( _zdata@ _zfilename@
 _zok {_zn~ 65534 ge {{too-many-files} _zerr@} {_zvalidate} if} when
 _zok {{~_zdata~} bytelen _zsize@ {_zappend} {{invalid-hex} _zerr@} if} when
 {} _zbody@ {} _zdata@ _zok \)} 'zipadd' ><
{asbytes zipadd} 'ziptext' ><
{_zlocal _zfiles {} \l/ _zcentral _zdir {} \l/
 _zn~ le16 _zcount@ _zoff~ le32 _zstart@ _zdirsize~ le32 _zlength@
 {~_zfiles~~_zdir~504b050600000000~_zcount~~_zcount~~_zlength~~_zstart~0000}
 {} _zfiles@ {} _zdir@ yes} '_zfinish' ><
{0 \( _zok {_zfinish} {{} no} if \)} 'zipbytes' ><
{2 \( _zsource@ _zentry@
 _zok {{~_zsource~} 0 0 readbytes
 {_zcontent@ {~_zentry~} {~_zcontent~} zipadd {} _zcontent@}
 {_zerr@} if} when _zok \)} 'zipfile' ><
{1 \( _zdest@ _zok
 {{~_zdest~} {-} zipbytes publishbytes {drop} {_zerr@} if} when _zok \)} 'zipsave' ><
zipnew
\)
