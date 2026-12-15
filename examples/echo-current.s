{One 420-pixel scanline. Captures in shader order are row, phase, ball X, ball Y and impact strength.} //
args 0 py [l] {~py~} 0 + =~ row#
args 1 timeArg [l] {~timeArg~} 0 + =~ phase#
args 2 bx [l] {~bx~} 0 + =~ ballX#
args 3 by [l] {~by~} 0 + =~ ballY#
args 4 flash [l] {~flash~} 0 + =~ pulse#
{n~ columns l} fill$ 420 fill &&&
{x#
 row~ 160 - =~ y#
 y~ 4 / =~ skew# x~ phase~ + =~ skew~ + =~ drift#
 drift~ 256 % =~ 128 - =~ u#
 u~ 0 {<<} check {0 u~ - =~} {u~} guard absU#
 128 absU~ - =~ u~ * =~ 128 / =~ wave#
 phase~ 2 * =~ shift# x~ shift~ - =~ 512 % =~ 256 - =~ v#
 v~ 0 {<<} check {0 v~ - =~} {v~} guard absV#
 256 absV~ - =~ v~ * =~ 256 / =~ swell#
 x~ ballX~ - =~ dx# row~ ballY~ - =~ dy#
 dx~ dx~ * =~ xx# dy~ dy~ * =~ xx~ + =~ d#
 6400 d~ - =~ halo# halo~ 0 {>>} check {halo~ 256 / =~} {0} guard light#
 pulse~ 12 + =~ light~ * =~ 16 / =~ bend#
 y~ wave~ + =~ swell~ + =~ bend~ - =~ z#
 z~ 0 {<<} check {0 z~ - =~} {z~} guard depth#
 depth~ 8 / =~ fade# 14 fade~ - =~ gain#
 gain~ 0 {>>} check {gain~} {0} guard band#
 z~ 12 % =~ 6 - =~ ridge#
 ridge~ 0 {<<} check {0 ridge~ - =~} {ridge~} guard distance#
 2 distance~ - =~ slope# slope~ 0 {>>} check {slope~ band~ * =~ 2 / =~} {0} guard stripe#
 pulse~ light~ * =~ 64 / =~ extra# band~ 2 / =~ stripe~ + =~ extra~ + =~ boost#
 light~ 2 / =~ boost~ + =~ intensity#
 intensity~ 1 % =~ fraction# intensity~ fraction~ - =~ level#
 z~ 0 {<<} check {1029} {196869} guard tint#
 level~ tint~ * =~ 725030 + =~
} paint$
⟪columns…⟫ paint.. ⨝ pixels into
pixels scanline l/ scanline~ >
