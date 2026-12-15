{One 6144-frame mono voice at 48 kHz. Wave, period, peak, attack, decay,
 sustain, release, filter and tap spacing. See ECHO.md for ranges.} //
args 0 shapeArg [l] shapeArg~ 0 + =~ shape#
args 1 periodArg [l] periodArg~ 0 + =~ period#
args 2 peakArg [l] peakArg~ 0 + =~ peak#
args 3 attackArg [l] attackArg~ 0 + =~ attack#
args 4 decayArg [l] decayArg~ 0 + =~ decay#
args 5 sustainArg [l] sustainArg~ 0 + =~ sustain#
args 6 releaseArg [l] releaseArg~ 0 + =~ release#
args 7 modeArg [l] modeArg~ 0 + =~ mode#
args 8 tapArg [l] tapArg~ 0 + =~ tap#
{t# t~ period~ % =~ 256 * =~ numerator#
 numerator~ period~ % =~ residue#
 numerator~ residue~ - =~ period~ / =~ phase#
 phase~ 128 - =~ rampWave# rampWave~ saw#
 0 saw~ - =~ neg# saw~ 0 << neg~ saw#? //
 saw~ 2 * =~ 128 - =~ value#
 shape~ 1 = rampWave~ value#? //
 0 128 - =~ low# 128 pulse# phase~ 128 << low~ pulse#? //
 shape~ 2 = pulse~ value#? //
 0 value~ - =~ inverted# value~ magnitude#
 value~ 0 << inverted~ magnitude#? //
 256 magnitude~ - =~ value~ * =~ 128 / =~ curved#
 shape~ 3 = curved~ value#? //
 value~} osc$
{n~ indices l} fill$ 6144 fill &&&
{i#
 i~ osc.. center#
 i~ period~ + =~ tap~ - =~ osc.. prev#
 i~ tap~ + =~ osc.. next#
 prev~ next~ + =~ sides#
 center~ 2 * =~ mid#
 mid~ sides~ + =~ 4 / =~ smooth#
 mid~ sides~ - =~ 4 / =~ bright#
 center~ sample#
 mode~ 1 = smooth~ sample#? //
 mode~ 2 = bright~ sample#? //
 peak~ sustain~ - =~ drop#
 i~ attack~ - =~ age#
 age~ drop~ * =~ decay~ / =~ loss#
 peak~ loss~ - =~ gain#
 gain~ sustain~ << sustain~ gain#? //
 i~ peak~ * =~ attack~ / =~ ramp#
 i~ attack~ << ramp~ gain#? //
 6143 i~ - =~ left#
 left~ sustain~ * =~ release~ / =~ tail#
 left~ release~ << tail~ gain#? //
 gain~ 1 % =~ remainder# gain~ remainder~ - =~ level#
 sample~ level~ * =~ raw#
 raw~ 1 % =~ fraction#
 raw~ fraction~ - =~
} voice$
⟪indices…⟫ voice.. ⨝ pcm into
pcm samples l/ samples~ >
