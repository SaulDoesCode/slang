{std/bytes.s  Byte strings use hex pairs. Operations use byte offsets.
 Each primitive preserves earlier operands and returns a value with ow
 set or a diagnostic with ow clear. Integers use little endian order.} //
0 \( _bytes.s~ 1 \= \) <-?
0 \( 1 _bytes.s#
std/core.s.
{1 \( _bo \to_hex {~_bo~} \)} 'asbytes' ><
{1 \( _bo \from_hex {~_bo~} \)} 'astext' ><
{1 \( _bo \byte_len {~_bo~} \)} 'bytelen' ><
{1 \( _bo \byte_crc {~_bo~} \)} 'crc32' ><
{1 \( _bo \byte_uint {~_bo~} \)} 'levalue' ><
{1 \( 1 _bo \byte_le {~_bo~} \)} 'le8' ><
{1 \( 2 _bo \byte_le {~_bo~} \)} 'le16' ><
{1 \( 4 _bo \byte_le {~_bo~} \)} 'le32' ><
{2 \( _bo \byte_cmp {~_bo~} \)} 'byteorder' ><
{2 \( _bo \byte_common {~_bo~} \)} 'commonbytes' ><
{2 \( _bo \byte_pad {~_bo~} \)} 'padbytes' ><
{3 \( _bo \byte_slice {~_bo~} \)} 'bytepart' ><
{3 \( _bo \byte_read {~_bo~} \)} 'readbytes' ><
{3 \( _bo \byte_publish {~_bo~} \)} 'publishbytes' ><

{One or two byte unsigned LEB128 for inline record sizes and offsets.} //
{_bv~ 128 mod 128 add le8 _blo@ _bv~ _bv~ 128 mod sub 128 div le8 _bhi@
 {~_blo~~_bhi~} yes} '_blong' ><
{{varint-error} no} '_berror' ><
{Return the status of the preceding byte command as a guard input.} //
{0 \( 0 _bok# 1 _bok#? \// \) _bok~} '_bstatus' ><
{{~_btest~} levalue _bv# _bv~ 16383 {>>} check {_berror}
 {_bv~ 128 {<<} check {_bv~ le8} {_blong} guard} guard} '_bvalid' ><
{1 \( le16 _btest@ _bstatus {_bvalid} {_berror} guard \)} 'var14' ><
{{~_bsrc~} 1 1 bytepart levalue _bhigh#
 _bhigh~ 0 {>>} check {_bhigh~ 128 {<<} check {_bhigh~ 128 mul _bfirst~ 128 sub add yes} {_berror} guard} {_berror} guard} '_bsecond' ><
{{~_bsrc~} 0 1 bytepart levalue _bfirst#
 _bfirst~ 128 {<<} check {_blen~ 1 {==} check {_bfirst~ yes} {_berror} guard}
 {_blen~ 2 {==} check {_bsecond} {_berror} guard} guard} '_bdecode' ><
{1 \( _bsrc@ {~_bsrc~} bytelen _blen@ _bstatus {_blen~ 0 {>>} check {_bdecode} {_berror} guard} {_berror} guard \)} 'unvar14' ><
\)
