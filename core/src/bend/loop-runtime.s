{Runtime shared by programs compiled by the numeric emitter. Allocate
 all common labels before the first call. Linux x86-64 uses rbp for
 scalar slots, r12 for lists, r13 for output and r14/r15 for input.} //
{ reserve. label~ signedfirstLabel# reserve. label~ signDigit#
  reserve. label~ firstLabel# reserve. label~ weightLabel#
  reserve. label~ convertedLabel# reserve. label~ positiveLabel# } signedLabels$
{ reserve. label~ publishstatusLabel#
  0 readsIndex# reserve. label~ signedLabel# signedLabels.
  reserve. label~ rowSpace# 0 readsRows# 0 countsWords#
  reserve. label~ publishLabel#
  reserve. label~ integerLabel#
  reserve. label~ digitLabel#
  reserve. label~ parsedLabel#
  reserve. label~ getbyteLabel#
  reserve. label~ refillLabel#
  reserve. label~ readyLabel#
  reserve. label~ eofLabel#
  reserve. label~ spaceLabel#
  reserve. label~ newlineLabel#
  reserve. label~ numberLabel#
  reserve. label~ digitsLabel#
  reserve. label~ divideLabel#
  reserve. label~ decimalLabel#
  reserve. label~ badLabel#
  reserve. label~ numericFailure#
  reserve. label~ writeLabel#
  reserve. label~ fileFailure#
  reserve. label~ messageLabel#
  reserve. label~ flushLabel#
  reserve. label~ ioerrorLabel#
  reserve. label~ exitLabel# } runtimeLabels$

{ runtimeLabels. 0 binaryOutput#
  49 219 image l  {ebx holds the input descriptor, initially stdin} //
  184 9 0 0 0 image l  {mov eax,9} //
  49 255 image l  {xor edi,edi} //
  190 0 16 96 0 image l  {mov esi,0x601000} //
  186 3 0 0 0 image l  {mov edx,3} //
  65 186 34 0 0 0 image l  {mov r10d,34} //
  73 199 192 255 255 255 255 image l  {mov r8,-1} //
  69 49 201 image l  {xor r9d,r9d} //
  15 5 image l  {syscall} //
  72 133 192 image l  {test rax,rax} //
  ioerrorLabel~ target# negative.
  72 137 197 image l  {mov rbp,rax} //
  76 141 173 0 0 48 0 image l  {lea r13,[rbp+0x300000]} //
  69 49 255 image l  {xor r15d,r15d} //
  69 49 246 image l  {xor r14d,r14d} //
  {Allocate 32 lists with 524288 signed words each.} //
  184 9 0 0 0 49 255 190 image l
  image mappingSize #l 0 0 0 4 image l
  186 3 0 0 0 65 186 34 0 0 0 73 199 192 255 255 255 255 69 49 201 15 5 72 133 192 image l
  ioerrorLabel~ target# negative. 73 137 196 image l } prelude$

{Rows end at LF. Accept one other Unicode White_Space character
 in dl, consuming only its continuation bytes. The refill helper
 preserves r8d, the number of cells already stored.} //
{ getbyteLabel~ target# invoke. } getbyteFromInput$
{ 76 57 214 image l badLabel~ target# atLeast.
  138 22 72 255 198 image l } spanByte$  {mov dl,[rsi] / inc rsi} //
{ scanningSpan~ 1 eq spanByte.? //
  scanningSpan~ 0 eq getbyteFromInput.? //
  128 250 image l } nextSpaceByte$
{ reserve. label~ acceptedSpace# reserve. label~ latinSpace#
  reserve. label~ oghamSpace# reserve. label~ generalSpace#
  reserve. label~ mediumSpace#
  128 250 32 image l acceptedSpace~ target# equal.
  128 250 9 image l nonspace~ target# below.
  128 250 13 image l acceptedSpace~ target# atMost.
  128 250 194 image l latinSpace~ target# equal.
  128 250 225 image l oghamSpace~ target# equal.
  128 250 226 image l generalSpace~ target# equal.
  {U+3000} //
  128 250 227 image l nonspace~ target# unequal.
  nextSpaceByte. 128 image l nonspace~ target# unequal.
  nextSpaceByte. 128 image l acceptedSpace~ target# equal. nonspace~ target# jump.
  {U+0085 and U+00A0} //
  latinSpace~ target# mark. nextSpaceByte. 133 image l acceptedSpace~ target# equal.
  128 250 160 image l acceptedSpace~ target# equal. nonspace~ target# jump.
  {U+1680} //
  oghamSpace~ target# mark. nextSpaceByte. 154 image l nonspace~ target# unequal.
  nextSpaceByte. 128 image l acceptedSpace~ target# equal. nonspace~ target# jump.
  {U+2000 through U+200A and U+2028, U+2029, U+202F, U+205F} //
  generalSpace~ target# mark. nextSpaceByte. 129 image l mediumSpace~ target# equal.
  128 250 128 image l nonspace~ target# unequal.
  nextSpaceByte. 128 image l nonspace~ target# below.
  128 250 138 image l acceptedSpace~ target# atMost.
  128 250 168 image l acceptedSpace~ target# equal.
  128 250 169 image l acceptedSpace~ target# equal.
  128 250 175 image l acceptedSpace~ target# equal. nonspace~ target# jump.
  mediumSpace~ target# mark. nextSpaceByte. 159 image l nonspace~ target# unequal.
  acceptedSpace~ target# mark. } classifySpace$
{ rowSpace~ target# mark. badLabel~ nonspace# classifySpace. 195 image l } emitRowSpace$
{Count one item on the transition from whitespace to a word.
 The row reader keeps ecx across a refill. A nonspace UTF-8
 continuation byte cannot begin a whitespace sequence.} //
{ wordSpace~ target# mark. reserve. label~ nonspace# classifySpace.
  49 201 195 image l              {xor ecx,ecx / ret} //
  nonspace~ target# mark.
  133 201 117 8 image l           {test ecx,ecx / jnz return} //
  65 255 192 185 1 0 0 0 195 image l } emitWordSpace$  {inc r8d / mov ecx,1 / ret} //

{
  {Parse signed 32-bit deltas. Check each prefix in 64 bits, allowing} //
  {magnitude 2147483648 only for a negative value.} //
  signedLabel~ target# mark.
  digitSource~ target# invoke.
  signedfirstLabel~ target# mark.
  69 49 210 image l  {xor r10d,r10d} //
  49 201 image l  {xor ecx,ecx} //
  128 250 43 image l signDigit~ target# equal.  {plus, require a digit next} //
  128 250 45 image l  {cmp dl,45} //
  firstLabel~ target# unequal.
  65 255 194 image l  {inc r10d} //
  signDigit~ target# mark.
  digitSource~ target# invoke.
  firstLabel~ target# mark.
  128 250 48 image l  {cmp dl,48} //
  numberError~ target# below.
  128 250 57 image l  {cmp dl,57} //
  numberError~ target# above.
  weightLabel~ target# mark.
  72 107 201 10 image l  {imul rcx,rcx,10} //
  72 141 76 17 208 image l  {lea rcx,[rcx+rdx-48]} //
  184 255 255 255 127 image l  {mov eax,2147483647} //
  68 1 208 image l  {add eax,r10d} //
  72 57 193 image l  {cmp rcx,rax} //
  numberError~ target# above.
  digitSource~ target# invoke.
  128 250 48 image l  {cmp dl,48} //
  convertedLabel~ target# below.
  128 250 57 image l  {cmp dl,57} //
  weightLabel~ target# atMost.
  convertedLabel~ target# mark.
  137 200 image l  {mov eax,ecx} //
  69 133 210 image l  {test r10d,r10d} //
  positiveLabel~ target# equal.
  247 216 image l  {neg eax} //
  positiveLabel~ target# mark.
  195 image l  {ret} //
} signedReader$
{A retained word is bounded by rdi. Return -1 at the end.
 The stream reader keeps its own cursor across index conversions.} //
{ reserve. label~ digitSource# digitSource~ target# mark.
  72 57 254 114 6 image l           {cmp rsi,rdi / jb byte} //
  186 255 255 255 255 195 image l   {mov edx,-1 / ret} //
  15 182 22 72 255 198 195 image l  {movzx edx,[rsi] / inc rsi / ret} //
  indexReaderLabel~ signedLabel# indexError~ numberError# signedLabels. signedReader.
  indexError~ target# mark. reserve. label~ :message# :message~ target# invoke.
  {invalid list index followed by LF} //
  105 110 118 97 108 105 100 32 108 105 115 116 32 105 110 100 101 120 10 image l
  :message~ target# mark. 94 186 19 0 0 0 image l
  187 2 0 0 0 137 223 image l writeLabel~ target# jump. } indexReader$

{ 133 219 116 2 255 199 image l } errorToStderr$  {test ebx,ebx / jz +2 / inc edi} //
{
  49 219 image l  {Normal exit uses status zero even with no output.} //
  publishstatusLabel~ target# mark.
  72 141 181 0 0 48 0 76 137 234 72 41 242 image l  {stdout buffer and byte count} //
  flushLabel~ target# unequal.
  137 223 image l exitLabel~ target# jump.
  readsRows~ 1 eq emitRowSpace.? //
  countsWords~ 1 eq emitWordSpace.? //
  getbyteLabel~ digitSource# badLabel~ numberError# signedReader.
  readsIndex~ 1 eq indexReader.? //
  publishLabel~ target# mark.
  72 141 181 0 0 48 0 image l  {lea rsi,[rbp+0x300000]} //
  76 137 234 image l  {mov rdx,r13} //
  72 41 242 image l  {sub rdx,rsi} //
  49 219 image l  {xor ebx,ebx} //
  flushLabel~ target# jump.

  {Stream unsigned decimal tokens delimited by one space or LF.} //
  {Guard the multiply before it can wrap. Preserve r8, r9 and r10.} //
  integerLabel~ target# mark.
  49 201 image l  {xor ecx,ecx} //
  getbyteLabel~ target# invoke.
  128 250 48 image l  {cmp dl,48} //
  badLabel~ target# below.
  128 250 57 image l  {cmp dl,57} //
  badLabel~ target# above.
  digitLabel~ target# mark.
  129 249 204 12 0 0 image l  {cmp ecx,3276} //
  badLabel~ target# above.
  107 201 10 image l  {imul ecx,ecx,10} //
  141 76 17 208 image l  {lea ecx,[rcx+rdx-48]} //
  getbyteLabel~ target# invoke.
  128 250 48 image l  {cmp dl,48} //
  parsedLabel~ target# below.
  128 250 57 image l  {cmp dl,57} //
  digitLabel~ target# atMost.
  parsedLabel~ target# mark.
  137 200 image l  {mov eax,ecx} //
  195 image l  {ret} //
  getbyteLabel~ target# mark.
  77 57 247 image l  {cmp r15,r14} //
  readyLabel~ target# below.
  81 image l  {push rcx} //
  refillLabel~ target# mark.
  49 192 image l  {xor eax,eax} //
  137 223 image l  {mov edi,ebx} //
  72 141 181 0 0 96 0 image l  {stdin refill buffer} //
  133 219 116 7 image l  {test ebx,ebx / jz past file buffer selection} //
  72 141 181 0 0 32 0 image l  {file refill buffer at rbp+0x200000} //
  186 0 16 0 0 image l  {mov edx,4096} //
  15 5 image l  {syscall} //
  72 131 248 252 image l  {cmp rax,-4} //
  refillLabel~ target# equal.
  72 133 192 image l  {test rax,rax} //
  ioerrorLabel~ target# negative.
  eofLabel~ target# equal.
  73 137 247 image l  {mov r15,rsi} //
  76 141 52 6 image l  {lea r14,[rsi+rax]} //
  89 image l  {pop rcx} //
  readyLabel~ target# mark.
  65 15 182 23 image l  {movzx edx,BYTE PTR [r15]} //
  73 255 199 248 image l  {inc r15, clear carry for a real byte} //
  195 image l  {ret} //
  {EOF terminates a final decimal just like LF. At the start of a
  required integer it fails the first-digit check.} //
  eofLabel~ target# mark.
  89 186 10 0 0 0 249 195 image l  {pop rcx, synthesize LF, set carry for EOF}  //
  spaceLabel~ target# mark.
  128 250 32 image l  {cmp dl,32} //
  badLabel~ target# unequal.
  195 image l  {ret} //
  newlineLabel~ target# mark.
  128 250 10 image l  {cmp dl,10} //
  badLabel~ target# unequal.
  195 image l  {ret} //

  {Print class numbers, width and queue entries in Slang line format.} //
  numberLabel~ target# mark.
  102 65 199 69 0 10 32 image l  {mov WORD PTR [r13],0x200a} //
  73 131 197 2 image l  {add r13,2} //
  digitsLabel~ target# mark.
  191 10 0 0 0 image l  {mov edi,10} //
  49 201 image l  {xor ecx,ecx} //
  divideLabel~ target# mark.
  49 210 image l  {xor edx,edx} //
  247 247 image l  {div edi} //
  128 194 48 image l  {add dl,48} //
  82 image l  {push rdx} //
  255 193 image l  {inc ecx} //
  133 192 image l  {test eax,eax} //
  divideLabel~ target# unequal.
  decimalLabel~ target# mark.
  90 image l  {pop rdx} //
  65 136 85 0 image l  {mov [r13],dl} //
  73 255 197 image l  {inc r13} //
  255 201 image l  {dec ecx} //
  decimalLabel~ target# unequal.
  195 image l  {ret} //
  {Reject malformed input before publishing any table bytes.} //
  numericFailure~ target# mark.
  reserve. label~ numericMessage# numericMessage~ target# invoke.
  {integer overflow or invalid divisor followed by LF} //
  105 110 116 101 103 101 114 32 111 118 101 114 102 108 111 119 32 image l
  111 114 32 105 110 118 97 108 105 100 32 100 105 118 105 115 111 114 10 image l
  numericMessage~ target# mark.
  94 186 36 0 0 0 image l  {pop rsi and load the diagnostic length} //
  187 2 0 0 0 137 223 image l  {exit status and stderr descriptor} //
  writeLabel~ target# jump.
  fileFailure~ target# mark.
  reserve. label~ fileMessage# fileMessage~ target# invoke.
  {missing or unsafe file followed by LF} //
  109 105 115 115 105 110 103 32 111 114 32 117 110 115 97 102 101 32 102 105 108 101 10 image l
  fileMessage~ target# mark.
  94 186 23 0 0 0 187 2 0 0 0 image l
  flushLabel~ target# jump.
  badLabel~ target# mark.
  messageLabel~ target# invoke.
  10 32 105 110 118 97 108 105 100 32 102 97 108 108 98 97 99 107 32 103 114 97 112 104 image l  {.ascii "\n invalid fallback graph"} //
  messageLabel~ target# mark.
  94 image l  {pop rsi} //
  186 24 0 0 0 image l  {mov edx,24} //
  187 2 0 0 0 image l  {mov ebx,2} //
  flushLabel~ target# mark.
  191 1 0 0 0 image l  {mov edi,1} //
  binaryOutput~ 1 == errorToStderr.? //
  writeLabel~ target# mark.
  184 1 0 0 0 image l  {mov eax,1} //
  15 5 image l  {syscall} //
  72 131 248 252 image l  {cmp rax,-4} //
  writeLabel~ target# equal.
  72 133 192 image l  {test rax,rax} //
  ioerrorLabel~ target# nonpositive.
  72 1 198 image l  {add rsi,rax} //
  72 41 194 image l  {sub rdx,rax} //
  writeLabel~ target# unequal.
  137 223 image l  {mov edi,ebx} //
  exitLabel~ target# jump.
  ioerrorLabel~ target# mark.
  191 1 0 0 0 image l  {mov edi,1} //
  exitLabel~ target# mark.
  184 60 0 0 0 image l  {mov eax,60} //
  15 5 image l  {syscall} //
   } runtime$

{The position-independent formatter shared with elf.s. Its
 source is tools/llvm/decimal.S. decimal-check.rs checks the
 linked instruction stream and the rounding margins.} //
{
  72 129 236 128 1 0 0 102 199 4 36 10 32 72 141 124 36 2 102 72 15 126 192 72 image l
  137 194 72 209 226 117 8 176 48 170 233 143 2 0 0 72 137 209 72 193 233 53 72 193 image l
  226 11 72 193 234 12 129 249 255 7 0 0 117 12 72 133 210 116 7 184 78 97 78 0 image l
  235 21 72 133 192 121 3 176 45 170 129 249 255 7 0 0 117 14 184 105 110 102 0 171 image l
  72 255 207 233 78 2 0 0 73 137 255 72 129 236 0 3 0 0 72 137 229 72 137 231 image l
  65 137 200 49 192 185 96 0 0 0 243 72 171 198 133 144 0 0 0 4 198 133 32 1 image l
  0 0 2 198 133 176 1 0 0 2 69 133 192 116 24 72 133 210 117 12 65 131 248 1 image l
  116 6 254 141 32 1 0 0 72 15 186 234 52 235 3 65 255 192 65 137 214 65 131 230 image l
  1 72 193 226 2 72 137 85 0 65 129 232 51 4 0 0 187 2 0 0 0 116 31 120 image l
  12 232 105 1 0 0 65 255 200 117 246 235 17 72 141 181 144 0 0 0 232 113 1 0 image l
  0 65 255 192 117 239 187 10 0 0 0 69 49 228 232 128 1 0 0 114 17 72 141 181 image l
  144 0 0 0 232 81 1 0 0 65 255 196 235 232 232 44 1 0 0 65 255 204 232 96 image l
  1 0 0 114 241 76 141 173 208 2 0 0 65 198 69 0 48 232 77 1 0 0 114 21 image l
  72 137 239 72 141 181 144 0 0 0 232 88 1 0 0 65 254 69 0 235 228 73 255 197 image l
  72 141 189 64 2 0 0 72 141 181 144 0 0 0 185 18 0 0 0 243 72 165 72 141 image l
  189 64 2 0 0 72 137 238 232 42 1 0 0 72 137 238 72 141 189 32 1 0 0 232 image l
  9 1 0 0 65 15 146 192 15 148 192 65 8 192 69 133 246 116 3 65 48 192 72 141 image l
  181 64 2 0 0 72 141 189 176 1 0 0 232 228 0 0 0 114 22 119 5 69 133 246 image l
  116 15 69 132 192 117 69 232 139 0 0 0 233 107 255 255 255 69 132 192 116 17 72 137 image l
  238 72 141 189 64 2 0 0 232 184 0 0 0 114 37 72 141 133 208 2 0 0 65 254 image l
  69 255 65 128 125 255 57 118 19 73 255 205 73 57 197 117 237 65 255 196 65 198 69 0 image l
  49 73 255 197 76 137 255 72 141 181 208 2 0 0 69 133 228 121 20 102 184 48 46 102 image l
  171 185 255 255 255 255 68 41 225 176 48 243 170 235 14 164 76 57 238 116 18 65 255 204 image l
  121 245 176 46 170 76 137 233 72 41 241 243 164 235 7 68 137 225 176 48 243 170 72 129 image l
  196 0 3 0 0 235 111 72 137 238 232 19 0 0 0 72 141 181 32 1 0 0 232 7 image l
  0 0 0 72 141 181 176 1 0 0 185 18 0 0 0 49 255 72 139 6 72 247 227 72 image l
  1 248 72 131 210 0 72 137 215 72 137 6 72 131 198 8 226 231 195 72 137 238 72 141 image l
  189 144 0 0 0 185 18 0 0 0 72 139 68 206 248 72 59 68 207 248 225 244 195 185 image l
  18 0 0 0 248 72 139 6 72 25 7 72 141 118 8 72 141 127 8 226 240 195 image l
} decimalKernel$
{The formatter takes xmm0 and returns a framed string on its
 own stack. Restore the program's input, output, list and scalar
 registers before copying the result into the output buffer.} //
{ decimalEntry~ target# mark.
  83 85 65 84 65 85 65 86 65 87 image l
  decimalKernel.
  72 137 249 72 41 225 72 137 230 image l   {rcx = rdi - rsp, rsi = rsp} //
  72 129 196 128 1 0 0 image l              {release the 384-byte frame} //
  65 95 65 94 65 93 65 92 93 91 image l
  {Joined items skip the leading newline. Keep the space.} //
  72 139 68 36 8 72 1 198 72 41 193 image l
  76 137 239 72 141 20 15 72 41 234 image l
  72 129 250 0 0 96 0 image l badLabel~ target# above.
  243 164 73 137 253 194 8 0 image l } emitDecimalKernel$
