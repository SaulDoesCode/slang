{Parse signed 32-bit deltas. Check each prefix in 64 bits, allowing} //
{magnitude 2147483648 only for a negative value.} //
{signed} mark
  {getbyte} invoke
{signed.first} mark
  {4531d2} emit                 {xor r10d,r10d} //
  {31c9} emit                   {xor ecx,ecx} //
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
