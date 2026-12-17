{One horizontal velocity component per fixed tick. Sprint builds speed,
 air steering is limited, and a crouch brakes immediately on landing.
 Mode 0 walk, 1 run, 2 crouch. Axis is the normalized world direction.} //
args 0 rawaxis [l] {~rawaxis~} 0 + =~ axis#
args 1 rawmode [l] {~rawmode~} 0 + =~ mode#
args 2 rawair [l] {~rawair~} 0 + =~ air#
{n~ inputs l} fill$ 128 fill &&&
{velocity#
 mode~ 1 {=} check {0.146} {0.088} guard pace#
 mode~ 2 {=} check {0.043} {pace~} guard speed#
 axis~ speed~ * =~ desired#
 desired~ velocity~ - =~ delta#
 delta~ 0.018 {>>} check {0.018} {delta~} guard forward#
 0 0.018 - =~ brake#
 forward~ brake~ {<<} check {brake~} {forward~} guard force#
 velocity~ force~ + =~ run#
 mode~ 1 {=} check {run~} {desired~} guard ground#
 delta~ 0.075 * =~ velocity~ + =~ steer#
 air~ 0 {>>} check {steer~} {ground~} guard resultSpeed#
 resultSpeed~ 0 + =~
} motion$
⟪inputs…⟫ motion.. ⨝ result into
result line l/ line~ >
