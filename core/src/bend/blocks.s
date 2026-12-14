{Walk a private postfix tape of pure blocks. Emit graph rows, then the selected root.} //
length <_
{line <_ {~line~} tape l} load$
length~ load &&&
0 pc# 0 next# 0 base# 0 depth# 0 steps#
{ {invalid block} > 2 <-- } bad$
{ {unavailable operand} > 2 <-- } missing$
{ {block limit} > 2 <-- } limit$
{ stack size #l size~ need~ << bad.? } require$
{ next~ stack l next; } push$
{ {~arg~ ~extra~} > push. } leaf$
{ 1 need# require. stack -l $~ links l arg~ keys l } bind$
{ pos~ base~ << missing.?
  keys pos~ key [l]
  key~ arg~ == links pos~ id [l]? id~ stack l? <-? //
  pos~ 1 - =~ pos# seek. } seek$
{ keys pos #l pos~ 1 - =~ pos# seek. } readvar$
{ stack offset~ ref [l] offset;
  {~row~ ~ref~} row@ } operand$
{ stack -l } discard$
{ extra~ need# require.
  size~ need~ - =~ offset# {~arg~} row@
  need~ operand &&& need~ discard &&&
  {~row~} > push. } apply$

{ depth; depth~ 32 >> limit.?
  keys mark #l mark~ marks l } enter$
{ keys -l links -l } remove$
{ depth~ 1 << bad.?
  marks -l $~ mark# keys size #l
  size~ mark~ - =~ remove &&&
  depth~ 1 - =~ depth# } leave$
{ enter. base~ bases l mark~ base# pc~ returns l arg~ pc# } callblock$
{ leave. bases -l $~ base# returns -l $~ pc# } resume$
{ leave. enter. } otherwise$

{ stack yes~ first [l] stack no~ second [l]
  {If ~cond~ ~first~ ~second~} >
  next~ merged l next; yes; no; } pair$
{ merged n~ id [l] id~ stack l } transfer$
{ leave. arg~ 2 * =~ 1 + =~ need# require.
  size~ need~ - =~ offset# stack offset~ cond [l]
  offset~ 1 + =~ yes# yes~ arg~ + =~ no#
  merged l- arg~ pair &&& need~ discard &&& arg~ transfer &&& } merge$

{ {~op~} {Leaf} = leaf.? {~op~} {Leaf} = <-? //
  {~op~} {Bind} = bind.? {~op~} {Bind} = <-? //
  {~op~} {Read} = readvar.? {~op~} {Read} = <-? //
  {~op~} {Apply} = apply.? {~op~} {Apply} = <-? //
  {~op~} {Then} = enter.? {~op~} {Then} = <-? //
  {~op~} {Else} = otherwise.? {~op~} {Else} = <-? //
  {~op~} {Merge} = merge.? {~op~} {Merge} = <-? //
  {~op~} {Call} = callblock.? {~op~} {Call} = <-? //
  {~op~} {Return} = resume.? {~op~} {Return} = <-? //
  bad. } dispatch$
{ steps; steps~ 16384 >> limit.?
  pc~ length~ >>= bad.?
  tape pc~ line [l] pc; {~line~} fields /l
  fields 0 op [l] fields 1 arg [l] fields 2 extra [l]
  {~op~} {Done} = <-? //
  dispatch. walk. } walk$
walk.
depth~ 0 == bad.!
stack size #l arg~ size~ >>= bad.?
stack arg~ root [l] root~ >
