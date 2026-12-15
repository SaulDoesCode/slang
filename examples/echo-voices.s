{Each patch supplies wave, period, peak, attack, decay, sustain, release,
 filter and spacing to voice.s. Routes use zero-based patch order.} //
wallLow   0 160  92 48  720 18 5248 1  8 >
wallHigh  3 120  78 32  512 12 5504 0  1 >
railLow   1 128  54 64  768 10 5248 1 10 >
railHigh  0  96  74 48  768 16 5248 1  6 >
center    3  80 124 64 1024 44 4928 0  1 >
edge      2  72 104 24  496 22 5504 2  6 >
near      0 240  96 96 1536 36 4352 1 16 >
far       1 320  76 96 1792 24 4096 1 24 >
{Index wall and rail by ball height. Index paddle events by distance
 from the active paddle center. Larger y is lower on the screen.} //
{1 w# 3 r# 4 h# 6 m#
 n~ 8 >> 0 w#? //
 n~ 8 >> 2 r#? //
 n~ 1 >> 5 h#? //
 n~ 4 >> 7 m#? //
 route w~ r~ h~ m~ >} routeRow$
17 routeRow &&&
