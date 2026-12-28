{Compile numeric Slang statements. Read one typed token ahead. Neither
 script text nor token dispatch is present in the resulting executable.
 rbp holds scalar slots, initialized bits and lengths. Each list owns
 524288 signed words in a demand-paged mapping rooted at r12.} //
{unsupported numeric loop near token} diagnostic@
{ {~diagnostic~ ~position~ (~kind~)} > 2 <-- } reject$
{ 4 immediate byte_le reject.! // {~immediate~} } 'dword' ><
{A line consumed by a split or tag test never occupies a scalar slot.
 Check both use orders, including aliases in another script.} //
{ :role@ :id@
  {~roles~} {~:id~} absent ?) :previous@
  {~:previous~} absent = {~roles~ ~:id~ ~:role~} roles@? <-? //
  {~:previous~} {~:role~} = reject.! // } recordrole$
{ argument~ {scalar} recordrole.
  argument~ 4 * =~ dword address@
  argument~ 65536 + =~ dword initialized@ } slot$
{Only recognized command spellings become tokens. A script cannot
 enter the call table until its entire body has been compiled.} //
{ {// 1 <_ 1 > 1 <-- 1 + 1 - 1 * 1 % 1 << 1 <<= 1 >> 1 >>= 1 == 1 l 1 [l] 1 l= 1 /l 1 #l 1 = 1 l- 1}
  {~argument~} 0 ?) 1 == reject.! //
  {~argument~} kind@ 0 argument# } command$
{A callee can both replace a list and use r9d for its own loop.} //
{ -2 bound.list# } forgetbound$
{ forgetbound. {~scripts~} {~argument~} 0 ?) 1 == reject.! //
  {~bounds~} {~argument~} none ?) preload@
  {A conditional call skips five bytes plus an optional seven-byte load.} //
  {0c} skip.call@ {~preload~} none = {05} skip.call@? {} preload@? // } callable$
{ callable. {~skip.call~} {0c} = {~preload~} emit? //
  {body~argument~} invoke advance. } callbody$
{A completed statement returns true so its caller can return using <-?.} //
{ position~ total.tokens~ == {done} kind@? <-? //
  token <_ position; {~token~} fields /l
  fields 0 kind [l] fields 1 argument [l]
  {~kind~} command = command.? //
  0 0 == } advance$
{ expected@ {~expected~} {~kind~} = reject.! // } 'expect' ><
{Slots are never unset. A checked read or unconditional store dominates
 later reads in this body. A failed indexed read can preserve an empty
 slot, so only the subsequent successful read establishes that fact.} //
{ {~known~ ~argument~ 1} known@ } remember$
{ {80bd~initialized~00} emit {bad} equal remember. } checkslot$
{ {~kind~} loaded = advance.? <-? //
  {~kind~} literal = literal.? <-? //
  {load} expect slot.
  {~known~} {~argument~} 0 ?) 0 == checkslot.? //
  {8b85~address~} emit advance. } operand$
{ argument~ dword bits@ {b8~bits~} emit advance. } literal$
{ {~slots~} {~argument~} {~storage~} ?) {~storage~} = reject.! //
  {~slots~ ~argument~ ~storage~} slots@ slot. } destination$
{ {8985~address~c685~initialized~01} emit } save$
{A store leaves its value in eax. Reuse it only for an immediate
 read of the same scalar, before any other instruction can run.} //
{ {~kind~} load != <-? //
  argument~ saved~ == {loaded} kind@? // 0 0 == } reuse$
{ {store} expect {numeric} storage@ destination. save. remember.
  argument~ saved# advance. reuse. } storevalue$
{ {numeric} storage@ destination.
  {ff85~address~} emit overflow. {c685~initialized~01} emit remember. advance. } increment$
{ {0f80} emit {bad} rel } overflow$

{The second operand goes in ecx. The first survives in r8d.} //
{ {4189c0} emit operand. {89c14489c0} emit } pair$
{ {85c9} emit {bad} nonpositive
  {99f7f98d040a85d20f49c2} emit } remainder$
{ {+ 01c8 - 29c8 * 0fafc1} {~kind~} none ?) instruction@
  {~kind~} {%} = remainder.? //
  {~instruction~} none != {~instruction~} emit? overflow.? //
  advance. {result} expect advance. storevalue. } calculate$

{ current~ 0 == reject.? // } returning$
{Compare eax with ecx. Skip a call or return on the inverse predicate.} //
{ {== 75 << 7d >> 7e <<= 7f >>= 7c} {~kind~} none ?) inverse@
  {== 74 << 7c >> 7f <<= 7e >>= 7d} {~kind~} none ?) direct@
  {~inverse~} none = reject.? //
  advance. {yes 1 no 1} {~kind~} 0 ?) 1 == reject.! //
  {~kind~} no = {~direct~} inverse@? //
  argument~ 0 == returning.? //
  argument~ 0 >> callable.? //
  argument~ 0 == {39c8~inverse~01c3} emit? //
  argument~ 0 >> {39c8~inverse~~skip.call~~preload~} emit? {body~argument~} invoke? //
  advance. {//} expect advance. } compare$
{Two integers on one line. Keep the second in r8d across decimal
 conversion. Each signed value needs up to eleven characters.} //
{ {488d95e0ff5f004939d5} emit {bad} above
  {4189c885c0} emit {first.negative~position~} negative
  {number} invoke {second~position~} jump
  {first.negative~position~} mark
  {6641c745000a2041c645022d4983c503f7d8} emit {digits} invoke
  {second~position~} mark
  {41c645002049ffc54489c085c0} emit {0f89} emit {positive~position~} rel
  {41c645002d49ffc5f7d8} emit
  {positive~position~} mark {digits} invoke advance. 0 0 == } printpair$
{Allocate list indices in order of first use.} //
{ list.count~ 32 == reject.? //
  list.count~ list.id#
  {~lists~ ~argument~ ~list.id~} lists@ list.count; } allocate$
{ {name} expect argument~ {scalar} recordrole.
  {~lists~} {~argument~} -1 ?) list.id#
  list.id~ 0 << allocate.? //
  list.id~ 4 * =~ 81920 + =~ dword length.slot@
  list.id~ 2097152 * =~ dword base@
} locate$
{ locate. advance. } array$
{Track one length per body. A negative candidate is either still open
 (-1) or unavailable (-2). A write to an existing cell keeps the length.
 A resize before choosing a candidate conservatively closes the search.} //
{ bound.list~ -1 == forgetbound.? //
  bound.list~ list.id~ == forgetbound.? // } resize$
{ resize. {c785~length.slot~00000000} emit advance. } clearlist$
{ resize. {8b85~length.slot~3d00000800} emit {bad} atleast
  {45898484~base~ff85~length.slot~} emit advance. } append$
{Signed indices count back from the end. Out-of-bounds access
 preserves the previous value, as in [l] and l=.} //
{ list.id~ bound.list# {~length.slot~} bound.slot@ } choosebound$
{ pieces site #l site~ bound.sites l
  {~kind~} name = 1 bound.read#? //
  {~kind~} {l=} = 1 bound.write#? // } rememberindex$
{ operand.
  bound.list~ -1 == choosebound.? //
  bound.list~ list.id~ == rememberindex.? //
  {8b8d~length.slot~85c0790201c839c8} emit } index$
{ {4189c0} emit array.
  {~kind~} {l} = append.? <-? //
  index. {l=} expect {730845898484~base~} emit advance. } writelist$
{A successful read forwards eax to its immediate consumer. On a miss
 the old slot is still live. Check and reload it only on that path.} //
{ {read.miss~position~} atleast
  {418b8484~base~} emit save. {read.done~position~} jump
  {read.miss~position~} mark
  {~known~} {~argument~} 0 ?) 0 == checkslot.? //
  {8b85~address~} emit
  {read.done~position~} mark 0 0 == } forwardread$
{ index. {name} expect {memory} storage@ destination.
  argument~ saved# advance. {[l]} expect advance. reuse.
  {~kind~} loaded = forwardread.? <-? //
  {7315418b8484~base~} emit save. 0 0 == } readlist$
{ argument~ pending~ == reject.! //
  pending~ {line} recordrole.
  inputline. } consumeline$
{ advance.
  {~kind~} interpolate = consumeline.? <-? //
  {~argument~} :next@ {~pending~} argument@
  {memory} storage@ destination.
  {signed} invoke {newline} invoke save. remember.
  {~:next~} argument@ 0 0 == } readinput$
{ {~argument~} pending@ advance.
  {~kind~} {<_} = readinput.? <-? //
  {~kind~} following@ {~argument~} lookahead@ {name} kind@ {~pending~} argument@
  locate. {~following~} kind@ {~lookahead~} argument@
  {~kind~} {l-} = clearlist.? <-? //
  {~kind~} name = listlength.? <-? //
  readlist. } named$

{Read an entire signed row into a reusable list. r8d counts cells.
 The first byte after a separator can also be the end of the row.
 getbyte preserves the count even across a read syscall.} //
{A single digit and a space can be consumed together if both
 bytes are buffered. Leave the cursor untouched on any mismatch,
 including a digit immediately before refill or the final newline.} //
{ {498d47014c39f0} emit {slow~position~} atleast  {r15+1 at or beyond r14} //
  {410fb60783e83083f809} emit {slow~position~} above
  {41807f0120} emit {slow~position~} unequal
  {4181f800000800} emit {bad} atleast
  {4983c702} emit                                {advance over the pair} //
  {43898484~base~41ffc0} emit
  {cell~position~} jump
  {slow~position~} mark } shortcell$
{ array. resize. {/l} expect
  {4531c0} emit                            {xor r8d,r8d} //
  {cell~position~} mark shortcell.
  {getbyte} invoke {80fa0a} emit {endrow~position~} equal
  {4181f800000800} emit {bad} atleast     {524288 cells} //
  {signed.first} invoke
  {43898484~base~41ffc0} emit             {store eax then increment r8d} //
  {80fa20} emit {cell~position~} equal
  {newline} invoke
  {endrow~position~} mark
  {448985~length.slot~} emit advance. } readrow$
{ {numeric} storage@ destination.
  {8b85~length.slot~} emit save.
  advance. {#l} expect advance. } listlength$

{Exact line tests consume the remaining bytes after a mismatch. Both
 branches join the normal conditional call and return machinery.} //
{ {~argument~} n~ 1 octet byte_slice reject.! //
  {getbyte} invoke {80fa~octet~} emit {miss~position~} unequal } testbyte$
{ {~argument~} width byte_len reject.! // width~ testbyte &&&
  {getbyte} invoke {80fa0a} emit {miss~position~} unequal
  {b801000000} emit {tested~position~} jump
  {discard~position~} mark {getbyte} invoke
  {miss~position~} mark {80fa0a} emit {discard~position~} unequal
  {31c0} emit
  {tested~position~} mark {b901000000} emit
  advance. {=} expect {==} kind@ compare. } testline$
{ advance. {~kind~} text = testline.? <-? //
  readrow. } inputline$
{ {~argument~} n~ 1 octet byte_slice reject.! //
  {41c64500~octet~49ffc5} emit } putbyte$
{ {0a20~argument~} argument@
  {~argument~} width byte_len reject.! //
  {488d9570ff5f004939d5} emit {bad} above
  width~ putbyte &&& advance. {>} expect advance. } printtext$

{Constant runs use the ordinary list append syntax. After pair,
 r8d and ecx still contain the first two values. Reserve the whole
 range before the first write. The remaining stores use immediates.} //
{ {~kind~} literal != <-? //
  argument~ extras l advance. literals.. } literals$
{ n~ 4 * =~ list.start~ + =~ 8 + =~ dword offset@
  extras n~ extra [l] extra~ dword bits@
  {41c78484~offset~~bits~} emit } putextra$
{ constant.pair~ 1 == reject.! //
  extras l- literals. array. {l} expect resize.
  extras extra.count #l extra.count~ 2 + =~ run.length#
  524288 run.length~ - =~ dword limit@
  list.id~ 2097152 * =~ list.start# list.start~ 4 + =~ dword second@
  {8b85~length.slot~3d~limit~} emit {bad} above
  {45898484~base~41898c84~second~} emit
  extra.count~ putextra &&&
  run.length~ dword amount@ {8185~length.slot~~amount~} emit
  advance. } batch$
{ {~kind~} literal != 0 constant.pair#? //
  pair.
  {~kind~} {>} = printpair.? <-? //
  {name 1 literal 1} {~kind~} 0 ?) 1 == batch.? <-? //
  {+ 1 - 1 * 1 % 1} {~kind~} 0 ?) 1 == calculate.? <-? //
  compare. } binary$

{Each number needs at most 13 bytes including the line prefix and sign.} //
{ {488d95f0ff5f004939d5} emit {bad} above
  {85c0} emit {negative~position~} negative {number} invoke
  {printed~position~} jump
  {negative~position~} mark
  {6641c745000a2041c645022d4983c503f7d8} emit {digits} invoke
  {printed~position~} mark advance. } printnumber$
{ 0 constant.pair# {~kind~} literal = 1 constant.pair#? //
  operand.
  {~kind~} store = storevalue.? <-? //
  {~kind~} name = writelist.? <-? //
  {~kind~} {>} = printnumber.? <-? //
  {~kind~} {<--} = {89c3} emit? {publish.status} jump? advance.? <-? //
  binary. } expression$
{ {~scripts~} {~argument~} 0 ?) 1 == reject.? //
  {skip~argument~} jump {body~argument~} mark
  -1 bound.list# 0 bound.read# 0 bound.write# bound.sites l-
  {} known@ {~argument~} current@ advance. } beginbody$
{ forgetbound. {c3} emit {skip~current~} mark
  {~scripts~ ~current~ 1} scripts@ 0 current# {} known@ advance. } endbody$
{The original index check occupies fourteen bytes. A near jns keeps
 the replacement the same width, so all existing relocations stand.
 test eax,eax / jns positive / add eax,r9d / positive: cmp eax,r9d} //
{ bound.sites n~ site [l] {85c00f89030000004401c84439c8} pieces site~ l= } bindindex$
{Limit the preload to read-modify-write loops. Moving a length
 out of short read-only comparisons slowed complete refinement.} //
{ bound.read~ 0 == <-? //
  bound.write~ 0 == <-? //
  bound.sites count #l count~ bindindex &&&
  {All calls follow the definition. Load r9d at each call site and
   keep the self tail a direct jump to the first instruction.} //
  {~bounds~ ~current~ 448b8d~bound.slot~} bounds@ } hoistbound$
{ argument~ current~ == reject.! //
  {body~current~} jump
  bound.list~ 0 >>= hoistbound.? //
  advance. {end} expect 0 0 == } selftail$
{ {~kind~} text = printtext.? <-? //
  {~kind~} begin = beginbody.? <-? //
  {~kind~} end = endbody.? <-? //
  {~kind~} call = callbody.? <-? //
  {~kind~} tail = selftail.? <-? //
  {~kind~} inc = increment.? <-? //
  {~kind~} name = named.? <-? //
  expression. } statement$
{ {~kind~} done = <-? //
  statement. compile.. } compile$

{mmap 32 lists of two MiB each.} //
{b80900000031ffbe00000004ba0300000041ba2200000049c7c0ffffffff4531c90f054885c0} emit
{ioerror} negative {4989c4} emit
{} roles@ {} scripts@ {} bounds@ 0 current# forgetbound.
{} known@ {} slots@ {} lists@ 0 list.count# 0 position#
total.tokens <_ advance. compile.
{31db} emit  {Normal exit uses status zero even with no output.} //
{publish.status} mark
  {488db5000030004c89ea4829f2} emit  {stdout buffer and byte count} //
  {flush} nonzero
  {89df} emit {exit} jump
