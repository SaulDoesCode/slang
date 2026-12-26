{Read complete successor rows, then project rows and columns in query order.} //
widthline <_ {~widthline~} width#
order <_ {~order~} states /l
choices <_ {~choices~} columns /l columns count #l
{ {invalid fallback graph} > 2 <-- } bad$
{ r_line <_ {~r_line~} targets /l
  targets r_size #l r_size~ width~ == bad.! //
  {~r_line~} graph l -1 emptyheads l n~ identity l } readrow$
count~ readrow &&&
columns result lcopy
{ 0 state@ states n~ state [l]
  {} line@ graph {~state~} line [l] {~line~} row /l
  0 column@ -1 target@
  columns n~ column [l]
  row {~column~} target [l]
  {~target~} result n~ l= } project$
count~ project &&&
result packed l/ {~packed~} >
