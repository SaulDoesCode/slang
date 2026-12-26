{The compiler prepends the shared choose definition from walk.s.} //
alphabet <_ width <_ mask <_
{~width~} 2 packed byte_le 2 <--! //
{~packed~} decoded byte_uint {~decoded~} links#
links~ 256 >> 2 <--? //
links~ 0 == 2 <--? //
{~alphabet~} {~protocol~} = 2 <--! //
{~mask~} stops /l stops count #l
count~ 1 << 2 <--? //
count~ 32768 >> 2 <--? //
choose. stride~ >
