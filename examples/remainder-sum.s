{Read a nonnegative count and the starting position.
 Sum the offsets in eight-entry pages, including negative positions.} //
std/core.s.

{ index~ count~ == <-? //
  total~ position~ 8 mod add total#
  position; index; reduce.. } reduce$

count <_
start <_
start~ position#
0 total# 0 index#
reduce. total~ >
