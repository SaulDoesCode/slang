{Four 32 by 32 frames per scanline. Zero is the sprite transparency key.} //
args 0 py [l] {~py~} 0 + =~ row#
args 1 timeArg [l] {~timeArg~} 0 + =~ base#
{n~ columns l} fill$ 128 fill &&&
{column# column~ 32 % =~ x# column~ x~ - =~ 16 / =~ base~ + =~ phase#
 row~ phase~ + =~ 16 % =~ 8 - =~ drift#
 drift~ 0 {<<} check {0 drift~ - =~} {drift~} guard bend#
 x~ 12 - =~ bend~ - =~ u#
 u~ 0 {<<} check {0 u~ - =~} {u~} guard radius#
 x~ 3 * =~ phase~ + =~ 18 % =~ 9 - =~ tooth#
 tooth~ 0 {<<} check {0 tooth~ - =~} {tooth~} guard edge#
 radius~ 2 * =~ edge~ + =~ limit#
 row~ limit~ - =~ heat#
 heat~ 20 {>>} check {16776151} {16764754} guard core#
 heat~ 9 {>>} check {core~} {16738084} guard fire#
 heat~ 0 {>>} check {fire~} {0} guard color# color~ 0 + =~
} paint$
⟪columns…⟫ paint.. ⨝ pixels into
pixels scanline l/ scanline~ >
