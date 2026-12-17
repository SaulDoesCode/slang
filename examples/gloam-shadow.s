{Projected guard silhouette. Axial and lateral offsets and length in centimeters.} //
args 0 rawcross [l] {~rawcross~} 0 + =~ cross#
args 1 rawlength [l] {~rawlength~} 0 + =~ length#
{n~ inputs l} fill$ 201 fill &&&
{along#
 along~ 0.09 * =~ 14 + =~ width#
 cross~ cross~ * =~ lateral#
 width~ width~ * =~ scale#
 lateral~ scale~ / =~ spread#
 along~ length~ / =~ tail#
 1 spread~ - =~ inner# 1 tail~ - =~ fade#
 inner~ fade~ * =~ 0.92 * =~ amount#
 along~ length~ {>>} check {0} {amount~} guard within#
 within~ 0 {<<} check {0} {within~} guard density#
 density~ 0 + =~
} shadow$
⟪inputs…⟫ shadow.. ⨝ result into
result line l/ line~ >
