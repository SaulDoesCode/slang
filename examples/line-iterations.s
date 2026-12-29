{Keep magnitudes above a runtime threshold. Use the same input
 for a separate left-to-right difference.} //
std/line.s.

{dup 0 lt {neg} when}   'magnitude' ><

threshold <_
-4 0 2 -7 3 {magnitude} map {threshold~ gt} filter >
-4 0 2 -7 3 {magnitude} map {threshold~ gt} filter sum >
10 3 1 {sub} fold >
