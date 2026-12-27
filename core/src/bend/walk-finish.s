{publish} mark
  {488db500003000} emit    {lea rsi,[rbp+0x300000]} //
  {4c89ea} emit            {mov rdx,r13} //
  {4829f2} emit            {sub rdx,rsi} //
  {31db} emit              {xor ebx,ebx} //
  {flush} jump

{Stream unsigned decimal tokens delimited by one space or LF.} //
{Guard the multiply before it can wrap. Preserve r8, r9 and r10.} //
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
{digits} mark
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
