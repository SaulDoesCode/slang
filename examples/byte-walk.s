{Recognize aba twice in ababa. The accepting state falls back to the
 prefix a, so the second match can reuse the last byte of the first.} //
61 62 61 {} labels \l
0 1 2 3 bases \l
1 2 3 edges \l
0 0 0 1 failure \l
0 0 0 1 stops \l
6162616261 input@
0 pos# 0 state#
{{~input~} pos~ state~ labels bases edges failure stops pos state \byte_walk} scan$
scan.. pos~ state~ >
scan.. pos~ state~ >
