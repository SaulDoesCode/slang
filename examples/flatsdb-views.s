std/flatsdb.s.
flatdbxor
01ab2345ff01 4097 padbytes sample@
01 {~sample~} flatputb
02 {~sample~} reversebytes flatputb
03 {~sample~} invertbytes flatputb
04 {~sample~} 511 viewbytes flatputb
05 {~sample~} 17 viewbytes flatputb
06 {~sample~} 298 viewbytes flatputb
flatdbcommit flatdbsaved >
flatdbimage snapshot@
flatnew {~snapshot~} flatdbload
flatdbtxn 06 flatgetb crc32 >
