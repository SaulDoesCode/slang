{std/path.s  Slash paths. No lexical operation touches the filesystem.} //
std/bytes.s.
0 frame _path.s~ 1 = endframe <-?
0 frame 1 _path.s#

{Keep the host path boundary in bytes, including for Unicode names.} //
{4096} 'path.limit' ><
{1 frame asbytes :encoded@
    {~:encoded~} 00 findbytes -1 {==} check
    {~:encoded~} bytelen path.limit {<<=} check mul
 endframe} 'path.valid' ><
{drop {invalid path or pattern} no} 'path.invalid' ><

{A leading slash anchors the stack. At its root a parent is a no-op.
 A relative path can accumulate any number of unresolved parents.} //
{path.parts :length #l :length~ 0 eq {{~path.prefix~} {} same {{..} path.parts l} when}
 {path.parts -1 :last [l] {~:last~} {..} same
  {{..} path.parts l} {path.parts -l} if} if} 'path.up' ><

{path.input n~ :part [l]
 {~:part~} {} same <-?
 {~:part~} {.} same <-?
 {~:part~} {..} same  {~:part~} {drop path.up} {path.parts l} if} path.step$

{path.parts :joined {/} l/
 {~path.prefix~~:joined~} dup {} same {drop {.}} when yes} 'path.render' ><

{dup {} same {drop {.}} when
 path.input {/} /l  path.parts l-
 path.input 0 :first [l]
 {~:first~} {} same {/} {} drop? nip! path.prefix@
 path.input :count #l  :count~ path.step &&&
 path.render} 'path.normalize' ><

{1 frame dup path.valid {path.normalize} {path.invalid} guard endframe} 'pathclean' ><

{2 frame :tail@ :base@
    {~:base~} path.valid {~:tail~} path.valid mul :valid#
    {~:base~} {~:tail~} :valid~
    { :child@ pathclean :parent@
      {~:child~} asbytes 2f findbytes 0 eq
      {~:child~} {~:parent~/~:child~} drop? nip! path.normalize }
    {drop path.invalid} guard
 endframe} 'pathjoin' ><
{{..} pathjoin} 'pathparent' ><

{1 frame pathclean
    {dup {.} differ {drop {} :name@ path.parts -1 :name [l] {~:name~}} when yes} when
 endframe} 'pathbase' ><

{A dot at the start of a filename belongs to the stem.} //
{dup {.} same {drop {}} when  dup {..} same {drop {}} when
 :name@ {~:name~} path.dots {.} /l
 path.dots :count #l  path.dots 0 :first [l]
 {~:first~} {} same 2 1 drop? nip! :count~ lt
 {~:name~} {drop path.dots -l path.dots :stem {.} l/ {~:stem~} {~$~}}
 {{}} if yes} 'path.suffix' ><
{1 frame pathbase {path.suffix nip}  when endframe} 'pathext'  ><
{1 frame pathbase {path.suffix drop} when endframe} 'pathstem' ><

{Compare components only while both sides still share a prefix.
  An unmatched parent in the base would require knowing the working directory.} //
{n~ path.common~ ne <-?
 path.from n~ :left [l]  path.to n~ :right [l]
 {~:left~} {~:right~} same path.common;?} path.compare$

{path.from n~ path.common~ add :part [l]
 {~:part~} {..} same 1 path.unknown#? //
 {..} path.parts l} path.ascend$

{path.to n~ path.common~ add :part [l]
 {~:part~} path.parts l} path.descend$

{path.from :left #l  path.to :right #l
 0 path.common#  0 path.unknown#
 :left~ :right~ min path.compare &&&
 path.parts l-  {} path.prefix@
 :left~  path.common~ sub path.ascend  &&&
 :right~ path.common~ sub path.descend &&&
 path.unknown~ 1 eq {{unknown parent path} no} {path.render} if} 'path.route' ><

{2 frame :target@ path.normalize drop
    path.parts path.from lcopy  {~path.prefix~} :root@
    {~:target~} path.normalize drop  path.parts path.to lcopy
    {~:root~} {~path.prefix~} same
    {path.route} {{different path roots} no} if
 endframe} 'path.between' ><

{2 frame :target@ :base@
    {~:base~} path.valid {~:target~} path.valid mul :valid#
    {~:base~} {~:target~} :valid~ {path.between} {drop path.invalid} guard
 endframe} 'pathrelative' ><

