{Weighted state refinement. Read "refine", width, two signed weight} //
{columns and one row of successor IDs per state. No table is published} //
{until every row and every target has passed its bounds checks.} //
  {getbyte} invoke
  {80fa72} emit                 {cmp dl,114} //
  {bad} unequal
  {getbyte} invoke
  {80fa65} emit                 {cmp dl,101} //
  {bad} unequal
  {getbyte} invoke
  {80fa66} emit                 {cmp dl,102} //
  {bad} unequal
  {getbyte} invoke
  {80fa69} emit                 {cmp dl,105} //
  {bad} unequal
  {getbyte} invoke
  {80fa6e} emit                 {cmp dl,110} //
  {bad} unequal
  {getbyte} invoke
  {80fa65} emit                 {cmp dl,101} //
  {bad} unequal
  {getbyte} invoke
  {newline} invoke
  {integer} invoke
  {newline} invoke
  {85c0} emit                   {test eax,eax} //
  {bad} zero
  {3d00010000} emit             {cmp eax,256} //
  {bad} above
  {4189c4} emit                 {mov r12d,eax} //

{Pairs occupy 1000..41000. Left count determines the row count.} //
  {31db} emit                   {xor ebx,ebx} //
{left} mark
  {81fb00800000} emit           {cmp ebx,32768} //
  {bad} atleast
  {signed} invoke
  {8984dd00100000} emit         {mov [rbp+rbx*8+0x1000],eax} //
  {ffc3} emit                   {inc ebx} //
  {80fa20} emit                 {cmp dl,32} //
  {left} equal
  {newline} invoke
  {89d8} emit                   {mov eax,ebx} //
  {410fafc4} emit               {imul eax,r12d} //
  {3d00000800} emit             {cmp eax,524288} //
  {bad} above
  {894500} emit                 {mov [rbp],eax} //
  {c7450400001000} emit         {mov DWORD PTR [rbp+4],1048576} //
  {4531c0} emit                 {xor r8d,r8d} //
{right} mark
  {signed} invoke
  {428984c504100000} emit       {mov [rbp+r8*8+0x1004],eax} //
  {41ffc0} emit                 {inc r8d} //
  {4139d8} emit                 {cmp r8d,ebx} //
  {graph} equal
  {space} invoke
  {right} jump

