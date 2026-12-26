{Freestanding Linux x86-64 sparse planner for walk.s. Emit one block
 for the existing ELF linker. The only external operations are mmap,
 read, write and exit. Each branch reserves a signed rel32 field.
 The second pass resolves its target from the end of that field.} //
{} labels@ 0 pc#
{ name@ {~labels~ ~name~ ~pc~} labels@ } 'mark' ><
{ 1 \( raw@ {~raw~} chars #s chars~ 2 / =~ pc~ + =~ pc#
  {~raw~} pieces l \) } 'emit' ><
{ name@ pc~ 4 + =~ pc#
  pieces size #l size~ sites l pc~ ends l {~name~} refs l {00000000} pieces l } 'rel' ><
{ refs n~ name [l] sites n~ site [l] ends n~ end [l]
  {~labels~} {~name~} -1 ?) dest#
  dest~ 0 << 1 <--? //
  dest~ end~ - =~ 4294967296 % =~ 4 offset byte_le 1 <--! //
  {~offset~} pieces site~ l= } patch$
{ {0f88} emit rel } 'negative' ><
{ {0f85} emit rel } 'nonzero' ><
{ {0f85} emit rel } 'unequal' ><
{ {0f84} emit rel } 'equal' ><
{ {0f84} emit rel } 'zero' ><
{ {0f82} emit rel } 'below' ><
{ {0f87} emit rel } 'above' ><
{ {0f83} emit rel } 'atleast' ><
{ {0f86} emit rel } 'atmost' ><
{ {e9} emit rel } 'jump' ><
{ {e8} emit rel } 'invoke' ><
{ {0f8e} emit rel } 'nonpositive' ><

{Private anonymous mapping, zero initialized. Offsets in hex.
 0 presence, 400 classes, 1000 parents, 21000 heads, 41000 siblings,
 61000 queue, 81000 words. Each state array has 32768 dwords.
 100000 dense table of at most 524288 dwords. At 300000 reserve
 3 MiB for 5 bytes per cell, up to 7 per state and 257 class/width
 lines. The last 4 KiB at 600000 hold the current input chunk.} //
{rbp arena, r15 next byte, r14 end, r13 output, ebx states, r12d width.} //
  {b809000000} emit        {mov eax,9} //
  {31ff} emit              {xor edi,edi} //
  {be00106000} emit        {mov esi,0x601000} //
  {ba03000000} emit        {mov edx,3} //
  {41ba22000000} emit      {mov r10d,34} //
  {49c7c0ffffffff} emit    {mov r8,-1} //
  {4531c9} emit            {xor r9d,r9d} //
  {0f05} emit              {syscall} //
  {4885c0} emit            {test rax,rax} //
  {ioerror} negative
  {4889c5} emit            {mov rbp,rax} //
  {4c8dad00003000} emit    {lea r13,[rbp+0x300000]} //
  {4531ff} emit            {xor r15d,r15d} //
  {4531f6} emit            {xor r14d,r14d} //

{Reserve column zero only if some byte is absent.} //
  {4531c0} emit            {xor r8d,r8d} //
  {4531e4} emit            {xor r12d,r12d} //
{alphabet} mark
  {bit} invoke
  {4289448500} emit        {mov [rbp+r8*4],eax} //
  {85c0} emit              {test eax,eax} //
  {present} nonzero
  {41bc01000000} emit      {mov r12d,1} //
{present} mark
  {41ffc0} emit            {inc r8d} //
  {4181f800010000} emit    {cmp r8d,256} //
  {classified} equal
  {space} invoke
  {alphabet} jump
{classified} mark
  {newline} invoke
  {4531c0} emit            {xor r8d,r8d} //
{classify} mark
  {428b448500} emit        {mov eax,[rbp+r8*4]} //
  {85c0} emit              {test eax,eax} //
  {absent} zero
  {4489e0} emit            {mov eax,r12d} //
  {41ffc4} emit            {inc r12d} //
{absent} mark
  {4289848500040000} emit  {mov [rbp+r8*4+0x400],eax} //
  {number} invoke
  {41ffc0} emit            {inc r8d} //
  {4181f800010000} emit    {cmp r8d,256} //
  {classify} below
  {4489e0} emit            {mov eax,r12d} //
  {number} invoke