{A row records which prefixes match. A star keeps the old cell or
 extends the new cell to its left. A literal advances diagonally.
 Use the same recurrence for letters and for whole path components.} //
{0 glob.row l} glob.zero$
{glob.row l-  1 glob.row l  glob.width~ glob.zero &&&} 'glob.start' ><

{glob.row n~ glob.left [l]
 n~ 1 add :column#
 glob.row :column~ glob.above [l]
 {~glob.left~} {~glob.above~} add 0 {>>} check glob.row :column~ l=} glob.extend$

{glob.row 0 glob.diagonal [l]  0 glob.row 0 l=} 'glob.advance' ><
{inc :column@ :value@
 glob.row {~:column~} glob.diagonal [l]
 {~:value~} glob.row {~:column~} l=} 'glob.write' ><

{glob.letters n~ :letter [l]
 {~glob.token~} {?} {=} check
 {~glob.token~} {~:letter~} {=} check add 0 {>>} check
 {~glob.diagonal~} mul n~ glob.write} glob.letter$

{glob.pattern n~ glob.token [l]
 {~glob.token~} {*} {=} check
 {glob.width~ glob.extend &&&}
 {glob.advance glob.width~ glob.letter &&&} guard} glob.character$

{Save the outer row while matching one component character by character.} //
{glob.row glob.saved lcopy
 glob.width~ :width#  {~glob.diagonal~} :diagonal#
 {~glob.part~} glob.letters {} /l  glob.letters glob.width #l
 {~glob.rule~} glob.pattern {} /l  glob.pattern :length #l
 glob.start  :length~ glob.character &&&
 glob.row glob.width~ :matched [l]
 glob.saved glob.row lcopy  :width~ glob.width#  :diagonal~ glob.diagonal@
 {~:matched~}} 'glob.component' ><

{n~ :index#
 {~glob.diagonal~} 0 {==} check {0}
 {glob.parts n~ glob.part [l]
  {~glob.rule~} {~glob.part~} {=} check {1} {glob.component} guard} guard
 :index~ glob.write} glob.segment$

{glob.rules n~ glob.rule [l]
 {~glob.rule~} {**} {=} check
 {glob.width~ glob.extend &&&}
 {glob.advance glob.width~ glob.segment &&&} guard} glob.level$

{1 frame asbytes 2f findbytes 0 {==} check endframe} 'path.absolute' ><
{1 frame :pattern@
    {~:pattern~} path.absolute glob.absolute#
    {~:pattern~} asbytes bytelen inc glob.cost#
    {~:pattern~} glob.rules {/} /l  glob.rules glob.depth #l
 endframe} 'glob.prepare' ><

{1 frame :path@
    {~:path~} glob.parts {/} /l  glob.parts glob.width #l
    glob.start  glob.depth~ glob.level &&&
    glob.row glob.width~ :hit [l]
    {~:path~} path.absolute glob.absolute~ {==} check {~:hit~} mul yes
 endframe} 'glob.test' ><

{2 frame :pattern@ :path@
    {~:path~} path.valid {~:pattern~} path.valid mul :valid#
    {~:path~} {~:pattern~} :valid~
    {glob.prepare glob.test} {drop path.invalid} guard
 endframe} 'pathmatch' ><

{Names are separated by NUL, which cannot occur in a filename.
 Quote individual paths only after the filter has accepted them.} //
{64000000} 'glob.worklimit' ><
{glob.remaining~ 0 lt <-?
 walk.names n~ :name [l]
 {~:name~} asbytes bytelen inc glob.cost~ mul :work#
 glob.remaining~ :work~ sub glob.remaining#
 glob.remaining~ 0 lt <-?
 {~:name~} glob.test 1 eq
 {~:name~} {:quoted json_quote {~:quoted~} walk.hits l} {drop} if} walk.consider$

{:names@ walk.hits l-  glob.worklimit glob.remaining#
 00 astext :separator@
 {~:names~} walk.names {~:separator~} /l
 walk.names :count #l  :count~ walk.consider &&&
 glob.remaining~ 0 lt
 {{glob work limit} no}
 {walk.hits :items {,} l/ {[~:items~]} yes} if} 'walk.filter' ><

{1 frame :names fs_names {~:names~} endframe} 'walk.namesof' ><
{2 frame :pattern@ :root@
    {~:root~} path.valid {~:pattern~} path.valid mul :valid#
    {~:root~} {~:pattern~} :valid~
    {glob.prepare walk.namesof
     {dup {} same {drop {[]} yes} {walk.filter} if} when}
    {drop path.invalid} guard
 endframe} 'walkfiles' ><
endframe
