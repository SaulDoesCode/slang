{Return two numbers in ascending order, preserving the caller's line.} //
std/core.s.

{ 2 frame :right@ :left@
    :left~ :right~ gt
    :left~ :right~ swap?
  endframe } 'ordered' ><

first <_
second <_
first~ second~ ordered >
