{The caller and the two scripts each own their count and label.} //
77 count#
{ {outer} > } label$

{ ⟨count label⟩private
  4 count#
  { {inner} > } label$
  count~ 4 == count;? //
  label.
  {count ~count~} > } inner$

{ ⟨count label⟩private
  9 count#
  { {middle} > } label$
  inner.
  label.
  count~ > } middle$

middle.
count~ > label.