{Graph at 100000..300000. Accept the compiler's trailing row space.} //
{graph} mark
  {newline} invoke
  {4531c0} emit                 {xor r8d,r8d} //
  {4531d2} emit                 {xor r10d,r10d} //
{row} mark
  {4589e1} emit                 {mov r9d,r12d} //
{column} mark
  {integer} invoke
  {39d8} emit                   {cmp eax,ebx} //
  {bad} atleast
  {4289849500001000} emit       {mov [rbp+r10*4+0x100000],eax} //
  {41ffc2} emit                 {inc r10d} //
  {41ffc9} emit                 {dec r9d} //
  {last} zero
  {space} invoke
  {column} jump
{last} mark
  {80fa20} emit                 {cmp dl,32} //
  {rowend} unequal
  {getbyte} invoke
{rowend} mark
  {newline} invoke
  {41ffc0} emit                 {inc r8d} //
  {4139d8} emit                 {cmp r8d,ebx} //
  {row} below

{The state count in ebx is in 1..32768. Use the next strictly
 larger power of two for the heads. The mask at arena offset 12
 controls both the number of cleared heads and the bucket index.} //
{ {0fbdcb} emit                 {bsr ecx,ebx} //
  {b802000000} emit             {mov eax,2} //
  {d3e0} emit                   {shl eax,cl} //
  {ffc8} emit                   {dec eax} //
  {89450c} emit                 {mov [rbp+12],eax} //
} 'size.buckets' ><

{ {488dbd00100a00} emit         {lea rdi,[rbp+0xa1000]} //
  {8b4d0c} emit                 {mov ecx,[rbp+12]} //
  {ffc1} emit                   {inc ecx} //
  {31c0} emit                   {xor eax,eax} //
  {f3ab} emit                   {rep stosd} //
} 'clear.buckets' ><

{Partition weights first. On each later pass keep the previous class} //
{as the first key word so a split can never be undone.} //
  size.buckets
  {4c8db500100400} emit         {lea r14,[rbp+0x41000]} //
  {4c8dbd00100600} emit         {lea r15,[rbp+0x61000]} //
  {4c8d9d00100000} emit         {lea r11,[rbp+0x1000]} //
  {41ba02000000} emit           {mov r10d,2} //
  {partition} invoke
  {A uniform weight makes every successor signature identical.} //
  {4183f901} emit               {cmp r9d,1} //
  {finished} equal
{again} mark
  {4d87fe} emit                 {xchg r14,r15} //
  {4139d9} emit                 {cmp r9d,ebx} //
  {output} equal
  {44894d08} emit               {mov [rbp+8],r9d} //
  {31d2} emit                   {xor edx,edx} //
  {signatures} invoke
  {partition} invoke
  {443b4d08} emit               {cmp r9d,[rbp+8]} //
  {finished} equal
  {8b4500} emit                 {mov eax,[rbp]} //
  {294504} emit                 {sub [rbp+4],eax} //
  {394504} emit                 {cmp [rbp+4],eax} //
  {again} atleast

{The budget cannot cover a further pass. Split once by raw successors,} //
{even when the last split just made every class a singleton.} //
  {4d87fe} emit                 {xchg r14,r15} //
  {ba01000000} emit             {mov edx,1} //
  {signatures} invoke
  {partition} invoke
{finished} mark
  {4d87fe} emit                 {xchg r14,r15} //
{output} mark
  {4531c0} emit                 {xor r8d,r8d} //
{emitid} mark
  {438b0486} emit               {mov eax,[r14+r8*4]} //
  {number} invoke
  {41ffc0} emit                 {inc r8d} //
  {4139d8} emit                 {cmp r8d,ebx} //
  {emitid} below
  {publish} jump

{Build dense signatures at 300000. At most 524288 + 32768 dwords.} //
{This storage becomes the output buffer after the final pass.} //
{signatures} mark
  {4c8d9d00003000} emit         {lea r11,[rbp+0x300000]} //
  {4c89df} emit                 {mov rdi,r11} //
  {488db500001000} emit         {lea rsi,[rbp+0x100000]} //
  {4531c0} emit                 {xor r8d,r8d} //
{signature} mark
  {438b0486} emit               {mov eax,[r14+r8*4]} //
  {ab} emit                     {stosd} //
  {4489e1} emit                 {mov ecx,r12d} //
{successor} mark
  {ad} emit                     {lodsd} //
  {85d2} emit                   {test edx,edx} //
  {raw} nonzero
  {418b0486} emit               {mov eax,[r14+rax*4]} //
{raw} mark
  {ab} emit                     {stosd} //
  {ffc9} emit                   {dec ecx} //
  {successor} nonzero
  {41ffc0} emit                 {inc r8d} //
  {4139d8} emit                 {cmp r8d,ebx} //
  {signature} below
  {458d542401} emit             {lea r10d,[r12+1]} //
  {c3} emit                     {ret} //

{r11 points at keys, r10d is the stride in words. The hash selects} //
{candidates only. Compare every word before merging, including both} //
{signed deltas on the first pass. Representatives are one-based in} //
{heads (a1000) and sibling links (81000). Group IDs start at zero.} //
{partition} mark
  clear.buckets
  {4531c0} emit                 {xor r8d,r8d} //
  {4531c9} emit                 {xor r9d,r9d} //
  {4c89da} emit                 {mov rdx,r11} //
{classify} mark
  {4889d6} emit                 {mov rsi,rdx} //
  {4489d1} emit                 {mov ecx,r10d} //
  {31ff} emit                   {xor edi,edi} //
{mix} mark
  {ad} emit                     {lodsd} //
  {31c7} emit                   {xor edi,eax} //
  {69ff93010001} emit           {imul edi,edi,16777619} //
  {ffc9} emit                   {dec ecx} //
  {mix} nonzero
  {89f8} emit                   {mov eax,edi} //
  {c1e810} emit                 {shr eax,16} //
  {31f8} emit                   {xor eax,edi} //
  {23450c} emit                 {and eax,[rbp+12]} //
  {488dbc8500100a00} emit       {lea rdi,[rbp+rax*4+0xa1000]} //
  {57} emit                     {push rdi} //
  {8b07} emit                   {mov eax,[rdi]} //
{probe} mark
  {85c0} emit                   {test eax,eax} //
  {insert} zero
  {ffc8} emit                   {dec eax} //
  {89c7} emit                   {mov edi,eax} //
  {410faffa} emit               {imul edi,r10d} //
  {498d3cbb} emit               {lea rdi,[r11+rdi*4]} //
  {4889d6} emit                 {mov rsi,rdx} //
  {4489d1} emit                 {mov ecx,r10d} //
  {f3a7} emit                   {repe cmpsd} //
  {matched} equal
  {8b848500100800} emit         {mov eax,[rbp+rax*4+0x81000]} //
  {probe} jump
{matched} mark
  {5f} emit                     {pop rdi} //
  {418b0487} emit               {mov eax,[r15+rax*4]} //
  {assign} jump
{insert} mark
  {5f} emit                     {pop rdi} //
  {8b07} emit                   {mov eax,[rdi]} //
  {4289848500100800} emit       {mov [rbp+r8*4+0x81000],eax} //
  {418d4001} emit               {lea eax,[r8+1]} //
  {8907} emit                   {mov [rdi],eax} //
  {4489c8} emit                 {mov eax,r9d} //
  {41ffc1} emit                 {inc r9d} //
{assign} mark
  {43890487} emit               {mov [r15+r8*4],eax} //
  {4a8d1492} emit               {lea rdx,[rdx+r10*4]} //
  {41ffc0} emit                 {inc r8d} //
  {4139d8} emit                 {cmp r8d,ebx} //
  {classify} below
  {c3} emit                     {ret} //

{Parse signed 32-bit deltas. Check each prefix in 64 bits, allowing} //
{magnitude 2147483648 only for a negative value.} //
{signed} mark
  {4531d2} emit                 {xor r10d,r10d} //
  {31c9} emit                   {xor ecx,ecx} //
  {getbyte} invoke
  {80fa2d} emit                 {cmp dl,45} //
  {first} unequal
  {41ffc2} emit                 {inc r10d} //
  {getbyte} invoke
{first} mark
  {80fa30} emit                 {cmp dl,48} //
  {bad} below
  {80fa39} emit                 {cmp dl,57} //
  {bad} above
{weight} mark
  {486bc90a} emit               {imul rcx,rcx,10} //
  {488d4c11d0} emit             {lea rcx,[rcx+rdx-48]} //
  {b8ffffff7f} emit             {mov eax,2147483647} //
  {4401d0} emit                 {add eax,r10d} //
  {4839c1} emit                 {cmp rcx,rax} //
  {bad} above
  {getbyte} invoke
  {80fa30} emit                 {cmp dl,48} //
  {converted} below
  {80fa39} emit                 {cmp dl,57} //
  {weight} atmost
{converted} mark
  {89c8} emit                   {mov eax,ecx} //
  {4585d2} emit                 {test r10d,r10d} //
  {positive} zero
  {f7d8} emit                   {neg eax} //
{positive} mark
  {c3} emit                     {ret} //
