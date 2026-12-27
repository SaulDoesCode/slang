⟨layout⟩private
{A shared prelude for two public scripts. Each call creates a fresh
 border helper, even if the caller has its own script of that name.} //
{ ⟨border⟩private
  { {----------} > } border$ } layout@

{~layout~
  border.
  {Name   Qty} >
  border. } table.heading$

{~layout~
  border.. } table.rule$
