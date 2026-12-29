{Take a page offset after reserving the first two entries.
 Both arms leave a page width of at least one.} //
std/core.s.

position <_
position~ 3 max 2 sub width#
position~ width~ mod >
