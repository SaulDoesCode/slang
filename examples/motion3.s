{One argument per tick. Ease along a path over four ticks while turning
 across zero. Project the incoming velocity onto a sloping surface.} //
std/all.s.
argc~ 0 4 smoothstep phase#
0 0 0  8 4 12  phase~ v3lerp >
0.875 0.125 phase~ turnlerp >
3 -4 2  0 1 1 v3slide >
