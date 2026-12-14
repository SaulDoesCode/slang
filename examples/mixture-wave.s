{One cycle, eight phases. Triangle and square share the same phase.} //
std/mixture.s.
{4 lt} {4 sub abs 2 sub} {4 sub abs 2 ge 2 -2 drop? nip!} {osc} mix

{n~ {osc} decide chosen l
 n~ {osc} discrepancy delta l} sample$
8 sample &&&

chosen a l/ {~a~} >
delta b l/ {~b~} >
