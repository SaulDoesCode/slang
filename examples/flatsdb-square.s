std/flatsdb.s.
flatdbsquare
0102117f80feff 300 padbytes original@
01 {~original~} flatputb
{~original~} squarebytes expanded@
02 {~expanded~} flatputb
03 {~expanded~} 1 513 bytepart 298 viewbytes flatputb
flatdbcommit flatdbsaved >
flatdbrollback flatdbtxn 03 flatgetb crc32 >
