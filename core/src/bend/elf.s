{Linux x86-64. Link a postfix tree of terminal blocks into one RX segment.
 Each stack item has hex bytes and a byte count. Branches skip the true
 subtree on a failed comparison. There are no external symbols.} //
{0 1 2 3 4 5 6 7 8 9 a b c d e f} digits /l
{ value~ 16 % =~ digit#
  digits digit~ nib [l]
  value~ digit~ - =~ 16 / =~ value# } nibble$
{ nibble. {~nib~} low@ nibble. {~hex~~nib~~low~} hex@ } byte$
{ {} hex@ 4 byte &&& } le$
{ {} hex@ byte. } u8$
{ bound~ value# u8. {833c24~hex~} test@ 4 width# } cmp8$
{ bound~ value# le. {813c24~hex~} test@ 7 width# } cmp32$
{ leftsize~ value# u8. jump~ 10 - =~ short#
  {~test~~short~~hex~} test@ width~ 2 + =~ width# } near$
{ leftsize~ value# le.
  {~test~0f~jump~~hex~} test@ width~ 6 + =~ width# } far$
{ sizes -l $~ rightsize# codes -l {~$~} right@
  sizes -l $~ leftsize# codes -l {~$~} left@
  fields 1 jump [l] fields 2 bound [l]
  bound~ 128 << cmp8.? //
  bound~ 128 >>= cmp32.? //
  leftsize~ 128 << near.? //
  leftsize~ 128 >>= far.? //
  {~test~~left~~right~} codes l
  leftsize~ rightsize~ + =~ width~ + =~ sizes l } branch$
{ fields 1 rcword [l] fields 2 length [l] fields 3 payload [l]
  rcword~ value# le. {bf~hex~b83c0000000f05} finish@
  length~ 0 == {~finish~} codes l? 12 sizes l? <-? //
  length~ value# le.
  {e8~hex~~payload~5eba~hex~bf01000000b8010000000f05~finish~} codes l
  length~ 35 + =~ sizes l } leaf$
{Only the low exit byte survives. Signed byte immediates have the same
 low bits as unsigned ones. Fold common scales and offsets into one LEA.} //
{ fields 1 scale [l] fields 2 bias [l]
  bias~ value# u8. {~hex~} displacement@
  scale~ value# u8.
  {6bf8~hex~83c7} math@ 16 size#
  scale~ 1 == {8d78} math@? 13 size#? //
  scale~ 2 == {8d7c00} math@? 14 size#? //
  scale~ 3 == {8d7c40} math@? 14 size#? //
  scale~ 5 == {8d7c80} math@? 14 size#? //
  scale~ 9 == {8d7cc0} math@? 14 size#? //
  {8b0424~math~~displacement~b83c0000000f05} codes l size~ sizes l } affine$
{ row <_ {~row~} fields /l fields 0 op [l]
  {~op~} {branch} = branch.? //
  {~op~} {leaf} = leaf.? //
  {~op~} {affine} = affine.? //
} link$
count <_ count~ link &&&
sizes 0 length [l] codes 0 code [l]
length~ 120 + =~ value# le.
{7f454c4602010100000000000000000002003e00010000007800400000000000} >
{4000000000000000000000000000000000000000400038000100000000000000} >
{0100000005000000000000000000000000004000000000000000400000000000} >
{~hex~00000000~hex~000000000010000000000000} >
{~code~} >