{Parents may follow their children. Store all links before checking them.} //
  {31db} emit              {xor ebx,ebx} //
{links} mark
  {integer} invoke
  {81fb00800000} emit      {cmp ebx,32768} //
  {bad} atleast
  {89849d00100000} emit    {mov [rbp+rbx*4+0x1000],eax} //
  {ffc3} emit              {inc ebx} //
  {80fa20} emit            {cmp dl,32} //
  {links} equal
  {newline} invoke
  {83bd0010000000} emit    {cmp DWORD PTR [rbp+0x1000],0} //
  {bad} unequal
  {4489e0} emit            {mov eax,r12d} //
  {0fafc3} emit            {imul eax,ebx} //
  {3d00000800} emit        {cmp eax,524288} //
  {bad} above
  {41b801000000} emit      {mov r8d,1} //
{link} mark
  {4139d8} emit            {cmp r8d,ebx} //
  {visitstart} atleast
  {428b848500100000} emit  {mov eax,[rbp+r8*4+0x1000]} //
  {39d8} emit              {cmp eax,ebx} //
  {bad} atleast
  {8b8c8500100200} emit    {mov ecx,[rbp+rax*4+0x21000]} //
  {42898c8500100400} emit  {mov [rbp+r8*4+0x41000],ecx} //
  {4489848500100200} emit  {mov [rbp+rax*4+0x21000],r8d} //
  {41ffc0} emit            {inc r8d} //
  {link} jump

{Root is queued at zero. Reverse sibling order matches walk.s.} //
{An exhausted queue before all states are visited means a cycle.} //
{visitstart} mark
  {4531c0} emit            {xor r8d,r8d} //
  {41b901000000} emit      {mov r9d,1} //
{visit} mark
  {4539c8} emit            {cmp r8d,r9d} //
  {bad} atleast
  {428b848500100600} emit  {mov eax,[rbp+r8*4+0x61000]} //
  {number} invoke
  {428b848500100600} emit  {mov eax,[rbp+r8*4+0x61000]} //
  {8b848500100200} emit    {mov eax,[rbp+rax*4+0x21000]} //
{child} mark
  {85c0} emit              {test eax,eax} //
  {visited} zero
  {4289848d00100600} emit  {mov [rbp+r9*4+0x61000],eax} //
  {41ffc1} emit            {inc r9d} //
  {8b848500100400} emit    {mov eax,[rbp+rax*4+0x41000]} //
  {child} jump
{visited} mark
  {41ffc0} emit            {inc r8d} //
  {4139d8} emit            {cmp r8d,ebx} //
  {visit} below

{Bit 16 distinguishes explicit transitions to zero from missing cells.} //
{Bit 15 carries the stop flag. Only the low two bytes reach the output.} //
  {4531c0} emit            {xor r8d,r8d} //
{flags} mark
  {bit} invoke
  {c1e00f} emit            {shl eax,15} //
  {0d00000100} emit        {or eax,65536} //
  {4409c0} emit            {or eax,r8d} //
  {4289848500100800} emit  {mov [rbp+r8*4+0x81000],eax} //
  {41ffc0} emit            {inc r8d} //
  {4139d8} emit            {cmp r8d,ebx} //
  {rows} equal
  {space} invoke
  {flags} jump

{Each state owns its degree. Consume the sparse pairs directly, even} //
{across buffer boundaries. A first write wins, like reverse overwrite.} //
{rows} mark
  {newline} invoke
  {4531c0} emit            {xor r8d,r8d} //
{row} mark
  {integer} invoke
  {3d00010000} emit        {cmp eax,256} //
  {bad} above
  {4189c1} emit            {mov r9d,eax} //
{edge} mark
  {4585c9} emit            {test r9d,r9d} //
  {rowdone} zero
  {space} invoke
  {integer} invoke
  {3d00010000} emit        {cmp eax,256} //
  {bad} atleast
  {837c850000} emit        {cmp DWORD PTR [rbp+rax*4],0} //
  {bad} equal
  {4589c2} emit            {mov r10d,r8d} //
  {450fafd4} emit          {imul r10d,r12d} //
  {4403948500040000} emit  {add r10d,[rbp+rax*4+0x400]} //
  {space} invoke
  {integer} invoke
  {39d8} emit              {cmp eax,ebx} //
  {bad} atleast
  {4283bc950000100000} emit  {cmp DWORD PTR [rbp+r10*4+0x100000],0} //
  {duplicate} unequal
  {8b848500100800} emit    {mov eax,[rbp+rax*4+0x81000]} //
  {4289849500001000} emit  {mov [rbp+r10*4+0x100000],eax} //
{duplicate} mark
  {41ffc9} emit            {dec r9d} //
  {edge} jump
{rowdone} mark
  {newline} invoke
  {41ffc0} emit            {inc r8d} //
  {4139d8} emit            {cmp r8d,ebx} //
  {row} below

