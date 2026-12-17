{Read a kernel header, typed SSA records, then the result operand. Only the compiler supplies these names and operands.} //
header <_  {~header~} fields /l
fields 0 symbol [l]  fields 1 captures [l]  fields 2 steps [l]
{} signature@
{ {~signature~, double %a~n~} signature@ } param$
captures~ param &&&
'{' left@
{define void @~symbol~(ptr %xs, i64 %n~signature~) ~left~} >
'entry:' >
'%empty = icmp eq i64 %n, 0' >
'br i1 %empty, label %exit, label %loop' >
'loop:' >
'%i = phi i64 [ 0, %entry ], [ %next, %loop ]' >
'%p = getelementptr double, ptr %xs, i64 %i' >
'%v0 = load double, ptr %p' >
{For a unit divisor the fractional part is exact. Restore the sign of
 zero for negative integer inputs before the Euclidean correction.} //
{ {~dest~.int = call double @llvm.trunc.f64(double ~x~)} >
  {~dest~.frac = fsub double ~x~, ~dest~.int} >
  {~dest~ = call double @llvm.copysign.f64(double ~dest~.frac, double ~x~)} > } fraction$
{ {~op~} {rem} = <-! //
  {~y~} {0x3FF0000000000000} = 1 unit#? // } unitrem$
{line <_  {~line~} parts /l
 parts 0 op [l]  parts 1 dest [l]  parts 2 x [l]  parts 3 y [l]  parts 4 z [l]
 0 unit# unitrem. unit~ 1 == fraction.? unit~ 1 == <-? //
 decode.
 {~inst~ ~x~, ~y~} rhs@
 {~op~} {pick} = {select i1 ~x~, double ~y~, double ~z~} rhs@? //
 {~op~} {bit} = {select i1 ~x~, i1 ~y~, i1 ~z~} rhs@? //
 {~dest~ = ~rhs~} >} instruction$
{ {} inst@
 {~op~} {add} = {fadd double} inst@? <-? //
 {~op~} {sub} = {fsub double} inst@? <-? //
 {~op~} {mul} = {fmul double} inst@? <-? //
 {~op~} {div} = {fdiv double} inst@? <-? //
 {~op~} {rem} = {frem double} inst@? <-? //
 {~op~} {lt} = {fcmp olt double} inst@? <-? //
 {~op~} {gt} = {fcmp ogt double} inst@? <-? //
 {~op~} {le} = {fcmp ole double} inst@? <-? //
 {~op~} {ge} = {fcmp oge double} inst@? <-? //
 {~op~} {eq} = {fcmp oeq double} inst@? <-? //
 {~op~} {and} = {and i1} inst@? <-? //
 {~op~} {xor} = {xor i1} inst@? <-? //
} decode$
steps~ instruction &&&
result <_
{store double ~result~, ptr %p} >
'%next = add i64 %i, 1' >
'%done = icmp eq i64 %next, %n' >
'br i1 %done, label %exit, label %loop' >
'exit:' >
'ret void' >
'}' >
