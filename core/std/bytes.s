{std/bytes.s  Byte strings use hex pairs. Operations use byte offsets.
 Each primitive preserves earlier operands and returns a value with ow
 set or a diagnostic with ow clear. Integers use little endian order.} //
0 \( _bytes.s~ 1 \= \) <-?
0 \( 1 _bytes.s#
std/core.s.
{16 1024 mul 1024 mul} 'bytecapacity' ><
{1 \( _bo \to_hex {~_bo~} \)} 'asbytes' ><
{1 \( _bo \from_hex {~_bo~} \)} 'astext' ><
{2 \( _bo \byte_view {~_bo~} \)} 'viewbytes' ><
{2 \( _bo \byte_xfind {~_bo~} \)} 'findxor' ><
{256 viewbytes} 'reversebytes' ><
{255 viewbytes} 'invertbytes' ><
{2 \( _bo \byte_power {~_bo~} \)} 'powerbytes' ><
{3 powerbytes} 'cubebytes' ><
{1 \( _bo \byte_square {~_bo~} \)} 'squarebytes' ><
{4 \( _bo \byte_batch {~_bo~} \)} 'batchbytes' ><
{1 \( _bo \byte_hist {~_bo~} \)} 'bytehist' ><
{1 \( _bo \byte_len {~_bo~} \)} 'bytelen' ><
{1 \( _bo \byte_deflate {~_bo~} \)} 'deflatebytes' ><
{1 \( _bo \byte_inflate {~_bo~} \)} 'inflatebytes' ><
{1 \( _bo \byte_gunzip {~_bo~} \)} 'gunzip' ><
{1 \( _bo \byte_crc {~_bo~} \)} 'crc32' ><
{2 frame :next \byte_crc_extend {~:next~} endframe} 'crc32extend' ><
{1 \( _bo \byte_uint {~_bo~} \)} 'levalue' ><
{1 \( 1 _bo \byte_le {~_bo~} \)} 'le8' ><
{1 \( 2 _bo \byte_le {~_bo~} \)} 'le16' ><
{1 \( 4 _bo \byte_le {~_bo~} \)} 'le32' ><
{2 \( _bo \byte_cmp {~_bo~} \)} 'byteorder' ><
{2 \( _bo \byte_find {~_bo~} \)} 'findbytes' ><
{2 \( _bo \byte_common {~_bo~} \)} 'commonbytes' ><
{2 \( _bo \byte_pad {~_bo~} \)} 'padbytes' ><
{3 \( _bo \byte_slice {~_bo~} \)} 'bytepart' ><
{3 \( _bo \byte_read {~_bo~} \)} 'readbytes' ><
{5 \( _bo \byte_patch {~_bo~} \)} 'patchbytes' ><
{3 \( _bo \byte_append {~_bo~} \)} 'appendbytes' ><
{3 \( _bo \byte_publish {~_bo~} \)} 'publishbytes' ><

{Locate EOF using one exact byte per bit of a classic archive offset.
 Only a short read indicates EOF. Preserve all other I/O failures.} //
{ {~extent.error~} {} differ <-? //
  extent.length~ extent.bit~ add extent.trial#
  {~extent.path~} extent.trial~ dec 1 readbytes
  {drop extent.trial~ extent.length#}
  {dup {invalid read length} same {drop} {extent.error@} if} if
  extent.bit~ 2 div extent.bit# } extent.probe$
{1 frame extent.path@ {} extent.error@
    0 extent.length# 2 31 pow extent.bit# 32 extent.probe &&&
    {~extent.error~} {} same {extent.length~ yes} {{~extent.error~} no} if
 endframe} 'byteextent' ><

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

{Canonical unsigned LEB128 for offsets below two MiB.} //
{_bnum~ 128 mod _brem# _bnum~ _brem~ sub 128 div _btop#
 _brem~ 128 add le8 _bhead@ _btop~ var14 _btail@
 {~_bhead~~_btail~} yes} '_bwide' ><
{{~_bcheck~} levalue _bnum#
 _bnum~ 2097151 {>>} check {_berror}
 {_bnum~ 16384 {<<} check {_bnum~ var14} {_bwide} guard} guard} '_b21' ><
{1 \( le32 _bcheck@ _bstatus {_b21} {_berror} guard \)} 'var21' ><
{{~_binput~} 0 1 bytepart levalue _bfirst21#
 _bfirst21~ 128 {<<} check {_berror}
 {{~_binput~} 1 2 bytepart unvar14 _brest@ _bstatus
 {{~_brest~} 128 mul _bfirst21~ 128 sub add yes} {_berror} guard} guard} '_bthree' ><
{1 \( _binput@ {~_binput~} bytelen 3 {==} check
 {_bthree} {{~_binput~} unvar14} guard \)} 'unvar21' ><

{A little-endian index with a high flag bit. Keep the index and tag
 separately addressable for links, stop states and record offsets.} //
{{tag-error} no} '_btagerr' ><
{{~_bidxhex~} levalue _bidx# {~_bflaghex~} levalue _bflag#
 _bidx~ 32768 {<<} check
 {_bflag~ 2 {<<} check {_bflag~ 32768 mul _bidx~ add le16} {_btagerr} guard}
 {_btagerr} guard} '_bpacktag' ><
{2 \( le8 _bflaghex@ _bstatus
 {le16 _bidxhex@ _bstatus {_bpacktag} {_btagerr} guard}
 {drop _btagerr} guard \)} 'tag15' ><
{{~_bword~} levalue _braw# _braw~ 32768 mod _bidx#
 _bidx~ _braw~ _bidx~ sub 32768 div yes} '_bunpacktag' ><
{1 \( _bword@ {~_bword~} bytelen _blength@ _bstatus
 {_blength~ 2 {==} check {_bunpacktag} {_btagerr} guard}
 {_btagerr} guard \)} 'untag15' ><
\)
