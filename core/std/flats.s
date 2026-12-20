{std/flats.s  Ordered byte pairs. One active workspace.
 All data stays in lists or byte strings. No keys are executed as names.} //
0 \( _flats.s~ 1 \= \) <-?
0 \( 1 _flats.s#
std/bytes.s.
std/line.s.

{0 \( 1 _fok# {} _ferr@ \)} '_fstart' ><
{_ferr@ 0 _fok#} '_ffail' ><
{_fok~ 1 eq} '_fgood' ><
{{~_ferr~}} 'flaterror' ><
{An attached staging session records only successful workspace edits.} //
0 _stlive# 0 _stremain#
{0 _stlive# 0 _stremain# 0 _stpending# 0 _stcount# _stops \l- {} _stbase@} '_stdetach' ><
{0 \( _stdetach _fkeys \l- _fvalues \l- 0 _fn# 0 _dbfast# 0 _findex# 1 _dbedited# 0 _gemvalid# 0 _fcursor# \)} '_fclear' ><
{0 \( _fn~ \)} 'flatcount' ><
{0 \( _fstart _fclear 0 _fwide# 0 _freading# {} _fpath@ {} _fbase@ _fgood \)} 'flatnew' ><

{Lower bound on the sorted keys. The multi-page workspace supports up to 4095 entries.} //
{_flo~ _fhi~ add 2 mod _fr#
 _flo~ _fhi~ add _fr~ sub 2 div _fm#} '_fmid' ><
{_fmid
 _fkeys _fm~ _fprobe \[l]
 {~_fprobe~} {~_fkey~} byteorder 0 lt {_fm~ inc _flo#} {_fm~ _fhi#} if} '_fhalf' ><
{_flo~ _fhi~ lt {_fhalf} when} _fstep$
{Upper bound on branch separators. Equality goes to the right child.} //
{_flo~ _fhi~ lt {_fmid _dbsep _fm~ _fprobe \[l]
 {~_fprobe~} {~_fkey~} byteorder 0 gt {_fm~ _fhi#} {_fm~ inc _flo#} if} when} _fchild$
{_dbleaves~ dec _fhi# 6 _fchild \&&& _flo~ _fleaf#
 _dbends _flo~ _fupper \[l] _fupper~ _fhi#
 _flo~ 0 gt {_dbends _flo~ dec _flower \[l] _flower~ _flo#} when} '_froute' ><
{0 _fleaf# 0 _flo# _fn~ _fhi# _findex~ 1 eq {_froute} when 12 _fstep \&&& 0 _ffound#
 _flo~ _fn~ lt {_fkeys _flo~ _fprobe \[l] {~_fprobe~} {~_fkey~} same {1 _ffound#} when} when} '_ffind' ><
{_fkey@ {~_fkey~} bytelen _fkl@ {{~_fkl~} 1000 gt {{key-too-long} _ffail}
 {{~_fkey~} 0 {~_fkl~} bytepart _fkey@ _ffind} if} {{invalid-key} _ffail} if} '_fseek' ><
{_fvalues _flo~ _fanswer \[l] {~_fanswer~}} '_fvalue' ><
{1 \( _fstart _fseek _fgood {_ffound~ 1 eq {_fvalue} {{missing} _ffail {}} if} {{}} if _fgood \)} 'flatgetb' ><
{1 \( asbytes flatgetb {astext { } {drop {invalid-utf8} _ffail {}} if} when _fgood \)} 'flatget' ><
{_fkeys _ffrom~ _fk \[l] _fvalues _ffrom~ _fv \[l]
 {~_fk~} _fkeys _fto~ \l= {~_fv~} _fvalues _fto~ \l=} '_fshift' ><
{_fn~ n~ sub _fto# _fto~ dec _ffrom# _fshift} _fright$
{{} _fkeys \l {} _fvalues \l _fn~ _flo~ sub _fright \&&& _fn;} '_finsert' ><
{_ffound~ 0 eq {{~_fkey~} _fkeys _flo~ \l=} when {~_fval~} _fvalues _flo~ \l=} '_fset' ><
{Equal-width replacements preserve every split. Keep the encoded
 inline row current and invalidate only its containing leaf.} //
{_fvalues _flo~ _foldval \[l]
 {~_foldval~} bytelen {~_fvl~} eq
 {{~_fvl~} inc 2 mul var14 _fnewtag@
  {~_fnewtag~00~_fval~} _dbvals _flo~ \l= 1 _dbdirty _fleaf~ \l=}
 {0 _dbfast#} if} '_fdirty' ><
{_ffound~ 0 eq {_fn~ _fwide~ 3076 mul 1019 add ge {{page-full} _ffail} {0 _dbfast# _finsert} if} when
 _fgood {_dbfast~ 1 eq {_fdirty} when _dbfast~ 0 eq {0 _findex#} when 1 _dbedited# 0 _gemvalid# 0 _fcursor# _fset _stlive~ 1 eq {_stput} when} when} '_fupsert' ><
{_stlive~ 1 eq {_stremain~ 0 gt {{replay-pending} _ffail} when} when} '_stready' ><
{2 \( _fstart _fval@ _fseek _stready _fgood
 {{~_fval~} bytelen _fvl@ {{~_fvl~} _fwide~ 64535 mul 1000 add gt {{value-too-long} _ffail}
 {{~_fval~} 0 {~_fvl~} bytepart _fval@ _fupsert} if} {{invalid-value} _ffail} if} when _fgood \)} 'flatputb' ><
{2 \( asbytes swap asbytes swap flatputb \)} 'flatput' ><
{_flo~ n~ add _fto# _fto~ inc _ffrom# _fshift} _fleft$
{0 _dbfast# 0 _findex# 1 _dbedited# 0 _gemvalid# 0 _fcursor# _fn: _fn~ _flo~ sub _fleft \&&& _fkeys \-l _fvalues \-l} '_fremove' ><
{1 \( _fstart _fseek _stready _fgood {_ffound~ 1 eq {_fremove _stlive~ 1 eq {_stdel} when} {{missing} _ffail} if} when _fgood \)} 'flatdelb' ><
{1 \( asbytes flatdelb \)} 'flatdel' ><
{_ftext~ 1 eq
 {{~_fk~} astext {_fmatch \l} {drop {invalid-utf8} _ffail 0 _fmore#} if}
 {{~_fk~} _fmatch \l} if} '_femitkey' ><
{_fmore~ 1 eq {_flo~ n~ add _fi# _fkeys _fi~ _fk \[l]
 {~_fk~} {~_fkey~} commonbytes {~_fkl~} eq
 {_femitkey} {0 _fmore#} if} when} _fprefix$
{_fstart _fseek _fmatch \l- 1 _fmore#
 _fgood {_fn~ _flo~ sub _fprefix \&&&} when
 _fgood {} {_fmatch \l-} if} '_fscan' ><
{1 \( 0 _ftext@ _fscan \) _fmatch spill _fgood} 'flatkeysb' ><
{1 \( 1 _ftext@ asbytes _fscan \) _fmatch spill _fgood} 'flatkeys' ><
{Half-open cursor. Any edit invalidates the current position.} //
{_fendkey@ _fstart _fseek 0 _fcursor#
 _fgood {_flo~ _fpos# {~_fendkey~} _fseek
 _fgood {_flo~ _fstop# 1 _fcursor#} when} when _fgood} '_frange' ><
{2 \( _frange \)} 'flatrangeb' ><
{2 \( asbytes swap asbytes swap _frange \)} 'flatrange' ><
{_fstart _fcursor~ 1 eq
 {_fpos~ _fstop~ lt {_fkeys _fpos~ _fk \[l] _fvalues _fpos~ _fv \[l]
  _fpos; {~_fk~} {~_fv~}} {{end} _ffail {} {}} if}
 {{cursor-invalid} _ffail {} {}} if _fgood} '_fnextpair' ><
{0 \( _fnextpair \)} 'flatnextb' ><
{astext {} {drop {invalid-utf8} _ffail {}} if} '_futf' ><
{0 \( _fnextpair {_futf swap _futf swap _fgood {} {drop drop {} {}} if} when _fgood \)} 'flatnext' ><

{FLATSDB2 kind 10. Payload offsets are relative to the prefix length byte.
 Entries are canonical varints, key suffixes and inline byte values.} //
{_fkeys 0 _ffirst \[l] _fkeys -1 _flast \[l]
 {~_ffirst~} {~_flast~} commonbytes 255 min _fp#
 {~_ffirst~} 0 _fp~ bytepart _fpre@} '_fshared' ><
{_fkeys n~ _fk \[l] _fvalues n~ _fv \[l]
 {~_fk~} bytelen _fp~ sub _fks#
 {~_fk~} _fp~ _fks~ bytepart _fsuf@
 _fks~ var14 _fksize@ {~_fv~} bytelen 2 mul var14 _ftag@
 {~_fksize~~_fsuf~~_ftag~~_fv~} _fentry@
 _foff~ le16 _fslot@ {~_fslots~~_fslot~} _fslots@
 {~_fentry~} bytelen _foff~ add _foff#
 _foff~ 4080 gt {{page-full} _ffail} {{~_fbody~~_fentry~} _fbody@} if} '_fpack' ><
{_fgood {_fpack} when} _fpackone$
{_fp~ le8 _fplen@ _fn~ le16 _fnumhex@
 {0a0000000000000000000000~_fplen~~_fnumhex~~_fpre~~_fslots~~_fbody~} 4092 padbytes _fbytes@
 {~_fbytes~} crc32 le32 _fcrc@ {~_fcrc~~_fbytes~}} '_fseal' ><
{0 \( _fstart 0 _fp# {} _fpre@ _fn~ 1 gt {_fshared} when
 _fn~ 2 mul _fp~ add 3 add _foff# {} _fslots@ {} _fbody@
 _fwide~ 1 eq {{use-flatdbcommit} _ffail} when _fgood {_fn~ _fpackone \&&&} when _fgood {_fseal} {{}} if _fgood \)} 'flatpage' ><

{Validate into scratch lists. Never install a partial page.} //
{{invalid-leaf} _ffail} '_fcorrupt' ><
{_fwidth# {~_fraw~} _fc~ _fwidth~ bytepart _ftmp@
 {_fc~ _fwidth~ add _fc# {~_ftmp~}} {_fcorrupt {}} if} '_ftake' ><
{1 _ftake _fone@ {~_fone~} levalue 128 ge
 {1 _ftake _ftwo@ {~_fone~~_ftwo~}} {{~_fone~}} if unvar14
 {} {drop _fcorrupt 0} if} '_fvar' ><
{_fvar _fks# _freading~ 1 eq {_shactive~ 1 eq} when {_fks~ 1024 gt} when
 {_fks~ _shdecodekey _fk@}
 {_fks~ _fp~ add 1000 gt {_fcorrupt} when
 _fks~ _ftake _fsuf@ {~_fpre~~_fsuf~} _fk@} if
 _fvar _ftype# _freading~ 1 eq {_dbrecord} { _ftype~ 2 mod 0 ne {_fcorrupt} when
 _ftype~ 2000 gt {_fcorrupt} when
 _ftype~ 2 div _ftake _fv@} if
 n~ 0 gt {{~_fprev~} {~_fk~} byteorder -1 ne {_fcorrupt} when} when
 {~_fk~} _fprev@ {~_fk~} _fnewk \l {~_fv~} _fnewv \l} '_funpack' ><
{_fgood {{~_fraw~} n~ 2 mul _fdir~ add 2 bytepart levalue _fc~ 16 sub eq
 {_funpack} {_fcorrupt} if} when} _funpackone$
{_fnewk n~ _fk \[l] _fnewv n~ _fv \[l]
 {~_fk~} _fkeys \l {~_fv~} _fvalues \l} _finstall$
{16 _fc# 1 _ftake levalue _fp# 2 _ftake levalue _fnum#
 _fp~ _ftake _fpre@ _fc~ _fdir# _fc~ _fnum~ 2 mul add _fc#
 _fc~ 4096 gt {_fcorrupt} when
 _fnum~ 1019 gt {_fcorrupt} when
 _fnum~ 2 lt {_fp~ 0 ne {_fcorrupt} when} when
 _fgood {_fnum~ _funpackone \&&&} when
 _fgood {{~_fraw~} 0 _fc~ bytepart 4096 padbytes {~_fraw~} differ {_fcorrupt} when} when} '_fparse' ><
{{~_fraw~} 0 4096 bytepart _fraw@
 {~_fraw~} 4 12 bytepart {0a0000000000000000000000} differ {_fcorrupt} when
 {~_fraw~} 4 4092 bytepart crc32 {~_fraw~} 0 4 bytepart levalue ne {{bad-crc} _ffail} when
 _fgood {_fparse} when} '_fcheck' ><
{_fraw@ _fstart 0 _freading# _fnewk \l- _fnewv \l-
 {~_fraw~} bytelen 4096 eq {_fcheck} {_fcorrupt} if
 _fgood {_fclear 0 _fwide# _fnum~ _fn# _fn~ _finstall \&&&} when
 _fnewk \l- _fnewv \l- _fgood} '_fload' ><
{1 \( _fload {{} _fpath@ {~_fraw~} _fbase@} when _fgood \)} 'flatload' ><

{The working set is the transaction. Opening or committing a page
 establishes a rollback point. A failed commit retains all changes.} //
{_fnext@ {~_fwhere~} {~_fexpected~} {~_fnext~} publishbytes
 {drop {~_fwhere~} _fpath@ {~_fnext~} _fbase@} {_ffail} if} '_fwrite' ><
{1 \( _fwhere@ {-} _fexpected@ flatpage {_fwrite} {drop} if _fgood \)} 'flatcreate' ><
{1 \( _fwhere@ _fstart {~_fwhere~} 0 0 readbytes
 {_fload {{~_fwhere~} _fpath@ {~_fraw~} _fbase@} when} {_ffail} if _fgood \)} 'flatopen' ><
{0 \( {~_fpath~} _fwhere@ {~_fbase~} _fexpected@ flatpage
 {{~_fpath~} {} same {_fbase@} {_fwrite} if} {drop} if _fgood \)} 'flatcommit' ><
{0 \( _fwide~ 1 eq {{use-flatdbrollback} _ffail} {{~_fbase~} {} same {_fclear _fstart} {{~_fbase~} _fload} if} if _fgood \)} 'flatrollback' ><
flatnew
\)
