{Centimeters. 0 unseen, 1 inside cone, 2 close contact.} //
args 0 rawprojection [l] {~rawprojection~} 0 + =~ projection#
args 1 rawrange [l] {~rawrange~} 0 + =~ range#
{n~ inputs l} fill$ 801 fill &&&
{distance#
 distance~ 0.55 * =~ edge#
 projection~ edge~ {>>} check {1} {0} guard cone#
 distance~ range~ {>>} check {0} {cone~} guard view#
 distance~ 72 {<<} check {2} {view~} guard visible#
 visible~ 0 + =~
} sight$
⟪inputs…⟫ sight.. ⨝ result into
result line l/ line~ >
