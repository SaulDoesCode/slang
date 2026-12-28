{Count aba matches starting at byte two. The histogram status checks
 the whole hex line. A valid line can still be too short to resume.} //
61 62 61 {} labels \l
0 1 2 3 bases \l
1 2 3 edges \l
0 0 0 1 failure \l
0 0 0 1 stops \l
input <_
{ {invalid hex} > 64 <-- } malformed$
{ {short input} > 65 <-- } outside$
{~input~} histogram byte_hist malformed.! //
2 pos# 0 state#
0 hits#
{pos~ prev#
 {~input~} pos~ state~ labels bases edges failure stops pos state \byte_walk
 outside.! //
 pos~ prev~ >> record..?} scan$
{state~ 3 == hits;? //
 scan..} record$
scan..
hits~ >
