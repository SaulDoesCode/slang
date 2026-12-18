std/flatsdb.s.
flatdbpacked
aa 1024 padbytes kick@
bb 1024 padbytes snare@
cc 1024 padbytes hat@
{loop/a} asbytes {~kick~~snare~~hat~} flatputb
{loop/b} asbytes {~hat~~kick~~snare~} flatputb
flatdbcommit
flatdbsaved >
flatdbimage snapshot@
flatnew
{~snapshot~} flatdbload
{loop/b} asbytes flatgetb crc32 >
