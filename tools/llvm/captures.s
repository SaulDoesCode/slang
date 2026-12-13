args 0 c [l]  args 1 a [l]  args 2 b [l]
a~ 0 + =~ gain#  b~ 0 + =~ ceiling#
{n~ xs l} fill$ c~ fill &&&
⟪xs…⟫ x# x~ x~ * =~ gain~ + =~ y# y~ ceiling~ >> ceiling~ y#? // y~ ⨝ ys into
ys vals l/ vals~ >
xs original l/ original~ >