{Resolve missing cells in queue order. Root defaults to its own word.} //
  {4531c0} emit            {xor r8d,r8d} //
{inherit} mark
  {428b848500100600} emit  {mov eax,[rbp+r8*4+0x61000]} //
  {8b948500100000} emit    {mov edx,[rbp+rax*4+0x1000]} //
  {410fafd4} emit          {imul edx,r12d} //
  {410fafc4} emit          {imul eax,r12d} //
  {488db49500001000} emit  {lea rsi,[rbp+rdx*4+0x100000]} //
  {488dbc8500001000} emit  {lea rdi,[rbp+rax*4+0x100000]} //
  {4489e1} emit            {mov ecx,r12d} //
{column} mark
  {833f00} emit            {cmp DWORD PTR [rdi],0} //
  {advance} unequal
  {8b8500100800} emit      {mov eax,[rbp+0x81000]} //
  {4585c0} emit            {test r8d,r8d} //
  {install} zero
  {8b06} emit              {mov eax,[rsi]} //
{install} mark
  {8907} emit              {mov [rdi],eax} //
{advance} mark
  {4883c704} emit          {add rdi,4} //
  {4883c604} emit          {add rsi,4} //
  {ffc9} emit              {dec ecx} //
  {column} nonzero
  {41ffc0} emit            {inc r8d} //
  {4139d8} emit            {cmp r8d,ebx} //
  {inherit} below

{Emit dense rows in state order, one space between four-digit cells.} //
  {488db500001000} emit    {lea rsi,[rbp+0x100000]} //
  {4531c0} emit            {xor r8d,r8d} //
{emitrow} mark
  {41c645000a} emit        {mov BYTE PTR [r13],10} //
  {49ffc5} emit            {inc r13} //
  {4589e1} emit            {mov r9d,r12d} //
{emitcell} mark
  {41c6450020} emit        {mov BYTE PTR [r13],32} //
  {49ffc5} emit            {inc r13} //
  {0fb606} emit            {movzx eax,BYTE PTR [rsi]} //
  {octet} invoke
  {0fb64601} emit          {movzx eax,BYTE PTR [rsi+1]} //
  {octet} invoke
  {4883c604} emit          {add rsi,4} //
  {41ffc9} emit            {dec r9d} //
  {emitcell} nonzero
  {41ffc0} emit            {inc r8d} //
  {4139d8} emit            {cmp r8d,ebx} //
  {emitrow} below
  {488db500003000} emit    {lea rsi,[rbp+0x300000]} //
  {4c89ea} emit            {mov rdx,r13} //
  {4829f2} emit            {sub rdx,rsi} //
  {31db} emit              {xor ebx,ebx} //
  {flush} jump

