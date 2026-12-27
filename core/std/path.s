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

{2 frame :result path_match {~:result~} endframe} 'pathmatch' ><
{2 frame :result fs_walk    {~:result~} endframe} 'walkfiles' ><
endframe
