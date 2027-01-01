{ 0 0 0 0 image l } space32$

{For an unsigned half, low minus the half equals -256 times
 the high byte. Modulo 257 that gives the high byte directly.} //
{ halfValue~ 256 mod halfLow#
  halfLow~ halfValue~ sub 257 mod halfHigh# } splitHalf$

{Subtracting the low half rounds down to a multiple of 65536,
 even at the signed minimum. Modulo 65535 the multiplier is one.
 For a negative quotient add one to wrap at 65536 instead.} //
{ upperHalf; } wrapHalf$
{ value~ 65536 mod lowerHalf#
  value~ lowerHalf~ sub 65535 mod upperHalf#
  value~ 0 lt wrapHalf.? // } splitWord$

{ splitHalf. halfLow~ image patch~ l= patch;
  halfHigh~ image patch~ l= } patchHalf$
{ splitWord. lowerHalf~ halfValue# patchHalf.
  patch; upperHalf~ halfValue# patchHalf.
  patch~ 3 sub patch# } write32$
{ splitHalf. halfLow~ image l halfHigh~ image l } appendHalf$
{ splitWord. lowerHalf~ halfValue# appendHalf.
  upperHalf~ halfValue# appendHalf. } dword$
