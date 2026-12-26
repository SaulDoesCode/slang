{Index each successor by the last state that points to it.
 The input gives a width, one column per state and the successor rows.} //
widthline <_ {~widthline~} width#
choices <_ {~choices~} columns /l columns count #l
{ {invalid fallback graph} > 2 <-- } bad$
{ r_line <_ {~r_line~} targets /l
  targets r_size #l r_size~ width~ == bad.! //
  {~r_line~} graph l -1 emptyheads l n~ identity l } readrow$
count~ readrow &&&
emptyheads heads lcopy
{ {} line@ graph n~ line [l] {~line~} row /l
  0 column@ columns n~ column [l]
  0 target@ row {~column~} target [l]
  0 state@ identity n~ state [l]
  {~state~} heads {~target~} l= } index$
count~ index &&&
heads packed l/ {~packed~} >
