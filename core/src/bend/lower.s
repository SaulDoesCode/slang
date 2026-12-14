{Read a pure expression graph in dependency order. Each row names its operands by earlier row number.} //
header <_  {~header~} fields /l
fields 0 count [l]  fields 1 root [l]
0 step#
{ {unsupported expression} > 2 <-- } reject$
{ {unsupported numeric operation} > 2 <-- } unsupported$

{ step; {%v~step~} dest@
  {~code~ ~dest~ ~x~ ~y~} > } binary$
{ step; {%v~step~} dest@
  {~code~ ~dest~ ~x~ ~y~ ~z~} > } choose$

{Euclidean remainder. Preserve the sign of zero and add abs(divisor) only for a negative remainder.} //
{ {~y~} divisor@
  rem code@ binary. {~dest~} residue@
  lt code@ {~residue~} x@ {0x0000000000000000} y@ binary. {~dest~} negative@
  {~divisor~} x@ binary. {~dest~} below@
  sub code@ {0x8000000000000000} x@ {~divisor~} y@ binary.
  pick code@ {~below~} x@ {~dest~} y@ {~divisor~} z@ choose.
  add code@ {~residue~} x@ {~dest~} y@ binary.
  pick code@ {~negative~} x@ {~dest~} y@ {~residue~} z@ choose. } modulo$

{ {~op~} {Add} = add code@? <-? //
  {~op~} {Sub} = sub code@? <-? //
  {~op~} {Mul} = mul code@? <-? //
  {~op~} {Div} = div code@? <-? //
  B kind@
  {~op~} {Lt} = lt code@? <-? //
  {~op~} {Gt} = gt code@? <-? //
  {~op~} {Le} = le code@? <-? //
  {~op~} {Ge} = ge code@? <-? //
  {~op~} {NEq} = eq code@? <-? //
  unsupported. } numeric$

{ {~tx~} B = reject.!
  {~ty~} {~tz~} = reject.!
  {~ty~} kind@ pick code@
  {~kind~} B = bit code@? //
  choose. } select$
{ {~tx~} B = reject.!
  B kind@ xor code@ {true} y@ binary. } invert$
{ {~tx~} B = reject.!
  {~ty~} B = reject.!
  B kind@ and code@ binary. } both$

{ F kind@
  {~op~} F = {~a~} dest@? <-? //
  {~op~} B = B kind@? {~a~} dest@? <-? //
  values a~ x [l]  types a~ tx [l]
  values b~ y [l]  types b~ ty [l]
  values c~ z [l]  types c~ tz [l]
  {~op~} {If} = select.? {~op~} {If} = <-? //
  {~op~} {Not} = invert.? {~op~} {Not} = <-? //
  {~op~} {And} = both.? {~op~} {And} = <-? //
  {~tx~} F = reject.!
  {~op~} {VN} = {~x~} dest@? <-? //
  {~op~} {VNum} = {~x~} dest@? <-? //
  {~ty~} F = reject.!
  {~op~} {Mod} = modulo.? {~op~} {Mod} = <-? //
  numeric. binary. } lower$

{ line <_  {~line~} parts /l
  parts 0 op [l]  parts 1 a [l]  parts 2 b [l]  parts 3 c [l]
  lower.
  {~kind~} types l  {~dest~} values l } node$
count~ node &&&
types root~ resulttype [l]  {~resulttype~} F = reject.!
values root~ result [l]  {~result~} >
