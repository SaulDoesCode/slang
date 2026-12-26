{Save the previous state for each successor before replacing its head.} //
widthline <_ {~widthline~} width#
choices <_ {~choices~} columns /l columns count #l
{ {invalid fallback graph} > 2 <-- } bad$
{ r_line <_ {~r_line~} targets /l
  targets r_size #l r_size~ width~ == bad.! //
  {~r_line~} graph l -1 emptyheads l n~ identity l } readrow$
count~ readrow &&&
emptyheads heads lcopy
emptyheads siblings lcopy
{ {} line@ graph n~ line [l] {~line~} row /l
  0 column@ columns n~ column [l]
  0 target@ row {~column~} target [l]
  0 state@ identity n~ state [l]
  -1 previous@ heads {~target~} previous [l]
  {~previous~} siblings n~ l=
  {~state~} heads {~target~} l= } index$
count~ index &&&
siblings packed l/ {~packed~} >
