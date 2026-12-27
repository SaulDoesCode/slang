{Compile numeric Slang statements. Read one typed token ahead. Neither
 script text nor token dispatch is present in the resulting executable.
 rbp holds scalar slots, initialized bits and lengths. Each list owns
 524288 signed words in a demand-paged mapping rooted at r12.} //
{unsupported numeric loop near token} diagnostic@
{ {~diagnostic~ ~position~ (~kind~)} > 2 <-- } reject$
{ 4 immediate byte_le reject.! // {~immediate~} } 'dword' ><
{ argument~ 4 * =~ dword address@
  argument~ 65536 + =~ dword initialized@ } slot$
{A completed statement returns true so its caller can return using <-?.} //
{ position~ total.tokens~ == {done} kind@? <-? //
  token <_ position; {~token~} fields /l
  fields 0 kind [l] fields 1 argument [l] 0 0 == } advance$
{ expected@ {~expected~} {~kind~} = reject.! // } 'expect' ><
{ {~kind~} literal = literal.? <-? //
  {load} expect slot.
  {80bd~initialized~00} emit {bad} equal
  {8b85~address~} emit advance. } operand$
{ argument~ dword bits@ {b8~bits~} emit advance. } literal$
{ {~slots~} {~argument~} {~storage~} ?) {~storage~} = reject.! //
  {~slots~ ~argument~ ~storage~} slots@ slot. } destination$
{ {8985~address~c685~initialized~01} emit } save$
{ {store} expect {numeric} storage@ destination. save. advance. } storevalue$
{ {numeric} storage@ destination.
  {ff85~address~} emit overflow. {c685~initialized~01} emit advance. } increment$
{ {0f80} emit {bad} rel } overflow$

{The second operand goes in ecx. The first survives in r8d.} //
{ {4189c0} emit operand. {89c14489c0} emit } pair$
{ {85c9} emit {bad} nonpositive
  {99f7f98d040a85d20f49c2} emit } remainder$
{ {+ 01c8 - 29c8 * 0fafc1} {~kind~} none ?) instruction@
  {~kind~} {%} = remainder.? //
  {~instruction~} none != {~instruction~} emit? overflow.? //
  advance. {result} expect advance. storevalue. } calculate$

{Compare eax with ecx. Skip a call or return on the inverse predicate.} //
{ {== 75 << 7d >> 7e <<= 7f >>= 7c} {~kind~} none ?) inverse@
  {== 74 << 7c >> 7f <<= 7e >>= 7d} {~kind~} none ?) direct@
  {~inverse~} none = reject.? //
  advance. {yes 1 no 1} {~kind~} 0 ?) 1 == reject.! //
  {~kind~} no = {~direct~} inverse@? //
  argument~ 0 == {39c8~inverse~01c3} emit? //
  argument~ 0 >> {39c8~inverse~05} emit? {body~argument~} invoke? //
  advance. {//} expect advance. } compare$
{ pair.
  {+ 1 - 1 * 1 % 1} {~kind~} 0 ?) 1 == calculate.? <-? //
  compare. } binary$

{Allocate list indices in order of first use.} //
{ list.count~ 32 == reject.? //
  list.count~ list.id#
  {~lists~ ~argument~ ~list.id~} lists@ list.count; } allocate$
{ {name} expect {~lists~} {~argument~} -1 ?) list.id#
  list.id~ 0 << allocate.? //
  list.id~ 4 * =~ 81920 + =~ dword length.slot@
  list.id~ 2097152 * =~ dword base@
} locate$
{ locate. advance. } array$
{ {c785~length.slot~00000000} emit advance. } clearlist$
{ {8b85~length.slot~3d00000800} emit {bad} atleast
  {45898484~base~ff85~length.slot~} emit advance. } append$
{Signed indices count back from the end. Out-of-bounds access
 preserves the previous value, as in [l] and l=.} //
{ operand. {8b8d~length.slot~85c0790201c839c8} emit } index$
{ {4189c0} emit array.
  {~kind~} {l} = append.? <-? //
  index. {l=} expect {730845898484~base~} emit advance. } writelist$
{ index. {name} expect {memory} storage@ destination.
  {7315418b8484~base~} emit save.
  advance. {[l]} expect advance. } readlist$
{ {memory} storage@ destination.
  {signed} invoke {newline} invoke save. advance. } readinput$
{ {~argument~} pending@ advance.
  {~kind~} {<_} = {~pending~} argument@? readinput.? <-? //
  {~kind~} following@ {~argument~} lookahead@ {name} kind@ {~pending~} argument@
  locate. {~following~} kind@ {~lookahead~} argument@
  {~kind~} {l-} = clearlist.? <-? //
  readlist. } named$

{Each number needs at most 13 bytes including the line prefix and sign.} //
{ {488d95f0ff5f004939d5} emit {bad} above
  {85c0} emit {negative~position~} negative {number} invoke
  {printed~position~} jump
  {negative~position~} mark
  {6641c745000a2041c645022d4983c503f7d8} emit {digits} invoke
  {printed~position~} mark advance. } printnumber$
{ operand.
  {~kind~} store = storevalue.? <-? //
  {~kind~} name = writelist.? <-? //
  {~kind~} {>} = printnumber.? <-? //
  {~kind~} {<--} = {89c3} emit? {publish.status} jump? advance.? <-? //
  binary. } expression$
{ {skip~argument~} jump {body~argument~} mark
  {~argument~} current@ advance. } beginbody$
{ {c3} emit {skip~current~} mark advance. } endbody$
{ {~kind~} begin = beginbody.? <-? //
  {~kind~} end = endbody.? <-? //
  {~kind~} call = {body~argument~} invoke? advance.? <-? //
  {~kind~} tail = {body~argument~} jump? advance.? <-? //
  {~kind~} inc = increment.? <-? //
  {~kind~} name = named.? <-? //
  expression. } statement$
{ {~kind~} done = <-? //
  statement. compile.. } compile$

{mmap 32 lists of two MiB each.} //
{b80900000031ffbe00000004ba0300000041ba2200000049c7c0ffffffff4531c90f054885c0} emit
{ioerror} negative {4989c4} emit
{} slots@ {} lists@ 0 list.count# 0 position#
total.tokens <_ advance. compile.
{publish} jump
{publish.status} mark
  {488db5000030004c89ea4829f2} emit  {stdout buffer and byte count} //
  {flush} nonzero
  {89df} emit {exit} jump
