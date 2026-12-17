{Zones ground 0, stairs 1, gallery 2. Commands lower, approach, corner, direct, descend.} //
args 0 rawgoal [l] {~rawgoal~} 0 + =~ goal#
args 1 rawdistance [l] {~rawdistance~} 0 + =~ distance#
args 2 rawacross [l] {~rawacross~} 0 + =~ across#
args 3 rawalong [l] {~rawalong~} 0 + =~ along#
{n~ inputs l} fill$ 128 fill &&&
{zone#
 goal~ 1 {=} check {3} {2} guard ascend#
 distance~ 0.42 {>>} check {1} {ascend~} guard approach#
 goal~ 0 {=} check {0} {approach~} guard ground#
 goal~ 0 {=} check {4} {ascend~} guard stair#
 goal~ 0 {=} check {4} {3} guard near#
 along~ 0.18 {>>} check {2} {near~} guard align#
 across~ 0.18 {>>} check {2} {align~} guard cross#
 goal~ 2 {=} check {3} {cross~} guard deck#
 zone~ 1 {=} check {stair~} {deck~} guard high#
 zone~ 0 {=} check {ground~} {high~} guard choice#
 choice~ 0 + =~
} route$
⟪inputs…⟫ route.. ⨝ result into
result line l/ line~ >
