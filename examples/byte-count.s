{Count overlapping aba hits in a hex line. Invalid input exits 1.
 Try 6162616261 for two matches or 61626161 for one.} //
61 62 61 {} labels \l
0 1 2 3 bases \l
1 2 3 edges \l
0 0 0 1 failure \l
0 0 0 1 stops \l
input <_
0 pos# 0 state#
0 hits#
{pos~ prev#
 {~input~} pos~ state~ labels bases edges failure stops pos state \byte_walk
 1 <--! //
 pos~ prev~ >> record..?} scan$
{state~ 3 == hits;? //
 scan..} record$
scan..
hits~ >
