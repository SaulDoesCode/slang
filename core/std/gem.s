{std/gem.s  gematria: ordinal, reduced and reverse ordinal sums over letters a-z} //
0 \( _gem.s~ 1 \= \) <-?
0 \(  1 _gem.s#
std/text.s.

{a 1 b 2 c 3 d 4 e 5 f 6 g 7 h 8 i 9 j 10 k 11 l 12 m 13 n 14 o 15 p 16 q 17 r 18 s 19 t 20 u 21 v 22 w 23 x 24 y 25 z 26} _ordt`
{a 1 b 2 c 3 d 4 e 5 f 6 g 7 h 8 i 9 j 1 k 2 l 3 m 4 n 5 o 6 p 7 q 8 r 9 s 1 t 2 u 3 v 4 w 5 x 6 y 7 z 8} _redt`
{a 26 b 25 c 24 d 23 e 22 f 21 g 20 h 19 i 18 j 17 k 16 l 15 m 14 n 13 o 12 p 11 q 10 r 9 s 8 t 7 u 6 v 5 w 4 x 3 y 2 z 1} _rordt`

{_gc@ 0 \( {~_gt~} {~_gc~} '\0' \?) \)}                      '_gval' ><
{1 \( lower chars {_gval} map sum \)}                         '_gsum' ><
{0 \( {~_ordt~} _gt` \) _gsum}                                 'ord' ><   {text → ordinal sum, a=1 … z=26} //
{ord}                                                          '_gord' ><
{0 \( {~_redt~} _gt` \) _gsum}                                 'red' ><   {text → reduced sum, a=1 … i=9 j=1 …} //
{0 \( {~_rordt~} _gt` \) _gsum}                                'rord' ><  {text → reverse ordinal sum, a=26 … z=1} //
{_gw@ {~_gw~} {~_gw~} ord {~_gw~} red {~_gw~} rord}         'gem' ><   {text → text ord red rord} //
{1 \( words {_gord} map \)}                                      'ords' ><  {text → ord of each word} //

{The supplied gsum weights. Vowels are ordered a e o u i y.
 The shared weight for t and v is deliberate.} //
{a 1 e 2 o 3 u 4 i 5 y 6} _gvowels`
{b 1 c 2 d 3 f 4 g 5 h 6 j 7 k 8 l 9 m 10 n 11 p 12 q 13 r 14 s 15 t 16 v 16 w 17 x 18 z 19} _gcons`
{0 \( {~_gvowels~} _gt` \) _gsum} 'vprice' ><
{0 \( {~_gcons~} _gt` \) _gsum} 'cprice' ><
{_gtext@ {~_gtext~} ord {~_gtext~} rord} 'gpair' ><
{_gtext@ {~_gtext~} gpair _grev@ _gfwd@
 {~_gfwd~} {~_grev~} {~_gfwd~} {~_grev~} add {~_gfwd~} {~_grev~} mul
 {~_gfwd~} {~_grev~} sub {~_gtext~} vprice {~_gtext~} cprice
 0 \( {~_gtext~} words count \)} 'gprofile' ><

{Trial division with multiplicity. Skip even candidates after 2.} //
{_pfd~ _pff \l _pfn~ _pfd~ \/ =~ _pfn# _pfwalk..} _pfhit$
{_pfn~ 1 \<<= \<-? \//
 _pfd~ _pfd~ \* =~ _pfn~ \>> _pfn~ _pff \l? \<-? \//
 _pfn~ _pfd~ \% =~ 0 \== _pfhit..? \<-? \//
 _pfd; _pfd~ 3 \>> _pfd;? \// _pfwalk..} _pfwalk$
{1 \( _pfn# _pff \l- 2 _pfd# _pfwalk.. _pff spill \)} 'pfactors' ><
{1 \( pfactors sum \)} 'pfsum' ><
{1 \( chars sum \)} 'digitsum' ><
{dup pfsum swap digitsum mul} 'pfstep' ><

{pfR uses the original digit sum for the first term only.
 The source starts its counter at -1, so limit 32 allows 33 terms.} //
{_pfcap~ 0 \<< \<-? \//
 {x~_pfseen~x} {,~_pfnext~,} has \<-? \//
 {~_pfseen~~_pfnext~,} _pfseen@
 _pfnext~ _pfterms \l _pfcap:
 _pfnext~ pfstep _pfnext# _pfmore..} _pfmore$
{2 \( _pflim@ _pfstart@ {~_pflim~} _pfcap# _pfterms \l- {,} _pfseen@
 {~_pfstart~} digitsum _pfds# {~_pfstart~} pfsum _pftotal#
 _pftotal~ _pfds~ mul _pfdp# _pfdp~ pfsum _pfds~ mul _pfnext#
 _pfmore.. _pfterms spill \)} 'pfchain' ><
{2 \( pfchain sum _pftotal~ add _pfend#
 _pftotal~ _pfds~ _pfdp~ _pfend~ _pfend~ digitsum dup _pfds~ add \)} 'pfreport' ><

\)
