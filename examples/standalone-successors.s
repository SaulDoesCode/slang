{Read one successor row for each state. The first line selects
 a column for each state. Missing columns keep the value -1.} //
choices <_ {~choices~} columns /l columns count #l
columns result lcopy
{ line <_ {~line~} targets /l
  0 column@ -1 target@
  columns n~ column [l]
  targets {~column~} target [l]
  {~target~} result n~ l= } visit$
count~ visit &&&
result packed l/ {~packed~} >
