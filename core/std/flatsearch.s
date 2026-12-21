{std/flatsearch.s  Aho-Corasick over visible workspace values.
 Each node has a byte string of labels, parallel child IDs, terminal
 pattern IDs, a failure link and the closest proper terminal suffix.} //
0 \( _flatsearch.s~ 1 \= \) <-?
0 \( 1 _flatsearch.s#
std/flatsdb.s.

{{} _aclabels \l 0 _acfail \l 0 _acdict \l 0 _acbase \l 0 _acown \l
 {_acE~_acsize~} \l- {_acO~_acsize~} \l- _acsize;} '_acnode' ><
{_fcursor~ 2 eq {0 _fcursor#} when 0 _acbuilt#} '_acreset' ><
{0 \( _acreset 0 _acsize# 0 _acpatterns# {} _acprev@ _acroute \l- 0 _acroute \l
 _aclens \l-
 _aclabels \l- _acfail \l- _acdict \l- _acbase \l- _acown \l- _acstop \l- _acnode _fstart _fgood \)} 'flatsearchnew' ><
flatsearchnew
{One first match per value. The prefix lower bound comes from _fseek.
 Find the end without replacing an active search or range cursor.} //
{_flo~ _fhi~ lt {_fmid _fkeys _fm~ _fprobe \[l]
 {~_fprobe~} {~_fkey~} commonbytes {~_fkl~} eq
 {_fm~ inc _flo#} {_fm~ _fhi#} if} when} _acbound$
{_acoffsets n~ _acwhere \[l] _acwhere~ 0 ge
 {_fkeys _acfirst~ n~ add _fk \[l] _femitkey _acwhere~ _fmatch \l} when} _acfound$
{_acneedle@ _fstart _fseek _fmatch \l-
 _fgood {_flo~ _acfirst# _fn~ _fhi# 12 _acbound \&&&
 _acxor~ 1 eq
 {_fvalues _acfirst~ _flo~ {~_acneedle~} _acoffsets \byte_xfind_rows}
 {_fvalues _acfirst~ _flo~ {~_acneedle~} _acoffsets \byte_find_rows} if
 {_flo~ _acfirst~ sub _acfound \&&&} {{invalid-needle} _ffail} if} when
 _fgood {} {_fmatch \l-} if} '_acfind' ><
{2 \( 0 _ftext@ 0 _acxor@ _acfind \) _fmatch spill _fgood} 'flatfindb' ><
{2 \( 1 _ftext@ 0 _acxor@ asbytes swap asbytes swap _acfind \) _fmatch spill _fgood} 'flatfind' ><
{2 \( 0 _ftext@ 1 _acxor@ _acfind \) _fmatch spill _fgood} 'flatfindxorb' ><
{2 \( 1 _ftext@ 1 _acxor@ asbytes swap asbytes swap _acfind \) _fmatch spill _fgood} 'flatfindxor' ><

{One first offset per pattern per key. Pattern IDs follow list order.
 The batch owns scratch columns independent of the streaming trie.} //
{_acoffsets _acindex~ _acwhere \[l] _acindex;
 _acwhere~ 0 ge {{~_acbatchkey~} n~ _acwhere~ _fmatch \l} when} _accolumn$
{_fkeys _acfirst~ n~ add _acbatchkey \[l] _accolumns~ _accolumn \&&&} _acbatchrow$
{_aclist@ _fstart _fseek _fmatch \l-
 _fgood {_flo~ _acfirst# _fn~ _fhi# 12 _acbound \&&&
 {~_aclist~} _accolumns \#l
 _acxor~ 1 eq
 {_fvalues _acfirst~ _flo~ {~_aclist~} _acoffsets \byte_xfind_many_rows}
 {_fvalues _acfirst~ _flo~ {~_aclist~} _acoffsets \byte_find_many_rows} if
 {0 _acindex# _flo~ _acfirst~ sub _acbatchrow \&&&}
 {{invalid-batch} _ffail} if} when
 _fgood {} {_fmatch \l-} if} '_acmany' ><
{2 \( 0 _acxor@ _acmany \) _fmatch spill _fgood} 'flatfindmanyb' ><
{2 \( 1 _acxor@ _acmany \) _fmatch spill _fgood} 'flatfindmanyxorb' ><

{_aclabels _acat~ _acset \[l]
 {~_acset~} {~_acbyte~} findbytes _acslot#
 _acslot~ 0 lt {-1 _acdest#}
 {{_acE~_acat~} _acslot~ _acedge \[l] _acedge~ 0 add _acdest#} if} '_aclookup' ><
{The route holds one node ID per depth of the previous nonempty pattern.
 Only the common prefix is valid for reuse. Node IDs survive link rebuilds.} //
{0 _acroute \l} _acroom$
{_acsize~ {_acE~_acat~} \l _acsize~ _acat# _acnode
 _acdepth; _acat~ _acroute _acdepth~ \l=} _acgrow$
{{~_acpat~} _acdepth~ 1 bytepart _aclabels _acat~ \l=
 _acgrow.} _acsuffixbyte$
{At the first missing edge only the parent has existing labels.
 All remaining nodes are new and need no searches.} //
{{~_acset~~_acbyte~} _aclabels _acat~ \l= _acgrow.
 {~_acwidth~} _acdepth~ sub _acsuffixbyte \&&&} _acbranch$
{_acdepth~ {~_acwidth~} \== <-? //
 {~_acpat~} _acdepth~ 1 bytepart _acbyte@ _aclookup
 _acdest~ 0 \<< _acbranch.? //
 _acdepth~ {~_acwidth~} \== <-? //
 _acdest~ _acat# _acdepth; _acat~ _acroute _acdepth~ \l=
 _acwalkpath..} _acwalkpath$
{_acroute _acspace \#l
 {~_acwidth~} _acspace~ ge {{~_acwidth~} inc _acspace~ sub _acroom \&&&} when
 {~_acprev~} {~_acpat~} commonbytes _acdepth#
 _acroute _acdepth~ _acparentid \[l] _acparentid~ 0 add _acat#
 {~_acpat~} _acprev@ _acwalkpath.} '_acpath' ><
{_fstart _acpat@ {~_acpat~} bytelen _acwidth@
 {_acreset {~_acwidth~} _aclens \l
 {~_acwidth~} 0 gt {_acpath
 _acpatterns~ {_acO~_acat~} \l _acat~ _acown _acat~ \l=} when _acpatterns;}
 {{invalid-pattern} _ffail} if _fgood} '_acadd' ><
{1 \( _acadd \)} 'flatpatternb' ><
{1 \( asbytes _acadd \)} 'flatpattern' ><

{_aclookup
 _acat~ 0 gt {{_acdest~ 0 lt {_acat~ 0 gt} when}
 {_acfail _acat~ _acback \[l] _acback~ 0 add _acat# _aclookup} while} when
 _acdest~ 0 max 0 add _acat#} '_acadvance' ><
{{_acE~_acparent~} n~ _acchild \[l] _acchild~ _acqueue \l
 _acparent~ 0 gt
 {{~_acedges~} n~ 1 bytepart _acbyte@
 _acfail _acparent~ _acback \[l] _acback~ 0 add _acat# _acadvance
 _acat~ _acfail _acchild~ \l=
 _acstop _acat~ _acsuffix \[l] _acsuffix~ _acdict _acchild~ \l=
 _acsuffix~ 0 gt {_acown _acchild~ _acself \[l] _acself~ 0 eq
 {_acsuffix~ _acstop _acchild~ \l=} when} when} when} _aclink$
{Children are consecutive in breadth-first order. Reuse the queue as
 the target column. Each stop entry identifies the first output state.} //
{_acqueue n~ _acparent \[l] _aclabels _acparent~ _acedges \[l]
 _acqueue _acoffset \#l _acoffset~ _acbase _acparent~ \l=
 {~_acedges~} bytelen _aclink \&&&} _acbreadth$
{_acown _acstop \lcopy _acqueue \l- 0 _acqueue \l _acsize~ _acbreadth \&&& 1 _acbuilt#} '_acbuild' ><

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
{{~_acvalue~} _acpos~ _acat~ _aclabels _acbase _acqueue _acfail _acstop _acpos _acat \byte_walk
 {_acstop _acat~ _acresult \[l] _acresult~ 0 add _acout# 0 _acix#}
 {{invalid-search-table} _ffail} if} '_acstep' ><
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
