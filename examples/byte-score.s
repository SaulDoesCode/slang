{Count aba hits and score selected states in one pass.
 Entering state 1 scores 2. Each completed aba scores -3, including overlaps.
 The hex line 6162616261 gives two hits and a score of -4.} //
61 62 61 {} labels \l
0 1 2 3 bases \l
1 2 3 edges \l
0 0 0 1 failure \l
0 1 0 1 stops \l
0 2 0 -3 weights \l
input <_
0 pos# 0 state#
0 hits# 0 score#
{pos~ prev#
 {~input~} pos~ state~ labels bases edges failure stops pos state \byte_walk
 1 <--! //
 pos~ prev~ >> record..?} scan$
{state~ 3 == hits;? //
 0 weight@ weights state~ weight \[l]
 score~ {~weight~} + =~ score#
 scan..} record$
scan..
hits~ score~ >
