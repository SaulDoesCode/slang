std/flatsearch.s. flatdbshared
61 00fefdfc flatputb 6161 010203 flatputb 62 0102 flatputb
61 010203 flatfindxorb >
61 010203 flatfindb >
{} {z} flatfindxorb flaterror >
{} 01 abcdef bad rows \l
rows 0 3 00 offsets \byte_xfind_rows offsets spill >
rows 0 4 00 offsets \byte_xfind_rows {bad} {invalid} if > offsets spill >
rows 0 3 {} rows \byte_xfind_rows rows spill >