{Stream unsigned decimal tokens delimited by one space or LF.} //
{Guard the multiply before it can wrap. Preserve r8, r9 and r10.} //
{bit} mark
  {integer} invoke
  {83f801} emit            {cmp eax,1} //
  {bad} above
  {c3} emit                {ret} //
{integer} mark
  {31c9} emit              {xor ecx,ecx} //
  {getbyte} invoke
  {80fa30} emit            {cmp dl,48} //
  {bad} below
  {80fa39} emit            {cmp dl,57} //
  {bad} above
{digit} mark
  {81f9cc0c0000} emit      {cmp ecx,3276} //
  {bad} above
  {6bc90a} emit            {imul ecx,ecx,10} //
  {8d4c11d0} emit          {lea ecx,[rcx+rdx-48]} //
  {getbyte} invoke
  {80fa30} emit            {cmp dl,48} //
  {parsed} below
  {80fa39} emit            {cmp dl,57} //
  {digit} atmost
{parsed} mark
  {89c8} emit              {mov eax,ecx} //
  {c3} emit                {ret} //
{getbyte} mark
  {4d39f7} emit            {cmp r15,r14} //
  {ready} below
  {51} emit                {push rcx} //
{refill} mark
  {31c0} emit              {xor eax,eax} //
  {31ff} emit              {xor edi,edi} //
  {488db500006000} emit    {lea rsi,[rbp+0x600000]} //
  {ba00100000} emit        {mov edx,4096} //
  {0f05} emit              {syscall} //
  {4883f8fc} emit          {cmp rax,-4} //
  {refill} equal
  {4885c0} emit            {test rax,rax} //
  {ioerror} negative
  {eof} zero
  {4989f7} emit            {mov r15,rsi} //
  {4c8d3406} emit          {lea r14,[rsi+rax]} //
  {59} emit                {pop rcx} //
{ready} mark
  {410fb617} emit          {movzx edx,BYTE PTR [r15]} //
  {49ffc7} emit            {inc r15} //
  {c3} emit                {ret} //
{EOF terminates a final decimal just like LF. At the start of a
 required integer it fails the first-digit check.} //
{eof} mark
  {59ba0a000000c3} emit    {pop rcx, mov edx,10, ret} //
{space} mark
  {80fa20} emit            {cmp dl,32} //
  {bad} unequal
  {c3} emit                {ret} //
{newline} mark
  {80fa0a} emit            {cmp dl,10} //
  {bad} unequal
  {c3} emit                {ret} //

{Print class numbers, width and queue entries in Slang line format.} //
{number} mark
  {6641c745000a20} emit    {mov WORD PTR [r13],0x200a} //
  {4983c502} emit          {add r13,2} //
  {bf0a000000} emit        {mov edi,10} //
  {31c9} emit              {xor ecx,ecx} //
{divide} mark
  {31d2} emit              {xor edx,edx} //
  {f7f7} emit              {div edi} //
  {80c230} emit            {add dl,48} //
  {52} emit                {push rdx} //
  {ffc1} emit              {inc ecx} //
  {85c0} emit              {test eax,eax} //
  {divide} nonzero
{decimal} mark
  {5a} emit                {pop rdx} //
  {41885500} emit          {mov [r13],dl} //
  {49ffc5} emit            {inc r13} //
  {ffc9} emit              {dec ecx} //
  {decimal} nonzero
  {c3} emit                {ret} //
{octet} mark
  {89c2} emit              {mov edx,eax} //
  {c1e804} emit            {shr eax,4} //
  {nibble} invoke
  {89d0} emit              {mov eax,edx} //
  {83e00f} emit            {and eax,15} //
{nibble} mark
  {3c0a} emit              {cmp al,10} //
  {small} below
  {0427} emit              {add al,39} //
{small} mark
  {0430} emit              {add al,48} //
  {41884500} emit          {mov [r13],al} //
  {49ffc5} emit            {inc r13} //
  {c3} emit                {ret} //

{Reject malformed input before publishing any table bytes.} //
{bad} mark
  {message} invoke
  {0a20696e76616c69642066616c6c6261636b206772617068} emit  {.ascii "\n invalid fallback graph"} //
{message} mark
  {5e} emit                {pop rsi} //
  {ba18000000} emit        {mov edx,24} //
  {bb02000000} emit        {mov ebx,2} //
{flush} mark
  {bf01000000} emit        {mov edi,1} //
  {b801000000} emit        {mov eax,1} //
  {0f05} emit              {syscall} //
  {4883f8fc} emit          {cmp rax,-4} //
  {flush} equal
  {4885c0} emit            {test rax,rax} //
  {ioerror} nonpositive
  {4801c6} emit            {add rsi,rax} //
  {4829c2} emit            {sub rdx,rax} //
  {flush} nonzero
  {89df} emit              {mov edi,ebx} //
  {exit} jump
{ioerror} mark
  {bf01000000} emit        {mov edi,1} //
{exit} mark
  {b83c000000} emit        {mov eax,60} //
  {0f05} emit              {syscall} //

refs total #l total~ patch &&&
{} image@
{ pieces n~ piece [l] {~image~~piece~} image@ } appendpiece$
pieces total #l total~ appendpiece &&&
{~image~} codes l pc~ sizes l
