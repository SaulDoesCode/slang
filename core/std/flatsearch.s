{std/flatsearch.s  Aho-Corasick over visible workspace values.
 Each node has a byte string of labels, parallel child IDs, terminal
 pattern IDs, a failure link and the closest proper terminal suffix.} //
0 \( _flatsearch.s~ 1 \= \) <-?
0 \( 1 _flatsearch.s#
std/flatsdb.s.

{{} _aclabels \l 0 _acfail \l 0 _acdict \l
 {_acE~_acsize~} \l- {_acO~_acsize~} \l- _acsize;} '_acnode' ><
{_fcursor~ 2 eq {0 _fcursor#} when 0 _acbuilt#} '_acreset' ><
{0 \( _acreset 0 _acsize# 0 _acpatterns# _aclens \l-
 _aclabels \l- _acfail \l- _acdict \l- _acnode _fstart _fgood \)} 'flatsearchnew' ><
flatsearchnew

{_aclabels _acat~ _acset \[l]
 {~_acset~} {~_acbyte~} findbytes _acslot#
 _acslot~ 0 lt {-1 _acdest#}
 {{_acE~_acat~} _acslot~ _acedge \[l] _acedge~ 0 add _acdest#} if} '_aclookup' ><
{{~_acpat~} n~ 1 bytepart _acbyte@ _aclookup
 _acdest~ 0 lt
 {{~_acset~~_acbyte~} _aclabels _acat~ \l=
 _acsize~ {_acE~_acat~} \l _acsize~ _acdest# _acnode} when
 _acdest~ _acat#} _acinsert$
{_fstart _acpat@ {~_acpat~} bytelen _acwidth@
 {_acreset {~_acwidth~} _aclens \l
 {~_acwidth~} 0 gt {0 _acat# {~_acwidth~} _acinsert \&&&
 _acpatterns~ {_acO~_acat~} \l} when _acpatterns;}
 {{invalid-pattern} _ffail} if _fgood} '_acadd' ><
{1 \( _acadd \)} 'flatpatternb' ><
{1 \( asbytes _acadd \)} 'flatpattern' ><

{_aclookup
 {_acdest~ 0 lt {_acat~ 0 gt} when}
 {_acfail _acat~ _acback \[l] _acback~ 0 add _acat# _aclookup} while
 _acdest~ 0 max 0 add _acat#} '_acadvance' ><
{_acat~ 0 gt
 {{_acO~_acat~} _aclen \#l _aclen~ 0 gt {_acat~}
 {_acdict _acat~ _acsuffix \[l] _acsuffix~} if} {0} if} '_acterm' ><
{{_acE~_acparent~} n~ _acchild \[l] _acchild~ _acqueue \l
 _acparent~ 0 gt
 {{~_acedges~} n~ 1 bytepart _acbyte@
 _acfail _acparent~ _acback \[l] _acback~ 0 add _acat# _acadvance
 _acat~ _acfail _acchild~ \l= _acterm _acdict _acchild~ \l=} when} _aclink$
{_acqueue n~ _acparent \[l] _aclabels _acparent~ _acedges \[l]
 {~_acedges~} bytelen _aclink \&&&} _acbreadth$
{_acqueue \l- 0 _acqueue \l _acsize~ _acbreadth \&&& 1 _acbuilt#} '_acbuild' ><

{_fstart _fseek _fgood
 {_acbuilt~ 0 eq {_acbuild} when
 {~_fkey~} _acprefix@ {~_fkl~} _acplen@ _flo~ _acrow#
 0 _acpos# 0 _acbytes# 0 _acout# 2 _fcursor#} when _fgood} '_acstart' ><
{1 \( _acstart \)} 'flatsearchb' ><
{1 \( asbytes _acstart \)} 'flatsearch' ><
{0 _fcursor# {end} _ffail} '_acend' ><
{_acrow~ _fn~ lt
 {_fkeys _acrow~ _ackey \[l]
 {~_ackey~} {~_acprefix~} commonbytes {~_acplen~} eq
 {_fvalues _acrow~ _acvalue \[l] _acrow;
 {~_acvalue~} bytelen _acbytes# 0 _acpos# 0 _acat#}
 {_acend} if} {_acend} if} '_acnextrow' ><
{_acpos~ 128 mod _acin#
 _acin~ 0 eq
 {{~_acvalue~} _acpos~ _acbytes~ _acpos~ sub 128 min bytepart _acblock@} when
 {~_acblock~} _acin~ 1 bytepart _acbyte@ _acpos; _acadvance
 _acterm 0 add _acout# 0 _acix#} '_acstep' ><
{_acpos~ _acbytes~ lt {_acstep} {_acnextrow} if} '_acwalk' ><
{{_acO~_acout~} _acix~ _acid \[l] _acix;
 _aclens _acid~ _aclength \[l] _acpos~ _aclength~ sub _acstartpos#
 {_acO~_acout~} _actotal \#l _acix~ _actotal~ eq
 {_acdict _acout~ _acback \[l] _acback~ 0 add _acout# 0 _acix#} when} '_acemit' ><
{_fstart _fcursor~ 2 ne {{cursor-invalid} _ffail} when
 _acsize~ 1 eq {_fgood {_acend} when} when
 {_fgood {_acout~ 0 eq} when} {_acwalk} while
 _fgood {_acemit} when} '_acnext' ><
{0 \( _acnext _fgood {{~_ackey~} _acid~ _acstartpos~} {{} 0 0} if _fgood \)} 'flathitb' ><
{0 \( _acnext _fgood {{~_ackey~} _futf _acid~ _acstartpos~} {{} 0 0} if _fgood \)} 'flathit' ><
\)
