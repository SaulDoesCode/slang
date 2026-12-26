{Shared archive member names. Work on encoded bytes, never evaluate paths.} //
0 \( _entries.s~ 1 \= \) <-?
0 \( 1 _entries.s#
std/bytes.s.
{{~_apath~} swap findbytes 0 ge {1 _abad#} when} '_aforbid' ><
{1 \( asbytes _aname@ 0 _abad#
 {2f~_aname~2f} _apath@
 00 _aforbid 5c _aforbid 3a _aforbid 2f2f _aforbid
 2f2e2f _aforbid 2f2e2e2f _aforbid
 _abad~ 0 eq {{~_aname~} yes} {{invalid-name} no} if \)} 'entryname' ><
{2 \( _anew@ _aold@ {} _aerr@
 {~_aold~} {~_anew~} same {{duplicate-name} _aerr@} when
 {~_aold~} {~_anew~2f} findbytes 0 eq {{path-conflict} _aerr@} when
 {~_anew~} {~_aold~2f} findbytes 0 eq {{path-conflict} _aerr@} when
 {~_aerr~} {~_aerr~} {} same \)} 'entrycheck' ><
\)
