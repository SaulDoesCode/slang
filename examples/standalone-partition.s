{Assign consecutive IDs to signed rows in first-seen order. Each saved
 sibling starts the search just before the current insertion. The second line
 supplies one state ID per row. Only its length matters.} //
widthline <_ {~widthline~} width#
states <_ {~states~} ids /l ids count #l
{ {invalid fallback graph} > 2 <-- } bad$
{ r_line <_ {~r_line~} targets /l
  targets r_size #l r_size~ width~ == bad.! //
  {~r_line~} graph l -1 emptyheads l n~ identity l } readrow$
count~ readrow &&&
emptyheads heads lcopy
emptyheads r_siblings lcopy
{ {} line@ graph n~ line [l] {~line~} cells /l
  0 first@ cells 0 first [l]
  0 second@ cells 1 second [l]
  0 last@ cells -1 last [l]
  {Use the same multiplier as walk.s. Full row comparison resolves collisions.} //
  {~first~} 257 * =~ {~second~} + =~ {~last~} + =~ count~ % =~ bucket#
  0 state@ identity n~ state [l]
  -1 previous@ heads bucket~ previous [l]
  {~previous~} r_siblings n~ l=
  {~state~} heads bucket~ l= } index$
count~ index &&&
{ probe~ 0 << <-? //
  0 candidate@ graph probe~ candidate [l]
  {~key~} {~candidate~} = <-? //
  -1 older@ r_siblings probe~ older [l] {~older~} probe# lookupgroup.. } lookupgroup$
emptyheads groups lcopy 0 next#
{ -1 latest@ r_siblings n~ latest [l]
  {} key@ graph n~ key [l]
  {~latest~} probe# lookupgroup.
  -1 found@ groups probe~ found [l]
  -1 empty@ emptyheads n~ empty [l]
  {~found~} {~empty~} == next~ found@? next;? //
  {~found~} groups n~ l= } classifyrow$
count~ classifyrow &&&
groups packed l/ {~packed~} >
