{Read the loop profile from spans.s. This pass scans UTF-8 bytes.
 Its punctuation is ASCII. No source token is evaluated as code.
 Collect one scope at a time, interning the outer names before bodies.} //
{ASCII byte values are the scanner alphabet. A slot holds a dword
 in the first 64 KiB of the arena. A printed literal fits 128 bytes.} //
65536 4 / =~ slot.limit#   128 literal.limit#
58 colon#    92 escape#   46 dot#    36 dollar#
123 brace.open#   39 apostrophe#   126 tilde#
source <_ line <_ {~line~} chars /l
commands <_ symbols <_ initial.slot <_ initial.slot~ next.slot#
{ starts l- ends l- scan. starts count #l 0 cursor# } collect$
{ nextspan. start~ length~ == <-? //
  start~ starts l pos~ ends l scan.. } scan$
{ {unsupported loop operand at byte ~left~} > 2 <-- } invalid$
{ {~source~} left~ width~ bytes byte_slice invalid.! // } slice$
{ starts cursor~ left [l] ends cursor~ right [l]
  right~ left~ - =~ width# slice.
  chars left~ first [l] right~ 1 - =~ last.index#
  chars last.index~ last [l] } fetch$

{Intern the exact spelling, including number tokens. Reserved names
 already have negative entries. Keep frame locals out of global slots.} //
{ next.slot~ slot.limit~ >>= invalid.? //
  {~symbols~ ~bytes~ ~next.slot~} symbols@
  next.slot~ id# next.slot; 0 0 == } allocate$
{ width~ 0 <<= invalid.? //
  first~ colon~ == invalid.? //
  {A second tilde inside a script token can interpolate the outer
   definition before it is called. Never intern that as a static name.} //
  {~bytes~} 7e mark byte_find mark~ 0 >>= invalid.? //
  {~symbols~} {~bytes~} 0 ?) id#
  id~ 0 << invalid.? //
  id~ 0 == allocate.? // } intern$
{ width~ 1 - =~ width# width~ 0 <<= invalid.? //
  left~ width~ + =~ 1 - =~ last.index#
  chars last.index~ last [l] } shorten$
{ shorten. slice. intern. } stem$
{ {~kind~ ~id~} row@ } named$
{ {~bytes~} from from_hex invalid.! //
  {command ~from~} row@ 0 0 == } instruction$
{ {~bytes~} from from_hex invalid.! //
  {~from~} 0 + =~ number#
  {~from~} {~number~} != <-? //
  number~ -2147483648 << invalid.? //
  number~ 2147483647 >> invalid.? //
  number~ 1 % =~ 0 == invalid.! //
  number~ 4294967296 % =~ bits#
  {literal ~bits~} row@ 0 0 == } number$
{ intern. {name ~id~} row@ number. 0 0 == } plain$
{ shorten. last~ dot~ == {tail} kind@? shorten.? //
  slice. intern. named. 0 0 == } dotted$
{ shorten. slice.
  {~bytes~} {3c2d} = {~kind~ 0} row@? <-? //
  last~ dot~ == invalid.! //
  stem. last~ dot~ == invalid.? //
  named. 0 0 == } conditional$
{Reject forms that would otherwise look like plain list names.
 A prefixed quotation and a private declaration require a richer reader.} //
{ {~bytes~} 7b mark byte_find mark~ 0 >>= invalid.? //
  {~bytes~} 27 mark byte_find mark~ 0 >>= invalid.? //
  {~bytes~} e29fa8 mark byte_find mark~ 0 >>= invalid.? //
  {36 1 64 1 96 1 58 1} last~ 0 ?) 1 == invalid.? //
  {~bytes~} {3d7e} = {result 0} row@? <-? //
  {~commands~} {~bytes~} 0 ?) 1 == instruction.? <-? //
  first~ escape~ == invalid.? //
  {Suffixes are lookup, store, increment, call and the two guards.} //
  {126 load 35 store 59 inc 46 call 63 yes 33 no} last~ plain ?) kind@
  {~kind~} plain = plain.? <-? //
  {~kind~} call = dotted.? <-? //
  {yes 1 no 1} {~kind~} 0 ?) 1 == conditional.? <-? //
  stem. named. } classify$

{Delay a quotation until its following word distinguishes a comment,
 a script definition, a line interpolation or a literal.} //
{ nested~ 1 == invalid.? //
  started~ 1 == invalid.? //
  stem. {begin ~id~ ~begin~ ~end~} row@ 0 0 == } definition$
{ begin~ 1 + =~ left@ end~ left~ - =~ 1 - =~ width#
  width~ 0 <<= invalid.? //
  chars left~ first [l] slice.
  intern.
  {interpolate ~id~} row@ } interpolate$
{ begin~ left@ end~ begin~ - =~ width#
  width~ 1 << invalid.? //
  slice. {~bytes~} 7e found byte_find invalid.! //
  {Apostrophes preserve literal tildes. Inside a definition, the
   enclosing braces would process them before this second scan.} //
  quoted~ apostrophe~ == rawtext.? <-? //
  found~ 0 == interpolation.? <-? //
  found~ 0 >> invalid.? // textrow. } literal$
{ width~ literal.limit~ >> invalid.? //
  {text ~bytes~} row@ 0 0 == } textrow$
{ nested~ 1 == checkraw.? // textrow. 0 0 == } rawtext$
{ found~ 0 >>= invalid.? // } checkraw$
{ end~ 1 - =~ last.index# chars last.index~ last [l]
  last~ tilde~ == invalid.! // interpolate. 0 0 == } interpolation$
{ left~ 1 + =~ begin# right~ 1 - =~ end#
  cursor; cursor~ count~ == literal.? <-? //
  fetch.
  {~bytes~} {2f2f} = {} row@? <-? //
  last~ dollar~ == definition.? <-? //
  cursor: literal. } quotation$
{ nested~ 1 == {~row~} >? <-? //
  {~row~} outer l } record$
{ cursor~ count~ >>= <-? //
  fetch.
  0 quoted#
  first~ brace.open~ == first~ quoted#? //
  first~ apostrophe~ == first~ quoted#? //
  quoted~ 0 >> quotation.? //
  quoted~ 0 == classify.? //
  {~row~} {} != record.? //
  nested~ 0 == ordinary.? //
  cursor; readscope.. } readscope$
{ {~row~} {} = <-? //
  {~row~} fields /l fields 0 type [l]
  {~type~} begin != 1 started#? // } ordinary$

{ outer n~ row [l] {~row~} fields /l fields 0 type [l]
  {~type~} begin != {~row~} >? <-? //
  fields 1 label [l] fields 2 offset [l] fields 3 limit [l]
  offset~ pos# limit~ length#
  {begin ~label~} > collect. readscope. {end 0} > } expand$

0 started# 0 nested# 0 pos# chars length #l
collect. readscope.
1 nested# outer total #l total~ expand &&&
