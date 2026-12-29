{Read a count, subtract an offset, then double the difference.
 The caller and both nested frames each own their value.} //
std/core.s.

{ ⟨value offset double⟩private
  2 frame
    offset@ value#
    { 1 frame :value@ :value~ 2 * =~ endframe } double$
    value~ offset~ - =~ value#
    value~ double..
  endframe } 'adjusted' ><

value <_
value~ 5 adjusted answer#
value~ answer~ >
