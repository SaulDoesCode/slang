{Assign each signed row the index of its first occurrence. Each saved
 sibling starts the search just before the current insertion. Equal rows
 need the same bucket. Supplying all zeroes is always valid.} //
widthline <_ {~widthline~} width#
choices <_ {~choices~} buckets /l buckets count #l
{ {invalid fallback graph} > 2 <-- } bad$
{ r_line <_ {~r_line~} targets /l
  targets r_size #l r_size~ width~ == bad.! //
  {~r_line~} graph l -1 emptyheads l n~ identity l } readrow$
count~ readrow &&&
emptyheads heads lcopy
emptyheads r_siblings lcopy
{ 0 bucket@ buckets n~ bucket [l]
  0 state@ identity n~ state [l]
  -1 previous@ heads {~bucket~} previous [l]
  {~previous~} r_siblings n~ l=
  {~state~} heads {~bucket~} l= } index$
count~ index &&&
{ probe~ 0 << <-? //
  0 candidate@ graph probe~ candidate [l]
  {~key~} {~candidate~} = <-? //
  -1 older@ r_siblings probe~ older [l] {~older~} probe# lookupgroup.. } lookupgroup$
emptyheads groups lcopy
{ -1 latest@ r_siblings n~ latest [l]
  {} key@ graph n~ key [l]
  {~latest~} probe# lookupgroup.
  -1 found@ groups probe~ found [l]
  -1 empty@ emptyheads n~ empty [l]
  0 state@ identity n~ state [l]
  {~found~} {~empty~} == {~state~} found@? //
  {~found~} groups n~ l= } classifyrow$
count~ classifyrow &&&
groups packed l/ {~packed~} >
