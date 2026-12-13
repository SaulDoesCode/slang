{One second at 48000 Hz. A 128-sample triangle gives 375 Hz. The first and last 256 samples ramp the gain.} //
{n~ indices l} index$  48000 index &&&
⟪indices…⟫ i#  i~ 128 % =~ 32 / =~ 2 - =~ phase#  0 phase~ - =~ neg#  phase~ 0 << neg~ phase#? // i~ gain#  47999 i~ - =~ left#  left~ gain~ << left~ gain#? // gain~ 256 >> 256 gain#? // phase~ 1 - =~ gain~ * =~ 512 / =~ ⨝ samples into
samples text l/ text~ >
