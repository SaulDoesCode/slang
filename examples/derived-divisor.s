{Use the same signed input for the page size and the offset.
 A positive remainder base makes the first result nonnegative.
 Adding one and doubling give a width between two and fourteen.} //
std/core.s.

position <_
position~ 7 mod inc 2 mul width#
position~ width~ mod >
