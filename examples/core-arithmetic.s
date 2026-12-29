{Compute the difference of two products on the same line.} //
std/core.s.

{ 2 frame
    :right@ :left@
    :left~ 3 mul :right~ 2 mul sub
  endframe } 'balance' ><

amount <_
amount~ 5 balance >
