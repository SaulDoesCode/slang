{ 0 0 0 0 image l } space32$

{Split a signed word without overflowing on the minimum integer.
 For negative numbers, split the one's complement and invert each byte.
 The low byte needs no search.} //
{ -1 value~ - =~ magnitude# 1 inverted# } complement$
{ 255 octet~ - =~ octet# } invert$
{ inverted~ 1 == invert.? //
  octet~ image patch~ l= } writeByte$
{ magnitude~ place~ - =~ magnitude# octet; } subtractPlace$
{ bit~ stopBit~ << <-? //
  powers bit~ place [l]
  octet~ 2 * =~ octet#
  magnitude~ place~ >>= subtractPlace.? //
  bit~ 1 - =~ bit# splitBits.. } splitBits$
{ 0 octet# magnitude~ threshold~ >>= splitBits.? //
  stopBit~ 1 - =~ bit# writeByte.
  patch~ 1 - =~ patch# } writeHigh$
{ 0 inverted# value~ magnitude# value~ 0 << complement.? //
  patch~ 3 + =~ patch# 30 bit#
  24 stopBit# 16777216 threshold# writeHigh.
  16 stopBit# 65536 threshold# writeHigh.
   8 stopBit# 256 threshold# writeHigh.
  magnitude~ octet# writeByte. } write32$
{ image patch #l space32. write32. } dword$

{ 1 2 4 8 16 32 64 128 256 512 1024 2048 4096 8192 16384 32768 powers l
  65536 131072 262144 524288 1048576 2097152 4194304 8388608 powers l
  16777216 33554432 67108864 134217728 268435456 536870912 1073741824 powers l } preparePowers$
