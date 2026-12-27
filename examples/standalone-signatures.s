{Save the previous state for each successor before replacing its head.} //
widthline <_ {~widthline~} width#
requests <_ {~requests~} queries /l
choices <_ {~choices~} columns /l columns count #l
{ {invalid fallback graph} > 2 <-- } bad$
{ r_line <_ {~r_line~} targets /l
  targets r_size #l r_size~ width~ == bad.! //
  {~r_line~} graph l -1 emptyheads l n~ identity l } readrow$
count~ readrow &&&
emptyheads heads lcopy
emptyheads r_siblings lcopy
{ {} line@ graph n~ line [l] {~line~} row /l
  0 column@ columns n~ column [l]
  0 target@ row {~column~} target [l]
  0 state@ identity n~ state [l]
  -1 previous@ heads {~target~} previous [l]
  {~previous~} r_siblings n~ l=
  {~state~} heads {~target~} l= } index$
count~ index &&&
{ probe~ 0 << <-? //
  0 candidate@ graph probe~ candidate [l]
  {~key~} {~candidate~} = <-? //
  -1 older@ r_siblings probe~ older [l] {~older~} probe# lookupgroup.. } lookupgroup$
columns answers lcopy
{ {} text@ graph n~ text [l] {~text~} cells /l
  0 col@ columns n~ col [l]
  0 bucket@ cells {~col~} bucket [l]
  -1 latest@ heads {~bucket~} latest [l]
  0 query@ queries n~ query [l]
  {} key@ graph {~query~} key [l]
  {~latest~} probe# lookupgroup.
  probe~ answers n~ l= } lookup$
count~ lookup &&&
answers packed l/ {~packed~} >
