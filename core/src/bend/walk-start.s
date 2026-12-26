{Freestanding Linux x86-64 walk stages for walk.s. Emit one block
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

{Private anonymous mapping of 601000 hex bytes, zero initialized.
 Up to 32768 states and 524288 transitions. The graph starts at
 100000. Output starts at 300000 and the 4 KiB read buffer at 600000.
 Each stage uses its own layout below the graph.} //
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
