std/noise.s. std/sequence.s.
0 0 0 cellnoise 100000 mul round >
0.25 -1.75 4 5 17 4 tilefbm 100000 mul round >
4.25 3.25 4 5 17 4 tilefbm 100000 mul round >
tag 1 2 4 5 17 0 tilewarp >
0 2 3 7 10 pent \l
-1 60 pent scalenote 5 60 pent scalenote >
3 3 8 0 pulseat 3 3 8 1 pulseat 2 5 -1 cyclestep 3 0.25 0.5 swingbeat >
