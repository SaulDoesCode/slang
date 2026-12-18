std/flatsdb.s.
flatdbshared
0102fe77 120 padbytes first@
901112 200 padbytes second@
{~first~} {~second~} flatputb
{~second~} {~first~} cubebytes 2 325 bytepart 298 viewbytes flatputb
flatdbcommit flatdbsaved >
flatdbrollback flatdbtxn flatcount >
{~second~} flatgetb crc32 >
