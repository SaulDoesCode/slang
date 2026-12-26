{std/zip.s  Deterministic single-disk ZIP archives with stored entries.
 Files are hex byte strings. Names are relative UTF-8 paths.
 A failed addition blocks publication until the next zipnew.} //
0 \( _zip.s~ 1 \= \) <-?
0 \( 1 _zip.s#
std/bytes.s.

{0 \( {} _zerr@ 0 _zn# 0 _zoff# 0 _zdirsize#
 _znames \l- _zlocal \l- _zcentral \l- yes \)} 'zipnew' ><
{0 \( _zn~ \)} 'zipcount' ><
{0 \( {~_zerr~} \)} 'ziperror' ><
{{~_zerr~} {} same} '_zok' ><
{{invalid-name} _zerr@} '_zbadname' ><
{{~_zpath~} swap findbytes 0 ge {_zbadname} when} '_zforbid' ><
{_znames n~ _zold \[l]
 {~_zold~} {~_zname~} same {{duplicate-name} _zerr@} when
 {~_zold~} {~_zname~2f} findbytes 0 eq {{path-conflict} _zerr@} when
 {~_zname~} {~_zold~2f} findbytes 0 eq {{path-conflict} _zerr@} when} _zunique$
{{~_zfilename~} asbytes _zname@
 {~_zname~} bytelen _zlen#
 _zlen~ 65535 gt {_zbadname} when
 {2f~_zname~2f} _zpath@
 00 _zforbid 5c _zforbid 3a _zforbid 2f2f _zforbid
 2f2e2f _zforbid 2f2e2e2f _zforbid
 _zok {_zn~ _zunique \&&&} when} '_zvalidate' ><

{Store the same size, CRC and UTF-8 bytes in the local and central records.
 The fixed DOS timestamp is 1980-01-01 at midnight.} //
{{~_zdata~} crc32 le32 _zcrc@
 {~_zsize~} le32 _zsz@ _zlen~ le16 _znl@ _zoff~ le32 _zpos@
 {14000008000000002100~_zcrc~~_zsz~~_zsz~~_znl~0000} _zcommon@
 {504b0304~_zcommon~~_zname~~_zdata~} _zlocal \l
 {504b01021400~_zcommon~00000000000000000000~_zpos~~_zname~} _zcentral \l
 {~_zname~} _znames \l _zn;
 _znext~ _zoff# _zdirnext~ _zdirsize#} '_zstore' ><
{_zoff~ 30 add _zlen~ add {~_zsize~} add _znext#
 _zdirsize~ 46 add _zlen~ add _zdirnext#
 _znext~ _zdirnext~ add 22 add 16777216 gt
 {{archive-too-large} _zerr@} {_zstore} if} '_zappend' ><
{2 \( _zdata@ _zfilename@
 _zok {_zn~ 65534 ge {{too-many-files} _zerr@} {_zvalidate} if} when
 _zok {{~_zdata~} bytelen _zsize@ {_zappend} {{invalid-hex} _zerr@} if} when
 {} _zdata@ _zok \)} 'zipadd' ><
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
