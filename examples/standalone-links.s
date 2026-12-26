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
{Read the previous state of the most recent hit for each selected target.} //
columns answers lcopy
{ {} text@ graph n~ text [l] {~text~} cells /l
  0 col@ columns n~ col [l]
  0 bucket@ cells {~col~} bucket [l]
  0 latest@ heads {~bucket~} latest [l]
  -1 older@ siblings {~latest~} older [l]
  {~older~} answers n~ l= } lookup$
count~ lookup &&&
answers packed l/ {~packed~} >
