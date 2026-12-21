{std/csv.s  One document, zero-based row access and a sequential cursor.
 State 0 begins a field, 1 is plain text, 2 quoted, 3 after a quote.} //
0 \( _csv.s~ 1 \= \) <-?
0 \( 1 _csv.s#
std/text.s.
0d _csvcr \from_hex
0 _csvn# 0 _csvpos# {} _csverr@

{1 \( {"} {""} subst _csvquoted@ {"~_csvquoted~"} \)} 'csvfield' ><
{{csvfield} map {,} joinwith} 'csvrow' ><

{_csvbuf _csvtext {} \l/ {~_csvtext~} _csvcells \l
 _csvbuf \l- 0 _csvstate#} '_csvpush' ><
{_csvpush _csvcells _csvend \#l _csvend~ _csvbounds \l
 _csvn; 0 _csvpending#} '_csvfinish' ><
{{~_csvch~} {"} same {3 _csvstate#} {{~_csvch~} _csvbuf \l} if} '_csvinside' ><
{_csvstate~ 0 eq {2 _csvstate#}
 {_csvstate~ 3 eq {{"} _csvbuf \l 2 _csvstate#}
 {{unexpected-quote} _csverr@} if} if} '_csvquote' ><
{1 _csvpending#
 {~_csvch~} {,} same {_csvpush}
 {{~_csvch~} {"} same {_csvquote}
 {_csvstate~ 3 eq {{after-quote} _csverr@}
 {{~_csvch~} _csvbuf \l 1 _csvstate#} if} if} if} '_csvplain' ><
{_csvstate~ 2 eq {_csvinside}
 {{~_csvch~} {~_csvcr~} same {_csvfinish 1 _csvskip#}
 {{~_csvch~} {~_nl~} same {_csvfinish} {_csvplain} if} if} if} '_csvstep' ><
{{~_csverr~} {} same
 {_csvchars n~ _csvch \[l]
 _csvskip~ 1 eq {0 _csvskip# {~_csvch~} {~_nl~} differ {_csvstep} when}
 {_csvstep} if} when} _csvparse$
{_csvcells \l- _csvbounds \l- 0 _csvbounds \l
 0 _csvn# 0 _csvpos#} '_csvclear' ><
{1 \( _csvsrc@ _csvclear _csvbuf \l- {} _csverr@
 0 _csvskip# 0 _csvpending# 0 _csvstate#
 {~_csvsrc~} _csvchars {} \/l {} _csvsrc@ _csvchars _csvlen \#l
 _csvlen~ _csvparse \&&& _csvchars \l-
 _csvstate~ 2 eq {{unclosed-quote} _csverr@} when
 {~_csverr~} {} same {_csvpending~ 1 eq {_csvfinish} when}
 {_csvclear _csvbuf \l-} if {~_csverr~} {} same \)} 'csvload' ><
{_csvcells _csvstart~ n~ add _csvval \[l] {~_csvval~} _csvout \l} _csvcopy$
{_csvout \l- 0 _csvok#
 _csvindex~ 0 ge {_csvindex~ _csvn~ lt {_csvindex~ 1 mod 0 eq
 {_csvbounds _csvindex~ _csvstart \[l] _csvbounds _csvindex~ inc _csvstop \[l]
 _csvstop~ _csvstart~ sub _csvcopy \&&& 1 _csvok#} when} when} when} '_csvread' ><
{1 \( _csvarg@ {~_csvarg~} 4 _csvcheck \byte_le {{~_csvarg~} _csvindex#} {-1 _csvindex#} if _csvread \) _csvout spill _csvok~ 1 eq} 'csvat' ><
{0 \( _csvpos~ _csvindex# _csvread _csvok~ 1 eq {_csvpos;} when \)
 _csvout spill _csvok~ 1 eq} 'csvnext' ><
{0 \( 0 _csvpos# \)} 'csvrewind' ><
{_csvn~} 'csvcount' ><
{{~_csverr~}} 'csverror' ><
\)
