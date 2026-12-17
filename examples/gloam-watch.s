{Return speed, 0 caught, -1 advance, -2 hold, -3 search or -4 abandon.} //
args 0 rawdistance [l] {~rawdistance~} 0 + =~ distance#
args 1 rawvertical [l] {~rawvertical~} 0 + =~ vertical#
args 2 rawtarget [l] {~rawtarget~} 0 + =~ target#
args 3 rawvisible [l] {~rawvisible~} 0 + =~ visible#
args 4 rawremaining [l] {~rawremaining~} 0 + =~ remaining#
{n~ inputs l} fill$ 901 fill &&&
{alert#
 target~ 0 {>>} check {0.056} {0.032} guard pace#
 alert~ 300 {<<} check {pace~} {0.076} guard speed#
 remaining~ 1 {>>} check {3} {4} guard search#
 visible~ 0 {>>} check {2} {search~} guard hold#
 target~ 0 {>>} check {hold~} {1} guard action#
 0 action~ - =~ stop#
 vertical~ 0.25 {<<} check {stop~} {speed~} guard near#
 distance~ 0.17 {<<} check {near~} {speed~} guard resultCode#
 alert~ 900 {<<} check {resultCode~} {0} guard output#
 output~ 0 + =~
} watch$
⟪inputs…⟫ watch.. ⨝ result into
result line l/ line~ >
