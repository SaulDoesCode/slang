{Pendulum at 30 Hz. Velocity and displacement are lateral meters per
 tick and meters. Integrate gravity, hand pumping and drag with an
 adjustable suspension length. Clamp velocity to 14 cm per tick.} //
args 0 rawoffset [l] {~rawoffset~} 0 + =~ offset#
args 1 rawlength [l] {~rawlength~} 0 + =~ length#
args 2 rawpump [l] {~rawpump~} 0 + =~ pump#
{n~ samples l} fill$ 128 fill &&&
{velocity#
 offset~ length~ / =~ 0.0109 * =~ gravity#
 pump~ 0.0058 * =~ drive#
 velocity~ drive~ + =~ gravity~ - =~ 0.986 * =~ next#
 next~ 0.14 {>>} check {0.14} {next~} guard fast#
 0 0.14 - =~ minimum#
 fast~ minimum~ {<<} check {minimum~} {fast~} guard speed#
 speed~ 0 + =~
} swing$
⟪samples…⟫ swing.. ⨝ result into
result line l/ line~ >
