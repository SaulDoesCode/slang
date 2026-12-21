{The hex line 6162616261 has two overlapping aba hits and score -4.
 Rate it as 3 times hits minus 2 times score, giving 14.
 Reject a malformed line before printing a rating.} //
61 62 61 {} labels \l
0 1 2 3 bases \l
1 2 3 edges \l
0 0 0 1 failure \l
0 1 0 1 stops \l
0 2 0 -3 weights \l
input <_
0 pos# 0 state#
0 hits# 0 score#
{{invalid hex} > 65 <--} bad$
{pos~ prev#
 {~input~} pos~ state~ labels bases edges failure stops pos state \byte_walk
 bad.! //
 pos~ prev~ >> record..?} scan$
{state~ 3 == hits;? //
 0 weight@ weights state~ weight \[l]
 score~ {~weight~} + =~ score#
 scan..} record$
scan..
hits~ 3 * =~ bonus#
score~ 2 * =~ penalty#
bonus~ penalty~ - =~ >
