{Read a hex line. Print every advancing cursor for aba, including a
 final partial match or a miss. Try 6162616261 for overlapping hits.} //
61 62 61 {} labels \l
0 1 2 3 bases \l
1 2 3 edges \l
0 0 0 1 failure \l
0 0 0 1 stops \l
input <_
0 pos# 0 state#
{pos~ prev#
 {~input~} pos~ state~ labels bases edges failure stops pos state \byte_walk
 pos~ prev~ >> show..?} scan$
{pos~ state~ > scan..} show$
scan..
