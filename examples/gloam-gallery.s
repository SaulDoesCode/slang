{West stair runs east from x 3 to 7. Each tread rises fifteen centimeters.
 Emit x, y, width, depth, walking height in centimeters, and a deck flag.} //
{n~ 25 * =~ 300 + =~ x# n~ 1 + =~ 15 * =~ z#
 x~ 500 25 100 z~ 0 >} step$
16 step &&&
{n~ 100 * =~ 500 + =~ y# 700 y~ 200 100 240 1 >} span$
5 span &&&
