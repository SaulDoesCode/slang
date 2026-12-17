{Choose least cost in east west south north order. 512 marks a blocked neighbor.} //
args 0 rawwest [l] {~rawwest~} 0 + =~ west#
args 1 rawsouth [l] {~rawsouth~} 0 + =~ south#
args 2 rawnorth [l] {~rawnorth~} 0 + =~ north#
{n~ inputs l} fill$ 513 fill &&&
{east#
 north~ south~ {<<} check {north~} {south~} guard ycost#
 north~ south~ {<<} check {4} {3} guard ydir#
 ycost~ west~ {<<} check {ycost~} {west~} guard other#
 ycost~ west~ {<<} check {ydir~} {2} guard turn#
 other~ east~ {<<} check {other~} {east~} guard best#
 other~ east~ {<<} check {turn~} {1} guard head#
 best~ 512 {<<} check {head~} {0} guard resultCode#
 resultCode~ 0 + =~
} path$
⟪inputs…⟫ path.. ⨝ result into
result line l/ line~ >
