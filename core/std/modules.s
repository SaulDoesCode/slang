{std/modules.s  A file advertises its public calls on an empty request.
 The caller installs only the names it selects, for one quotation.} //
std/text.s.
0 frame modules.loaded~ 1 = endframe <-?
0 frame 1 modules.loaded#

{2 frame squish :public@ :request@
    {~:request~} {} same
    {~:public~} {~:request~}
    {drop no}
    {:name@ :public@
     { ~:public~ } { ~:name~ } has
     {~:name~} {unknown export} drop? nip!} if
 endframe} 'exports' ><

{A declarative module presents a literal export list and a delayed
 implementation. Discovery only captures the quotation. A selected
 call receives its own action and frame.} //
{module.implementation@ 1 module.declared@ exports
 {{~module.implementation~} call} when} 'module' ><

{Check each token before it can enter a script. Paths also allow a slash.
 The private declaration checks reserved names and active spellings.} //
{module.letters n~ :letter [l]
 {~module.alphabet~} {~:letter~} has
 {invalid module name} module.error@! //} module.letter$

{2 frame module.alphabet@ :name@ {~:name~} {} same
    {invalid module name} module.error@? //
    {~:name~} module.letters {} /l  module.letters :length #l
    :length~ module.letter &&&
 endframe} 'module.check' ><

{ {~module.error~} {} differ <-?
 module.names n~ :word [l]
 {~:word~} {~module.symbols~} module.check
 { ~module.seen~ } { ~:word~ } has
 {duplicate module name} module.error@? //
 {~module.seen~ ~:word~} module.seen@} module.name$

{1 frame {} module.seen@ :names@ {~:names~} {} same
    {empty module list} module.error@? //
    {~:names~} module.names /l  module.names :count #l  :count~ module.name &&&
 endframe} 'module.list' ><

{ {~module.error~} {} differ <-?
 module.names n~ :word [l]
 { ~module.public~ } { ~:word~ } has
 {unknown export} module.error@! //
 {~:word~} quote
 module.declared~ 1 eq
   {{ } cat {~module.implementation~} quote cat { call} cat}
   {{ ~module.path~..} cat} if
 quote { ~:word~$} cat module.bindings l} module.bind$

{1 frame module.path@ 0 module.declared@ {} module.implementation@
    {} {~module.path~..} call squish dup module.list
    {~module.error~} {} same {yes} {drop {~module.error~} no} if
 endframe} 'module.open' ><

{3 frame :body@ squish :selection@ module.public@
    {~:selection~} module.list
    module.bindings l-  module.names :count #l  :count~ module.bind &&&
    module.bindings :definitions l/
    {~module.error~} {} same
    {⟨~:selection~⟩private 0 frame ~:definitions~ endframe ~:body~} {~module.error~} drop? nip!
 endframe} 'module.select' ><

{1 frame :path@
    {} module.error@
    {abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-.} module.symbols@
    {~:path~} {~module.symbols~/} module.check
    {~module.error~} {} same
    {~:path~} {module.open} {drop {~module.error~} no} if
 endframe} 'module.file' ><

{3 frame :body@ :selection@ :path@
    {~:path~} module.file
    {~:selection~} {~:body~} {module.select} {drop drop no} if
    0 frame {} module.implementation@ endframe
 endframe} 'module.link' ><

{module.link call?} 'using' ><
endframe
