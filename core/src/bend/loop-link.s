{Link one numeric Slang program as a single RX segment on Linux x86-64.
 All addresses are byte offsets within image. Label zero is valid.
 A reference records the start of a four-byte field, never an address
 in the compiler process.} //
{ {invalid loop program} > 2 <-- } reject$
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

{ labels label #l -1 labels l } reserve$
{ image pc #l pc~ labels target~ l= } mark$
{ image pc #l pc~ sites l target~ targets l space32. } relative$
{ 232 image l relative. } invoke$
{ 233 image l relative. } jump$
{ 15 132 image l relative. } equal$
{ 15 133 image l relative. } unequal$
{ 15 136 image l relative. } negative$
{ 15 130 image l relative. } below$
{ 15 135 image l relative. } above$
{ 15 131 image l relative. } atLeast$
{ 15 134 image l relative. } atMost$
{ 15 142 image l relative. } nonpositive$
{ 15 128 image l numericFailure~ target# relative. } overflow$
{ ref~ refs~ == <-? //
  sites ref~ site [l] targets ref~ reference [l]
  labels reference~ address [l] address~ 0 << reject.? //
  address~ site~ - =~ delta# delta~ 4 - =~ value#
  site~ patch# write32. ref; relocate.. } relocate$

{ELF64 header and one PT_LOAD. Entry is 0x400078. The only fields
 that depend on the generated program are p_filesz and p_memsz.} //
{ 1 2 4 8 16 32 64 128 256 512 1024 2048 4096 8192 16384 32768 powers l
  65536 131072 262144 524288 1048576 2097152 4194304 8388608 powers l
  16777216 33554432 67108864 134217728 268435456 536870912 1073741824 powers l
  127 69 76 70 2 1 1 0 0 0 0 0 0 0 0 0 image l
  2 0 62 0 1 0 0 0 120 0 64 0 0 0 0 0 image l
  64 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 image l
  0 0 0 0 64 0 56 0 1 0 0 0 0 0 0 0 image l
  1 0 0 0 5 0 0 0 0 0 0 0 0 0 0 0 image l
  0 0 64 0 0 0 0 0 0 0 64 0 0 0 0 0 image l
  image fileSize #l space32. space32.
  image memorySize #l space32. space32.
  0 16 0 0 0 0 0 0 image l } header$
{ pos~ extent~ == <-? //
  image pos~ byte [l] byte~ > pos; publish.. } publish$
{ sites refs #l 0 ref# relocate.
  image extent #l extent~ value#
  fileSize~ patch# write32. memorySize~ patch# write32. } finishImage$
{ finishImage. 0 pos# publish. } link$
