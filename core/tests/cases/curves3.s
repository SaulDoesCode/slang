std/all.s.
std/curve.s. std/vec3.s.
kept -1 saturate 2 saturate 7 10 4 unlerp 4 2 2 unlerp >
12 0 10 0 20 remap 12 0 10 0 20 remapclamp >
0.25 smooth 0.25 smoother 1 2 0 smoothstep 8 0 4 smootherstep >
3 9 2 approach 9 3 2 approach 9 8 2 approach 1 2 -1 approach >
-0.25 pingpong 0.5 pingpong 1.5 wrapturn 0.875 0.125 turndelta 0.875 0.125 0.5 turnlerp >
kept 1 2 3 v3dup v3add 2 3 4 v3sub 2 v3scale >
1 2 3 4 5 6 v3dot 1 2 3 4 5 6 v3cross >
2 3 6 v3len2 2 3 6 v3len 1 1 1 3 4 7 v3dist2 1 1 1 3 4 7 v3dist >
0 0 0 v3unit 0 0 -4 v3unit 1 2 3 3 4 5 0.5 v3lerp >
3 -4 2 0 2 0 v3project 3 -4 2 0 2 0 v3slide 3 -4 2 0 2 0 v3reflect >
1 2 3 0 0 0 v3reflect 2 4 6 0 0 0 0 0 4 v3closest >
2 4 6 1 2 3 1 2 3 v3closest 2 4 6 0 0 0 4 0 0 v3closest >
