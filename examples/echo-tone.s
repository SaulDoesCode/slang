{48 kHz triangle. Supply a period of 64, 96, 128 or 256 samples.} //
args 0 period [l] period~ 0 + =~ cycle#
{n~ indices l} fill$ 3072 fill &&&
⟪indices…⟫ i# cycle~ 2 * =~ twice# i~ cycle~ % =~ 4 * =~ twice~ - =~ phase# 0 phase~ - =~ negative# phase~ 0 << negative~ phase#? // i~ envelope# 3071 i~ - =~ left# left~ 32 % =~ rest# left~ rest~ - =~ 32 / =~ tail# tail~ envelope~ << tail~ envelope#? // envelope~ 96 >> 96 envelope#? // phase~ cycle~ - =~ envelope~ * =~ ⨝ pcm into
pcm samples l/ samples~ >
