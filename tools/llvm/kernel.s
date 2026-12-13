{Compile one numeric fork body from stdin. Each triple is a whole constant, arithmetic command and read of the result.} //
{ {expected a chain like 2 * =~ 1 + =~ 3 / =~} > 2 <-- } bad$
line <_  {~line~} tokens /l
tokens length #l  length~ 0 == bad.?
length~ 3 % =~ 0 == bad.!
length~ 3 / =~ count#
0 cursor#  0 step#
'=~' readback@
{tokens cursor~ literal [l] cursor;
 tokens cursor~ op [l] cursor;
 tokens cursor~ fetch [l] cursor;
 {~fetch~} {~readback~} = bad.!
 {~literal~} 0 + =~ number#
 {~literal~} {~number~} = bad.!
 number~ 1 % =~ 0 == bad.!
 number~ 9007199254740991 >> bad.?
 number~ -9007199254740991 << bad.?
 {} inst@
 {~op~} {*} = fmul inst@? //
 {~op~} {+} = fadd inst@? //
 {~op~} {-} = fsub inst@? //
 {~op~} {/} = fdiv inst@? //
 {~inst~} {} = bad.?
 step~ prev# step;
 {%v~step~ = ~inst~ double %v~prev~, ~number~.0} code l} lower$
count~ lower &&&
'define void @s_map(ptr %xs, i64 %n) {' >
'entry:' >
'%empty = icmp eq i64 %n, 0' >
'br i1 %empty, label %exit, label %loop' >
'loop:' >
'%i = phi i64 [ 0, %entry ], [ %next, %loop ]' >
'%p = getelementptr double, ptr %xs, i64 %i' >
'%v0 = load double, ptr %p, align 8' >
{code n~ instruction [l] {~instruction~} >} emit$
count~ emit &&&
{store double %v~step~, ptr %p, align 8} >
'%next = add i64 %i, 1' >
'%done = icmp eq i64 %next, %n' >
'br i1 %done, label %exit, label %loop' >
'exit:' >
'ret void' >
'}' >
