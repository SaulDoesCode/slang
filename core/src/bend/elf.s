{Linux x86-64. Link a postfix tree of terminal blocks into one RX segment.
 Each stack item has hex bytes and a byte count. Branches skip the true
 subtree on a failed comparison. There are no external symbols.} //
{A shared table replaces two inlined nibble conversions per byte.
 Keep leading zeros when rendering little-endian immediates.} //
{00 01 02 03 04 05 06 07 08 09 0a 0b 0c 0d 0e 0f
 10 11 12 13 14 15 16 17 18 19 1a 1b 1c 1d 1e 1f
 20 21 22 23 24 25 26 27 28 29 2a 2b 2c 2d 2e 2f
 30 31 32 33 34 35 36 37 38 39 3a 3b 3c 3d 3e 3f
 40 41 42 43 44 45 46 47 48 49 4a 4b 4c 4d 4e 4f
 50 51 52 53 54 55 56 57 58 59 5a 5b 5c 5d 5e 5f
 60 61 62 63 64 65 66 67 68 69 6a 6b 6c 6d 6e 6f
 70 71 72 73 74 75 76 77 78 79 7a 7b 7c 7d 7e 7f
 80 81 82 83 84 85 86 87 88 89 8a 8b 8c 8d 8e 8f
 90 91 92 93 94 95 96 97 98 99 9a 9b 9c 9d 9e 9f
 a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 aa ab ac ad ae af
 b0 b1 b2 b3 b4 b5 b6 b7 b8 b9 ba bb bc bd be bf
 c0 c1 c2 c3 c4 c5 c6 c7 c8 c9 ca cb cc cd ce cf
 d0 d1 d2 d3 d4 d5 d6 d7 d8 d9 da db dc dd de df
 e0 e1 e2 e3 e4 e5 e6 e7 e8 e9 ea eb ec ed ee ef
 f0 f1 f2 f3 f4 f5 f6 f7 f8 f9 fa fb fc fd fe ff} octets /l
{ value~ 256 % =~ digit#
  octets digit~ octet [l] {~hex~~octet~} hex@
  value~ digit~ - =~ 256 / =~ value# } byte$
{ {} hex@ 4 byte &&& } le$
{ {} hex@ byte. } u8$
{ bound~ value# u8. {833c24~hex~} test@ 4 width# } cmp8$
{ bound~ value# le. {813c24~hex~} test@ 7 width# } cmp32$
{ leftsize~ value# u8. jump~ 10 - =~ short#
  {~test~~short~~hex~} test@ width~ 2 + =~ width# } near$
{ leftsize~ value# le.
  {~test~0f~jump~~hex~} test@ width~ 6 + =~ width# } far$
{ fields 2 literal [l]
  {0 48 1 50 2 58 3 60 4 68 5 70 6 78 7 80} {~predicate~} bad ?) address@
  {48ba~literal~48399424~address~000000} test@ 18 width# {85} jump@ } keytest$
{ sizes -l $~ rightsize# codes -l {~$~} right@
  sizes -l $~ leftsize# codes -l {~$~} left@
  {Unsigned kernel argc. Jump on the inverse predicate.} //
  fields 1 predicate [l] fields 2 bound [l]
  {eq 85 lt 83 gt 86 le 87 ge 82} {~predicate~} bad ?) jump@
  bound~ 128 << cmp8.? //
  bound~ 128 >>= cmp32.? //
  {~op~} linekey = keytest.? //
  leftsize~ 128 << near.? //
  leftsize~ 128 >>= far.? //
  {~test~~left~~right~} codes l
  leftsize~ rightsize~ + =~ width~ + =~ sizes l } branch$
{ rcword~ value# le. {bf~hex~b83c0000000f05} finish@
  12 exitsize# prefixmessage. } exitcode$
{ length~ 0 == <-? //
  length~ value# le.
  {e8~hex~~payload~5eba~hex~bf01000000b8010000000f05~finish~} finish@
  length~ 23 + =~ exitsize~ + =~ exitsize# } prefixmessage$
{ fields 1 rcword [l] fields 2 length [l] fields 3 payload [l]
  exitcode. {~finish~} codes l exitsize~ sizes l } leaf$
{Only the low exit byte survives. Signed byte immediates have the same
 low bits as unsigned ones. Fold common scales and offsets into one LEA.} //
{ fields 1 scale [l] fields 2 bias [l]
  bias~ value# u8. {~hex~} displacement@
  scale~ value# u8.
  {6bf8~hex~83c7} math@ 16 size#
  scale~ 1 == {8d78} math@? 13 size#? //
  scale~ 2 == {8d7c00} math@? 14 size#? //
  scale~ 3 == {8d7c40} math@? 14 size#? //
  scale~ 5 == {8d7c80} math@? 14 size#? //
  scale~ 9 == {8d7cc0} math@? 14 size#? //
  {8b0424~math~~displacement~b83c0000000f05} codes l size~ sizes l } affine$
{Integer stream. r14 = Slang argc, r13 = length, r12 = index.
 Literals are signed dwords addressed through r15. Keep the evolving
 item in rax across every lane. Bytes and lengths advance together.} //
{ {~work~~inst~} work@ width~ bytes~ + =~ width# } appendop$
{ {~kind~} add = {4c01f0} inst@? 3 bytes#? //
  {~kind~} sub = {4c29f0} inst@? 3 bytes#? //
  {~kind~} mul = {490fafc6} inst@? 4 bytes#? // } capture$
{Select a compact immediate or combine a pending multiply and a
 signed byte displacement in one LEA. Never cross a lane boundary.} //
{ operand~ 256 % =~ value# u8.
  {~kind~} add = {4883c0~hex~} inst@? //
  {~kind~} sub = {4883e8~hex~} inst@? //
  {~kind~} mul = {486bc0~hex~} inst@? //
  4 bytes# } compact$
{ operand~ 4294967296 % =~ value# le.
  {~kind~} add = {4805~hex~} inst@? 6 bytes#? //
  {~kind~} sub = {482d~hex~} inst@? 6 bytes#? //
  {~kind~} mul = {4869c0~hex~} inst@? 7 bytes#? // } wide$
{ operand~ -128 << wide.? // operand~ -128 << <-? //
  operand~ 127 >> wide.? // operand~ 127 >> <-? //
  compact. } immediate$
{ displacement~ 256 % =~ value# u8.
  {488d44~sib~~hex~} inst@ 5 bytes# appendop. 0 pending# } lea$
{ 0 displacement# lea. } flushscale$
{ {~kind~} add != flushscale.? <-? //
  {~operand~} argc = flushscale.? <-? //
  operand~ -128 << flushscale.? <-? //
  operand~ 127 >> flushscale.? <-? //
  operand~ displacement# lea. 1 consumed# } combineadd$
{ {2 00 3 40 5 80 9 c0} {~operand~} none ?) sib@
  {~sib~} none != 1 pending#? // } scale$
{ 0 consumed# pending~ 1 == combineadd.? //
  consumed~ 1 == <-? //
  {~kind~} mul = scale.? //
  pending~ 1 == <-? //
  {~operand~} argc = capture.? //
  {~operand~} argc = immediate.! //
  appendop. } selectop$
{ fields pos~ kind [l] pos; fields pos~ operand [l] pos; selectop. } operation$
{ 0 pending# opcount~ operation &&& pending~ 1 == flushscale.? // } operations$
{ length~ value# le. {41bd~hex~} setup@ 6 size# } fixed$
{ length~ 4 * =~ value# le.
  {~setup~e8~hex~~data~415f} setup@
  length~ 4 * =~ 7 + =~ size~ + =~ size#
  {4b6304a7} work@ 4 width# } literals$
{r9 accumulates the fold. On the first min/max iteration select the
 item unconditionally. Later iterations use a signed comparison.} //
{Rounded maps keep the ordered accumulator in xmm2. fpmath writes
 xmm0 and xmm1 only. Move the final bits through the usual fold registers.} //
{ fpmath. {~work~~fpcode~} work@
  {660f57d2} seed@ {f20f58d0} combine@ {66480f7ed0} finishfold@
  {~mode~} fproduct = {ba01000000f20f2ad2} seed@? {f20f59d0} combine@? // } fpinit$
{ {4531c9} seed@ {4c89c8} finishfold@
  {fsum 1 fproduct 1} {~mode~} 0 ?) 1 == fpinit.? //
  {~mode~} sum = {4901c1} combine@? //
  {~mode~} product = {41b901000000} seed@? {4c0fafc8} combine@? //
  {~mode~} min = {4d85e44c0f44c84939c14c0f4fc8} combine@? //
  {~mode~} max = {4d85e44c0f44c84939c14c0f4cc8} combine@? //
  {~work~~combine~49ffc44d39ec0f85} body@
  {~body~} chars #s chars~ 2 / =~ 4 + =~ span#
  span~ value# le. {~hex~} skip@
  4294967296 span~ - =~ value# le.
  {~seed~4d85ed0f84~skip~~body~~hex~~finishfold~} kernel@ } foldloop$
{Recover slope and intercept from the checked lane. Use endpoints if a
 coefficient is dynamic or exceeds a signed dword. Stop before the next
 operation once a coefficient escapes the exact range.} //
{ slope~ -2147483648 << 0 fits#? //
  slope~ 2147483647 >> 0 fits#? //
  offsetsum~ -2147483648 << 0 fits#? //
  offsetsum~ 2147483647 >> 0 fits#? // } checkcoeff$
{ slope~ factor~ * =~ slope# offsetsum~ factor~ * =~ offsetsum# } timescoeff$
{ offsetsum~ factor~ + =~ offsetsum# } addcoeff$
{ offsetsum~ factor~ - =~ offsetsum# } subcoeff$
{ fits~ 0 == <-? //
  fields cursor~ action [l] cursor; fields cursor~ factor [l] cursor;
  {~factor~} argc = 0 fits#? <-? //
  {~action~} mul = timescoeff.? //
  {~action~} add = addcoeff.? //
  {~action~} sub = subcoeff.? //
  checkcoeff. } coefficient$
{ {mul} kind@ {~slope~} operand@ selectop. } emitfactor$
{ {add} kind@ {~offsetsum~} operand@ selectop. } emitoffsetsum$
{ Sum 2k*i+b as n*(k*n+b-k). Zero length needs no special case. } //
{ {~data~} range != <-? //
  1 method# 1 fits# 1 slope# 0 offsetsum# 5 cursor#
  steps~ coefficient &&&
  fits~ 0 == <-? //
  slope~ 2 % =~ 0 == <-! //
  slope~ 2 / =~ slope# offsetsum~ slope~ - =~ offsetsum# checkcoeff.
  fits~ 0 == <-? //
  2 method# cursor~ pos# {4c89e8} work@ 3 width# 0 pending#
  slope~ 1 == emitfactor.! //
  offsetsum~ 0 == emitoffsetsum.! //
  pending~ 1 == flushscale.? // } plansum$
{Sum an arithmetic progression from its endpoints. The checked total
 makes the doubled sum safe. The zero-length arm skips both reads.} //
{ {~work~4989c14d8d65ff~work~4c01c8490fafc548d1f8} body@
  {~body~} chars #s chars~ 2 / =~ value# le.
  {31c04d85ed0f84~hex~~body~} kernel@ } progression$
{ method~ 2 == {~work~490fafc5} kernel@? <-? //
  method~ 1 == progression.? // method~ 1 == <-? //
  foldloop. } reduction$
{Reuse the lane encoder on the final rax, outside the fold loop.} //
{ fields pos~ extra [l] pos; {} work@ 0 width#
  extra~ opcount# operations. {~kernel~~work~} kernel@ } postfold$
{A guard preserves the raw fold in rbx and the comparison value in rax.
 Neither arm touches the entry stack until it reaches a terminal block.} //
{Linux clock_gettime writes seconds and nanoseconds to a 16-byte timespec.
 On failure exit 1 before reading either field. The shared integer printer
 consumes rax. The monotonic origin is unspecified to Slang programs.} //
{ {00000000} clockid@
  {~mode~} {sys_mono_ms} = {01000000} clockid@? //
  {b8e4000000bf~clockid~4883ec104889e60f0585c0740cbf01000000b83c0000000f05} kernel@
  {~mode~} {sys_unix} = {~kernel~5859} kernel@? <-? //
  {~kernel~595831d2be40420f0048f7f64869c9e80300004801c8} kernel@ } clockread$
{ {~mode~} {sys_pid} = {b8270000000f05} kernel@? <-? //
  clockread. } query$
{ fields pos~ mode [l] pos; fields pos~ weight [l] pos;
  query.
  {0 keep 1 4901c0 -1 4929c0} {~weight~} bad ?) contribution@
  {~contribution~} keep = {} contribution@? //
  {~calls~~kernel~~contribution~} calls@ } readone$
{ fields pos~ countreads [l] pos; {4531c0} calls@
  countreads~ readone &&& {~calls~4c89c0} kernel@ } queries$
{ sizes -l // codes -l {~$~4889c3} kernel@ } combined$
{Apply both checked suffixes to saved totals. Use r9 for the left
 numerator so a surrounding comparison can still use r10 and r11.} //
{ fields pos~ slot [l] pos;
  {0 08 1 10 2 18 3 20 4 28 5 30 6 38 7 40 8 88 9 90 10 98 11 a0 12 a8 13 b0 14 b8 15 c0} {~slot~} bad ?) where@
  {~kernel~488b8424~where~000000} kernel@ postfold. } term$
{ {4c8b342449ffce} kernel@ term. {~kernel~4989c1} kernel@ term.
  fields pos~ arithmetic [l] pos;
  {add 4c01c8 sub 4929c14c89c8 mul 490fafc1} {~arithmetic~} bad ?) math@
  {~kernel~~math~4889c3} kernel@ } totals$
{ {~mode~} combined = combined.? <-? //
  {~mode~} totals = totals.? //
  {~mode~} totals = <-? //
  {queries 1} {~mode~} 0 ?) multi# //
  multi~ 1 == queries.? // multi~ 1 == <-? //
  {sys_pid 1 sys_unix 1 sys_unix_ms 1 sys_mono_ms 1} {~mode~} 0 ?) clockmode#
  clockmode~ 1 == query.? // clockmode~ 1 == <-? //
  {~mode~} prior = {4c89d34c89d8} kernel@? <-? //
  {~mode~} rawprior = {4c89d34c89d0} kernel@? <-? //
  {Load the match count saved below argc. Keep the raw result in rbx
   for later arms using a different arithmetic suffix.} //
  {matches 488b442408 second 488b442410
   line3 488b442418 line4 488b442420 line5 488b442428
   line6 488b442430 line7 488b442438 line8 488b442440
   decimal1 488b842488000000
   decimal2 488b842490000000
   decimal3 488b842498000000
   decimal4 488b8424a0000000
   decimal5 488b8424a8000000
   decimal6 488b8424b0000000
   decimal7 488b8424b8000000
   decimal8 488b8424c0000000
   bothsum 488b4424084803442410 leftdiff 488b442408482b442410
   rightdiff 488b442410482b442408} {~mode~} none ?) fetch@
  {~fetch~} none = {4c8b342449ffce~fetch~4889c3} kernel@! <-! //
  {~mode~} current = {} kernel@? <-? //
  {~mode~} saved = {4889d8} kernel@? <-? //
  reduction.
  {4c8b342449ffce~setup~4531e4~kernel~} kernel@
  {~op~} {lhs} = {~kernel~4889c3} kernel@? //
  {~op~} {guard} = {~kernel~4889c3} kernel@? // } compute$
{ bound~ 4294967296 % =~ value# le. {483d~hex~} compare@ } signedcmp$
{SSE2 on the absolute value. Divide by the checked power of two.
 Keep the integer part in rax and the fraction in xmm0. xmm1 holds 10.
 Emit a point only for a nonzero fraction. Multiplication by ten removes
 at least one denominator bit at each iteration, at most 16 digits.} //
{ denominator~ value# le.
  {~signcode~b9~hex~f2480f2ac0f20f2ac9f20f5ec1f2480f2cc0f2480f2ac8f20f5cc1f2410f2ac8} signcode@
  {~decimal~660f57d2660f2ec2741fc6072e48ffc7f20f59c1f20f2cc0f20f2ad8f20f5cc30430aa660f2ec275e7} decimal@ } fraction$
{ {Print the sign, extract decimal digits backwards in scratch below rsp,
   then copy into the output buffer. No calls while scratch is live.} //
  {4885c07909c6072d48ffc748f7d84889e641b80a000000} signcode@
  {31d249f7f080c23048ffce88164885c075ee4889e14829f1f3a4} decimal@

  withfraction~ 1 == fraction.? // } digitscode$
{ {e80900000031ffb83c0000000f05} finish@
  {write(1, rsp+8, used). Account for the return address, retry EINTR and
   short writes, exit 1 on other errors, reset rdi after draining.} //
  {4889fa4829e2488d7424084883ea08bf01000000} flush@
  {b8010000000f054883f8fc74f34885c07e0e4801c64829c275e6488d7c2408c3bf01000000b83c0000000f05} retry@
  {~init~~work~~signcode~~decimal~~advance~~finish~~flush~~retry~} image@
  {~image~} codes l {~image~} chars #s chars~ 2 / =~ sizes l } writecode$
{ digitscode. writecode. } printcode$
{ {~kernel~4883ec204889e766c7070a204883c702} init@
  {} work@ {} advance@ } scalarinit$
{ {~kernel~} codes l {~kernel~} chars #s chars~ 2 / =~ sizes l } armcode$
{Both arms leave a result in rax. Skip the second arm after the first,
 then share one conversion, write and exit sequence.} //
{ rightsize~ value# le. {~left~e9~hex~} left@
  leftsize~ 5 + =~ leftsize# } joinjump$
{ {~test~~left~~right~} kernel@ scalarinit.
  shared~ 1 >> 1 withfraction#? //
  fields pos~ denominator [l]
  printcode. } joinedprint$
{The left operand runs first. Keep its raw and adjusted values in r10
 and r11 until the next pair. No syscalls occur between these blocks.} //
{ sizes -l // codes -l {~$~~kernel~} kernel@ {4939c3} compare@ } paircmp$
{The integer fold stays in rax. Preserve source order and round once
 per operation in xmm0. Literal bits arrive in target byte order.} //
{ fields pos~ operandbits [l] pos;
  {~fpcode~48ba~operandbits~66480f6eca} fpcode@ } fpload$
{ fields pos~ mathop [l] pos; fpload.
  {add 58 sub 5c mul 59 div 5e} {~mathop~} bad ?) opcode@
  {~fpcode~f20f~opcode~c1} fpcode@ } fpstep$
{ {66480f6ec0} fpcode@ fields pos~ fpcount [l] pos; } fpbits$
{ {f2480f2ac0} fpcode@ fields pos~ fpcount [l] pos;
  {~fpcount~} bits = fpbits.? //
  fpcount~ fpstep &&& } fpmath$
{Ordered comparisons. Reverse the operands for gt and ge so NaN
 always takes the false arm. Test only the low scalar mask bit.} //
{ pos; fpmath. fpload.
  {eq c100660f50d0 lt c101660f50d0 le c102660f50d0 gt c801660f50d1 ge c802660f50d1} {~predicate~} bad ?) mask@
  {84} jump@ {~fpcode~f20fc2~mask~f6c201} compare@ } floatcmp$
{Shortest decimal conversion from tools/llvm/decimal.S. The integration
 check compares these position-independent bytes with the assembly.} //
{ fpmath. {~kernel~~fpcode~} init@
  {4881ec8001000066c704240a20488d7c240266480f7ec04889c248d1e27508b030aae98f0200004889d148c1e93548c1e20b48c1ea0c81f9ff070000750c4885d27407b84e614e00eb154885c07903b02daa81f9ff070000750eb8696e6600ab48ffcfe94e0200004989ff4881ec000300004889e54889e74189c831c0b960000000f348abc6859000000004c6852001000002c685b0010000024585c074184885d2750c4183f8017406fe8d20010000480fbaea34eb0341ffc04189d64183e60148c1e202488955004181e833040000bb02000000741f780ce86901000041ffc875f6eb11488db590000000e87101000041ffc075efbb0a0000004531e4e8800100007211488db590000000e85101000041ffc4ebe8e82c01000041ffcce86001000072f14c8dadd002000041c6450030e84d01000072154889ef488db590000000e85801000041fe4500ebe449ffc5488dbd40020000488db590000000b912000000f348a5488dbd400200004889eee82a0100004889ee488dbd20010000e809010000410f92c00f94c04108c04585f674034130c0488db540020000488dbdb0010000e8e4000000721677054585f6740f4584c07545e88b000000e96bffffff4584c074114889ee488dbd40020000e8b80000007225488d85d002000041fe45ff41807dff39761349ffcd4939c575ed41ffc441c645003149ffc54c89ff488db5d00200004585e4791466b8302e66abb9ffffffff4429e1b030f3aaeb0ea44c39ee741241ffcc79f5b02eaa4c89e94829f1f3a4eb074489e1b030f3aa4881c400030000eb6f4889eee813000000488db520010000e807000000488db5b0010000b91200000031ff488b0648f7e34801f84883d2004889d74889064883c608e2e7c34889ee488dbd90000000b912000000488b44cef8483b44cff8e1f4c3b912000000f8488b06481907488d7608488d7f08e2f0c3} decimal@
  {} work@ {} signcode@ {} advance@ writecode. } realprint$
{ {Signed comparisons, including two live reductions.} //
  fields pos~ predicate [l] pos;
  {eq 85 lt 8d gt 8e le 8f ge 8c} {~predicate~} bad ?) jump@
  fields pos~ bound [l] pos; fields pos~ shared [l]
  {~bound~} argc = {4c39f0} compare@? //
  {~bound~} pair = paircmp.? //
  {~bound~} fp = floatcmp.? //
  {argc 0 pair 0 fp 0} {~bound~} 1 ?) 1 == signedcmp.? //
  sizes -l $~ rightsize# codes -l {~$~} right@
  sizes -l $~ leftsize# codes -l {~$~} left@
  shared~ 0 >> joinjump.? //
  {~kernel~~compare~} test@ {~test~} chars #s chars~ 2 / =~ width#
  far.
  shared~ 0 >> joinedprint.? //
  shared~ 0 >> <-? //
  {~test~~left~~right~} codes l
  leftsize~ rightsize~ + =~ width~ + =~ sizes l } guardfold$
{ fpmath. {~kernel~~fpcode~660f28d8} kernel@ armcode. } fpleft$
{ fpmath. fields pos~ mathop [l]
  {add 58 sub 5c mul 59 div 5e} {~mathop~} bad ?) opcode@
  sizes -l // codes -l {~$~~kernel~~fpcode~f20f~opcode~d866480f7ed8} kernel@
  armcode. } fpright$
{ compute.
  {~op~} {loop} = postfold.! //
  {~op~} {fpleft} = fpleft.? // {~op~} {fpleft} = <-? //
  {~op~} {fpright} = fpright.? // {~op~} {fpright} = <-? //
  {~op~} {lhs} = {~kernel~4989da4989c3} kernel@? //
  {~op~} {lhs} = armcode.? //
  {~op~} {lhs} = <-? //
  {~op~} {arm} = armcode.? //
  {~op~} {arm} = <-? //
  {~op~} {guard} = guardfold.? //
  {~op~} {guard} = <-? //
  {~op~} real = realprint.? //
  {~op~} real = <-? //
  fields pos~ denominator [l]
  scalarinit. printcode. } scalar$
{ {Branch over the body for zero elements. Jump back after each batch.
   Measure the actual conversion sequence for integer and decimal lists.} //
  {~work~~signcode~~decimal~} chars #s chars~ 2 / =~ 30 + =~ span#
  span~ value# le. {~hex~} skip@
  4294967296 span~ - =~ value# le. {~hex~} back@
  {Reserve 4 KiB. Begin a printed line with newline and space.} //
  {4c8b342449ffce~setup~4531e44881ec001000004889e766b80a2066ab4d85ed0f84~skip~} init@
  {Count, space between items, flush every 128. At most 20 bytes per item including a space.} //
  {49ffc44d39ec7416c6072048ffc741f6c47f7505e813000000e9~back~} advance@
  writecode. } streambody$
{ fields pos~ denominator [l] digitscode. streambody. } stream$
{Keep the input frame in r14 and the row arena in r15. Offset and
 stride are in four-byte words. The source pointer rsi survives address
 calculation until the next store.} //
{ fields pos~ baseword [l] pos; baseword~ 4 * =~ value# le. {~hex~} basebytes@ } rowbase$
{ fields pos~ rowlength [l] pos;
  {c0 08 c1 10 c2 18 c3 20 c4 28 c5 30 c6 38 c7 40} {~rowlength~} fixed ?) countslot@
  {~countslot~} fixed = {~setup~4d8b6e~countslot~} setup@! //
  {~countslot~} fixed = <-! //
  rowlength~ value# le.
  {~setup~41bd~hex~} setup@ } rowlengthcode$
{ fields pos~ slot [l] pos; fields pos~ delta [l] pos;
  delta~ 4294967296 % =~ value# le.
  {0 08 1 10 2 18 3 20 4 28 5 30 6 38 7 40 8 88 9 90 10 98 11 a0 12 a8 13 b0 14 b8 15 c0 16 00} {~slot~} bad ?) where@
  {498b86~where~0000004805~hex~} loadindex@
  slot~ 17 == {48c7c0~hex~} loadindex@? //
  slot~ 18 == {58} loadindex@? //
  {r12 counts forward. The reverse pair cursor starts at twice the
   remaining iteration count in r8 and visits target before label.} //
  slot~ 19 == {4c89e0} loadindex@? //
  slot~ 20 == {4b8d04004805~hex~} loadindex@? //
  {~setup~~loadindex~} setup@ } rowindex$
{ rowlengthcode. rowindex.
  fields pos~ stride [l] pos; stride~ 4294967296 % =~ value# le. {~hex~} stepbytes@ } address$
{ {~setup~4885c079034c01e84c39e8} setup@ } normalizeindex$
{ {~setup~498db7~basebytes~} setup@ } pointrow$
{Normalize once and compare unsigned. A miss leaves rsi pointing to
 the saved destination. A missed store skips the entire copy.} //
{ normalizeindex. {~basebytes~} sourcebase@ rowbase. pointrow.
  {~setup~730f4869c0~stepbytes~498db487~sourcebase~} setup@ } selectrow$
{ normalizeindex.
  {~setup~73164869c0~stepbytes~498dbc87~basebytes~b9~stepbytes~f3a5} setup@ } storerow$
{Clamp a counted fill to the row length before rep stosd.} //
{ {~setup~4c39e8490f47c54889c1498dbf~basebytes~b8~stepbytes~f3ab} setup@ } fillrow$
{Save the enclosing counter and remaining count around a nested row loop.} //
{ rowindex. {~setup~415041544989c04531e44d85c00f84} rowprefixes l {} setup@ } beginrow$
{Include the increment, decrement and long back edge in both displacements.} //
{ {~setup~49ffc449ffc80f85} bodycode@
  {~bodycode~} chars #s chars~ 2 / =~ 4 + =~ span#
  span~ value# le. {~hex~} skip@
  4294967296 span~ - =~ value# le.
  rowprefixes -l {~$~~skip~~bodycode~~hex~415c4158} setup@ } endrow$
{Copy only the live cells from the immutable input frame.
 Each line has an independent count and a 128 KiB slice.} //
{ fields pos~ sourceid [l] pos;
  sourceid~ 8 * =~ 8 + =~ value# le. {~hex~} sourcecount@
  sourceid~ 131072 * =~ 208 + =~ value# le.
  {~setup~498b8e~sourcecount~498db6~hex~498dbf~basebytes~f3a5} setup@ } copycolumn$
{Store eax at base plus four times the checked reader index in r12.} //
{ rowindex. {~setup~438984a7~basebytes~} setup@ } seedrow$
{Bound the number of retained rows before reading any of them.} //
{ rowlengthcode. fields pos~ rowbound [l] pos; rowbound~ value# le.
  {~setup~4181fd~hex~760cbf02000000b83c0000000f05} setup@ } capacity$
{Check the current field count. On success point at the decoded
 column in slot seven. The normal checked store copies it into the table.} //
{ fields pos~ rowbound [l] pos; rowbound~ value# le. {~hex~} expectedwidth@
  fields pos~ rcword [l] pos; fields pos~ length [l] pos;
  fields pos~ payload [l] pos; exitcode. exitsize~ value# le.
  {~setup~49817e40~expectedwidth~0f84~hex~~finish~498db6d0000e00} setup@ } checkrow$
{Use the decimal slot for the leading width line. Reject zero,
 overflow and widths over 256 before multiplying by the row count.} //
{ fields pos~ widthslot [l] pos; widthslot~ 8 * =~ 136 + =~ value# le.
  {~setup~418b8e~hex~} setup@ } loadwidth$
{ rowlengthcode. loadwidth.
  {~setup~8d41ff3dff000000770c410fafcd81f900000800760cbf02000000b83c0000000f05} setup@ } bounds$
{Check the decoded row before copying ecx words at row index r12.} //
{ loadwidth. fields pos~ rcword [l] pos; fields pos~ length [l] pos;
  fields pos~ payload [l] pos; exitcode. exitsize~ value# le.
  {~setup~41394e400f84~hex~~finish~4489e00fafc1498dbc87~basebytes~498db6d0000e00f3a5} setup@ } retain$
{Normalize the saved row and column independently. The fallback
 pointer survives either miss. Only multiply after both bounds checks.} //
{ rowlengthcode. rowindex. {~setup~5a} setup@ loadwidth.
  {~basebytes~} tablebase@ rowbase. pointrow.
  {~setup~4885d279034c01ea4c39ea731a4885c079034801c84839c8730d0fafd101d0498db487~tablebase~} setup@ } cell$
{The saved key goes in edx. Start at the signed head in eax. A missing
 key cell reads as zero. Each proven sibling is smaller than the current
 index, so the backward jump must reach a match or the -1 sentinel.} //
{ {~basebytes~} keybase@ rowlengthcode. rowbase. {~basebytes~} linkbase@
  {~setup~5a8b0685c0781d31c94439e87308418b8c87~keybase~} setup@
  {~setup~39d1740a418b8487~linkbase~ebdf} setup@
  rowbase. pointrow. {~setup~8906} setup@ } seekgroup$
{Compare retained signed rows in order. Normalize the query index and
 reject misses before multiplying by the checked width. Save ecx around
 repe cmpsd so a collision can retry the entire row at the older link.} //
{ {~basebytes~} keybase@ rowlengthcode. loadwidth. rowbase. {~basebytes~} linkbase@
  {~setup~5a8b064885d279034c01ea4c39ea73300fafd1498d9497~keybase~} setup@
  {~setup~4439e8732089c60faff1498db4b7~keybase~514889d7f3a759740f} setup@
  {~setup~418b8487~linkbase~ebdbb8ffffffff} setup@
  rowbase. pointrow. {~setup~8906} setup@ } seekrow$
{ {5a585939c8} compareCells@   {pop rdx, rax, rcx and compare eax with ecx} //
  {750b} skipUpdate@           {jump over the update when unequal} //
  {8b02ff02} advance@          {load the ordinal and increment its cell} //
  {894204488d7204} snapshot@   {copy eax to the next word and point rsi at it} //
  {~setup~~compareCells~~skipUpdate~~advance~~snapshot~} setup@ } picknext$
{The enclosing count in r13 is positive. Use signed 64-bit arithmetic
 through division and normalize a negative remainder into the row.} //
{ stride~ 4294967296 % =~ value# le.
  {584869c0~hex~} scaleCell@      {pop rax and multiply by the signed stride} //
  {48630e4801c8} addCell@         {sign extend the second cell and add it} //
  {~scaleCell~~addCell~} numerator@ } twoCells$
{ fields pos~ stride [l] pos; twoCells.
  {~setup~~numerator~50} setup@ } sumcell$
{ rowlengthcode. fields pos~ stride [l] pos;
  {486306} numerator@             {sign extend one signed cell to rax} //
  {~stride~} single = twoCells.! //
  {489949f7fd} divideCell@        {cqo and idiv r13} //
  {4885d279034c01ea} normalize@  {add r13 to rdx only if negative} //
  {~setup~~numerator~~divideCell~~normalize~52} setup@ } wrapindex$
{ fields pos~ kind [l] pos; rowbase.
  {~kind~} bounds = bounds.? //
  {~kind~} retain = retain.? //
  {~kind~} rowid = rowindex.? // {~kind~} rowid = {~setup~50} setup@? //
  {~kind~} cell = cell.? //
  {~kind~} capacity = capacity.? //
  {~kind~} checkrow = checkrow.? //
  {Call the saved reader entry at frame offset 200.} //
  {~kind~} nextline = {~setup~41ff96c8000000} setup@? //
  {~kind~} seed = seedrow.? //
  {~kind~} copycolumn = copycolumn.? //
  {~kind~} begin = beginrow.? //
  {~kind~} end = endrow.? //
  {~kind~} point = pointrow.? //
  {Save the true pointer. Pop it and both signed cells after computing
   the false pointer in rsi. Select the true pointer on equality.} //
  {~kind~} seekrow = seekrow.? //
  {~kind~} seekgroup = seekgroup.? //
  {~kind~} hold = {~setup~56} setup@? //
  {On equality return the old ordinal, then increment its private cell.
   The false pointer in rsi stays live on a miss. The second word is a
   snapshot for the following store, independent of the counter.} //
  {Each intermediate sum replaces the saved accumulator on the stack.} //
  {~kind~} sumcell = sumcell.? //
  {~kind~} wrapindex = wrapindex.? //
  {~kind~} picknext = picknext.? //
  {~kind~} pickeq = {~setup~5a585939c8480f44f2} setup@? //
  {~kind~} save = {~setup~48630650} setup@? //
  {bounds 1 retain 1 rowid 1 cell 1 capacity 1 checkrow 1 nextline 1 seed 1 copycolumn 1 point 1 seekrow 1 seekgroup 1 hold 1 sumcell 1 wrapindex 1 picknext 1 pickeq 1 save 1 begin 1 end 1} {~kind~} 0 ?) 0 == address.? //
  {~kind~} select = selectrow.? //
  {~kind~} store = storerow.? //
  {~kind~} fill = fillrow.? // } rowop$
{ {438b04a7ab} work@ {} signcode@ {} decimal@ streambody. } packedstream$
{ fields 1 length [l] fields 2 data [l] fields 3 changes [l] 4 pos#
  length~ 0 == {} data@? //
  length~ value# le. {4989e641bd~hex~} setup@
  {~op~} rowmatrix = {~setup~4881ec00003100} setup@? //
  {~op~} rowcolumns = {~setup~4881ec00001100} setup@? //
  length~ 4 * =~ value# le.
  {~setup~4881ec~hex~4889e7e8~hex~~data~5e4489e9f3a54989e7} setup@
  changes~ rowop &&& fields pos~ action [l] pos; rowlengthcode.
  {~setup~4989f7} setup@
  {4b6304a7} work@ {~action~} numbers = stream.? //
  {~action~} packed = packedstream.? // } rowplan$
{A finite lane-local script choice. Both arms are checked pure integer
 arithmetic. Save the item in rdx, the selector in rcx, and the true
 result in r8. Select in rax without a dispatch or a data-dependent jump.} //
{ {eq 44 lt 4c gt 4f le 4e ge 4d} {~kind~} bad ?) cmov@
  operand~ 4294967296 % =~ value# le.
  {~work~4881f9~hex~490f~cmov~c0} work@ } selectvalue$
{ pending~ 1 == flushscale.? //
  {A nested choice owns rdx, rcx and r8 until its result is in rax.} //
  {~kind~} enter = {~work~52514150} work@? <-? //
  {~kind~} leave = {~work~4158595a} work@? <-? //
  {~kind~} original = {~work~4889c2~sourceitem~} work@? <-? //
  {~kind~} begin = {~work~4889c2} work@? <-? //
  {~kind~} yes = {~work~4889c14889d0} work@? <-? //
  {~kind~} no = {~work~4989c04889d0} work@? <-? //
  selectvalue. } boundary$
{ fields pos~ kind [l] pos; fields pos~ operand [l] pos;
  {add 1 sub 1 mul 1} {~kind~} 0 ?) simple#
  simple~ 1 == selectop.? // simple~ 0 == boundary.? // } lanestep$
{ fields pos~ totalops [l] pos; totalops~ opcount# } picklane$
{ {~mode~} sum = plansum.? //
  steps~ opcount# } plainlane$
{ 0 pending# opcount~ lanestep &&& pending~ 1 == flushscale.? // } emitlane$
{ fields 1 length [l] fields 2 data [l] fields 3 steps [l] fields 4 mode [l]
  {4d89f5} setup@ 3 size#
  {~length~} argc = fixed.! //
  {4c89e0} work@ 3 width#
  {~data~} range = literals.! //
  {~work~} sourceitem@ 5 pos# 0 method#
  {~steps~} pick = picklane.? // {~steps~} pick = plainlane.! //
  method~ 2 == emitlane.! //
  {~work~} chars #s chars~ 2 / =~ width#
  {~mode~} loop = stream.? //
  {~mode~} loop = scalar.! // } series$
{Print two signed results in source order. Reserve 64 bytes, then
 read the saved slots at rsp+72 and rsp+80.} //
{ fields 1 firstslot [l] fields 2 secondslot [l]
  {0 48000000 1 50000000 2 58000000 3 60000000 4 68000000 5 70000000 6 78000000 7 80000000 8 c8000000 9 d0000000 10 d8000000 11 e0000000 12 e8000000 13 f0000000 14 f8000000 15 00010000} {~firstslot~} bad ?) addrone@
  {0 48000000 1 50000000 2 58000000 3 60000000 4 68000000 5 70000000 6 78000000 7 80000000 8 c8000000 9 d0000000 10 d8000000 11 e0000000 12 e8000000 13 f0000000 14 f8000000 15 00010000} {~secondslot~} bad ?) addrtwo@
  digitscode.
  {4883ec404889e766c7070a204883c702488b8424~addrone~} init@
  {~signcode~~decimal~c6072048ffc7488b8424~addrtwo~} work@
  {} advance@ writecode. } duet$
{The optional last field points at pairs of signed weights. Keep the
 two totals in r14 and rbp until the continuation needs them. Inactive
 states have verified zero pairs, so accumulate without a stop branch.} //
{ fields 10 tableoffset [l] tableoffset~ value# le.
  {~prelude~4c8dab~hex~31ed~limitcheck~4539cc7333~transition~4b6344c5004901c64b6344c5044801c5ebc84883c420554156ff742410~continuation~} image@ } weights$
{Consume the stop bit with adc, avoiding a branch per match.
 Restore the stack and put argc on top of the count for the next block.} //
{ sizes -l // codes -l {~$~} continuation@
  {27} forward@ {d4} back@
  columns~ 0 == {23} forward@? {d8} back@? //
  {~prelude~~limitcheck~4539cc73~forward~~transition~4183d600eb~back~4883c4204156ff742408~continuation~} image@
  weighted~ 1 == weights.? //
  {~image~} chars #s chars~ 2 / =~ sizes l
  {~image~} codes l } tally$
{Route malformed input through the same failure arm as a short
 line. The sentinel offset exceeds the largest decoded input.} //
{ fields 11 rcword [l] fields 12 length [l] fields 13 payload [l]
  exitcode. } staticexit$
{ The scan reserves 32 bytes above the kernel argument count. } //
{ fields 11 factor [l] fields 12 bias [l]
  factor~ value# u8. {~hex~} multiplier@
  bias~ value# u8.
  {8b4424206bf8~multiplier~83c7~hex~b83c0000000f05} finish@
  17 exitsize# } dynamicexit$
{ dynamicexit. fields 13 length [l] fields 14 payload [l] prefixmessage. } messageexit$
{ fields 10 offsetword [l] offsetword~ 0 >> 1 weighted#? //
  {~tallymode~} handle = staticexit.? //
  {~tallymode~} failcode = dynamicexit.? //
  {~tallymode~} failmsg = messageexit.? //
  exitsize~ value# le.
  {0641bcffffffff} invalid@
  {4539cc0f86~hex~~finish~} limitcheck@ } handler$
{The input decoder reserves -1 in r12d for malformed hex. Test this
 before the unsigned bound check. Both exits are source-level leaves.} //
{ fields 10 offsetword [l] offsetword~ 0 >> 1 weighted#? //
  {0641bcffffffff} invalid@
  fields 11 rcword [l] fields 12 length [l] fields 15 payload [l]
  exitcode. exitsize~ value# le.
  {4183fcff0f85~hex~~finish~} malformedcheck@
  fields 13 rcword [l] fields 14 length [l] fields 16 payload [l]
  exitcode. exitsize~ value# le.
  {~malformedcheck~4539cc0f86~hex~~finish~} limitcheck@ } scanerrors$
{Byte scan. See tools/llvm/walk.S for register allocation and branch spans.
 The call skips the class map, packed rows and input, leaving their address.} //
{ fields 8 payload [l] {~payload~} chars #s chars~ 2 / =~ value# le.
  {e8~hex~~payload~} header@
  fields 1 parameter [l] parameter~ value# le. {~hex~} arg1@
  fields 2 parameter [l] parameter~ value# le. {~hex~} arg2@
  fields 3 parameter [l] parameter~ value# le. {~hex~} arg3@
  fields 5 parameter [l] parameter~ value# le. {~hex~} arg5@
  fields 6 parameter [l] parameter~ value# le. {~hex~} arg6@
  fields 7 parameter [l] parameter~ value# le. {~hex~} arg7@
  {Scale a state with one effective address when the row width allows it.
   Power-of-two strides above two use shl r8d, imm8.
   Precomputed row offsets omit this four-byte instruction.} //
  fields 6 columns [l]
  {2 478d0400 3 478d0440 4 41c1e002 5 478d0480 8 41c1e003 9 478d04c0
   16 41c1e004 32 41c1e005 64 41c1e006 128 41c1e007 256 41c1e008} {~columns~} 450fafc2 ?) stride@
  columns~ 0 == {} stride@? //
  {The optional tenth field requests a count followed by another
   compiled block. A custom handler carries a static exit leaf.} //
  fields fieldcount #l {} tallymode@
  fieldcount~ 10 >>= fields 9 tallymode [l]? //
  {034531c9} invalid@ {} limitcheck@ 0 weighted#
  fieldcount~ 11 == 1 weighted#? //
  {handle 1 failcode 1 failmsg 1} {~tallymode~} 0 ?) 1 == handler.? //
  {~tallymode~} scanerrors = scanerrors.? //
  {~tallymode~} checked = {0cbf01000000b83c0000000f05} invalid@? {4539cc760cbf01000000b83c0000000f05} limitcheck@? //
  {walk_input.S validates one hex line before exposing its decoded bytes.} //
  {41b9~arg5~4c8dbb~arg7~} inputcode@
  {~op~} livewalk = {4150b80900000031ffbe00000001ba0300000041ba2200000049c7c0ffffffff4531c90f054885c0790cbf01000000b83c0000000f0541584989c74881ec001000004889e6ba0010000041baffffffff31ed31c00f054883f8fc74f64885c0787a746e31c9440fb61c0e4180fb0a74614180fb0d744985ed754a4183eb304183fb0976124183cb204183eb314183fb0577324183c30a4585d2781b4181f90000000173204509da4788140f41ffc141baffffffffeb134589da41c1e204eb0a83cd01eb05bd02000000ffc139c17296eb8183fd0273054585d278~invalid~4881c400100000} inputcode@? //
  {Zero runs denotes a proven progress loop. Suppress the empty first
   iteration and return after printing the final advancing cursor.} //
  {} initial@ {41ffce758c} repeatcode@
  fields 3 runs [l]
  runs~ 0 == {4539cc7374} initial@? {4539cc728c} repeatcode@? //
  {~header~5b4883ec2041bc~arg1~41b8~arg2~41be~arg3~~inputcode~41ba~arg6~} prelude@
  {430fb6042741ffc40fb60403~stride~4401c0440fb7844300010000410fbaf00f} transition@
  fieldcount~ 10 >>= tally.? // fieldcount~ 10 >>= <-? //
  {~prelude~~initial~4539cc7323~transition~73d8488d742420b90a0000004489c0e8430000004489e0e83b00000048ffcec6060a488d5424204829f2bf01000000b8010000000f054883f8fc74f34885c07e0f4801c64829c275e6~repeatcode~31ffb83c0000000f0531d2f7f180c23048ffce881685c075f048ffcec60620c3} image@
  {~image~} chars #s chars~ 2 / =~ sizes l
  {~image~} codes l } walk$
{Read the requested lines into independent count and key slots.
 See tools/llvm/fields.S for the streaming decoder.} //
{ sizes -l // codes -l {~$~} continuation@
  fields 1 linecount [l] {1 01 2 02 3 03 4 04 5 05 6 06 7 07 8 08} {~linecount~} bad ?) lineshex@
  {00} maskflag@ {~op~} maskfields = {01} maskflag@? //
  {~op~} weightfields = {01} maskflag@? //
  {488b042441f7c50000010074074881ec008000004881ecd0000000488904244989e64881ec001000004889e631c931ff49c78688000000010001004531ff31ed49c74648ffffffff4531c04531c94531d2e90102000031c031ffba001000000f054883f8fc74ef4885c00f88f50100000f84fb0100004889c731c90fb6040effc183f80a0f84eb0100004983ff0873054388443e4849ffc783f80d745448ffc54c39fd750b83f82b75164983ff0174414c89fd41c7868800000000000100eb3183f83072eb83f83977e6418b968800000081fa01000100750231d26bd20a8d5402d081faffff000077c6418996880000004585d275653d800000000f829e0000003dc20000000f826e01000041ba0100000041bc8000000089c383e31f3de00000000f822f01000041ffc241bc0008000083e30f3df00000000f82180100003df40000000f873001000041ffc241bc0000010083e307e9fc0000002d8000000083f83f0f8711010000c1e30609c341ffca0f85e000000089d84439e00f82f80000003dffff10000f87ed0000008d900028ffff81faff0700000f86db00000083f8200f84ac0000008d50f783fa040f86a00000003d80000000724b3d850000000f848e0000003da00000000f84830000003d80160000747c8d9000e0ffff83fa0a76713d28200000746a3d2920000074633d2f200000745c3d5f20000074553d00300000744e4181fd01000100752c4585c9751b4981f800800000731283e83083f801770a42888404d0100000eb0cbf02000000b83c0000000f054585c9751749ffc04c89c048c1e820751941b901000000eb034531c94839f90f821bfeffffe9f1fdffffbf01000000b83c0000000f0531ff31c94585d274534181fd0100010074ac41c78688000000000001004531c031ed4885c97435807c0eff0a742e4839f9722031c031ffba001000000f054883f8fc74ea4885c078ab4889c7b9000000007409ffc1807c0eff0a75d24d8946084883fd087711741441c6442e48ffffc583fd0872f3eb0541c64648fe4983c6086641ffcd0f8535fdffff4881c400100000} reader@
  {~op~} weightfields = {488b04244881ec0000040041f7c50000010074074881ec008000004881ecd0000000488904244989e64881ec001000004889e631c931ff49c78688000000010001004531ff31ed49c74648ffffffff4531c04531c94531d2e99d02000031c031ffba001000000f054883f8fc74ef4885c00f88910200000f84970200004889c731c90fb6040effc183f80a0f84870200004983ff0873054388443e4849ffc783f80d745448ffc54c39fd750b83f82b75164983ff0174414c89fd41c7868800000000000100eb3183f83072eb83f83977e6418b968800000081fa01000100750231d26bd20a8d5402d081faffff000077c6418996880000004585d275653d800000000f829e0000003dc20000000f820a02000041ba0100000041bc8000000089c383e31f3de00000000f82cb01000041ffc241bc0008000083e30f3df00000000f82b40100003df40000000f87cc01000041ffc241bc0000010083e307e9980100002d8000000083f83f0f87ad010000c1e30609c341ffca0f857c01000089d84439e00f82940100003dffff10000f87890100008d900028ffff81faff0700000f867701000083f8200f843c0100008d50f783fa040f86300100003d8000000072673d850000000f841e0100003da00000000f84130100003d801600000f84080100008d9000e0ffff83fa0a0f86f90000003d282000000f84ee0000003d292000000f84e30000003d2f2000000f84d80000003d5f2000000f84cd0000003d003000000f84c20000004181fd0300010074080f879a000000eb244585c90f85830000004981f800800000737a83e83083f801777242888404d0100000eb744585c975224c3b842418100000735949ffc041b90200000083f82b747f83f82d750541ffc1eb7583e83083f809773941f7c1010000007402f7d84a8d94c4c8900000664183fd0274044883c2044183f90473084183c1028902eb416b1a0a700801d870048902eb34bf02000000b83c0000000f054585c9752349ffc04c89c048c1e820752541b901000000eb0f4183f90274d54183f90374cf4531c94839f90f827ffdffffe955fdffffbf01000000b83c0000000f0531ff31c94585d27455eba74181fd01000100749e41c78688000000000001004531c031ed4885c97435807c0eff0a742e4839f9722031c031ffba001000000f054883f8fc74ea4885c078a94889c7b9000000007409ffc1807c0eff0a75d24181fd0200010077224183f9020f8441ffffff4183f9030f8437ffffff4c3b8424181000000f8529ffffff4d8946084883fd087711741441c6442e48ffffc583fd0872f3eb0541c64648fe4983c6086641ffcd0f856cfcffff4881c400100000} reader@? //
  {488b04244881ec1010100041f7c50000010074074881ec008000004881ecd0000000488904244989e6498db6e0001000488d15b3030000498996c800000031c931ff49c78688000000010001004531ff31ed49c74648ffffffff4531c04531c94531d2e9ae02000031c031ffba001000000f054883f8fc74ef4885c00f88a20200000f84a80200004889c731c90fb6040effc183f80a0f84980200004983ff0873054388443e4849ffc783f80d745448ffc54c39fd750b83f82b75164983ff0174414c89fd41c7868800000000000100eb3183f83072eb83f83977e6418b968800000081fa01000100750231d26bd20a8d5402d081faffff000077c6418996880000004585d275653d800000000f829e0000003dc20000000f821b02000041ba0100000041bc8000000089c383e31f3de00000000f82dc01000041ffc241bc0008000083e30f3df00000000f82c50100003df40000000f87dd01000041ffc241bc0000010083e307e9a90100002d8000000083f83f0f87be010000c1e30609c341ffca0f858d01000089d84439e00f82a50100003dffff10000f879a0100008d900028ffff81faff0700000f868801000083f8200f844d0100008d50f783fa040f86410100003d8000000072673d850000000f842f0100003da00000000f84240100003d801600000f84190100008d9000e0ffff83fa0a0f860a0100003d282000000f84ff0000003d292000000f84f40000003d2f2000000f84e90000003d5f2000000f84de0000003d003000000f84d3000000eb2f4585c90f85a30000004981f8008000000f839600000083e83083f8010f878a00000042888404d0100000e9890000004585c9751f4981f800800000736f49ffc041b90200000083f82d750841ffc1e98d00000083e83083f809775141f7c1010000007402f7d84c89f24829f24881c2e000100048c1e20e4a8d9482ecffefff4801f24183f903750485c074204183f90473084183c1028902eb46833a00740d6b1a0a700801d870048902eb34bf02000000b83c0000000f054585c9752349ffc04c89c048c1e820752541b901000000eb0f4183f90274d54183f90374cf4531c94839f90f826efdffffe944fdffffbf01000000b83c0000000f0531ff31c94585d27455eba74181fd01000100749e41c78688000000000001004531c031ed4885c97435807c0eff0a742e4839f9722031c031ffba001000000f054883f8fc74ea4885c078a94889c7b9000000007409ffc1807c0eff0a75d24183f9020f844affffff4183f9030f8440ffffff4d8946084883fd087711741441c6442e48ffffc583fd0872f3eb0541c64648fe4983c6086641ffcd0f8572fcffff48894ef048897ef841f7c500000200742f415f415e415c4158c34150415441564157498db6e0001000488b4ef0488b7ef84983c63841bd01000200e932fcffff} columnreader@
  {~op~} columns = {~columnreader~} reader@? //
  {41bd~lineshex~00~maskflag~00~reader~~continuation~} image@
  {~image~} chars #s chars~ 2 / =~ sizes l
  {~image~} codes l } fieldcountcode$
{The selector already checked the width and mask length. Pass the
 selected stride in eax to the bounded writer in tools/llvm/unit_cells.S.} //
{ {31c0} load@ fields 1 form [l] {~form~} compact = {8b842490000000} load@! //
  {41bc0100000085c0440f44a424900000004c8b4424184c8d8c24d00000004881ec100003004889e766c7070a204883c702b90a000000488d74241031d2f7f180c23048ffce881685c075f0488d4c24104829f1f3a44c8d157a00000031c94531db66c7070a204883c702410fb60409c1e00f4409d866c1c808ba0400000066c1c00489c383e30f418a1c1a881f48ffc7ffca75ea4501e3ffc14c39c172c34889fa4889e64829f2bf01000000b8010000000f054883f8fc74f34885c07e0c4801c64829c275e631ffeb05bf01000000b83c0000000f0530313233343536373839616263646566} writer@
  {~form~} weighted = {41bc0100000085c0440f44a424900000004c8b4424184c8d8c24d00000004881ec000009004881ec100003004889e766c7070a204883c702b90a000000488d74241031d2f7f180c23048ffce881685c075f0488d4c24104829f1f3a44c8d15b700000031c94531db66c7070a204883c702410fb60409c1e00f4409d866c1c808ba0400000066c1c00489c383e30f418a1c1a881f48ffc7ffca75ea4501e3ffc14c39c172c3498db10080000066c7070a204883c702b9080000000fb60648ffc689c2c1e80483e20f418a0402418a141288078857014883c702ffc975dd49ffc875ca4889fa4889e64829f2bf01000000b8010000000f054883f8fc74f34885c07e0c4801c64829c275e631ffeb05bf01000000b83c0000000f0530313233343536373839616263646566} writer@? //
  {~load~~writer~} image@
  {~image~} chars #s chars~ 2 / =~ sizes l {~image~} codes l } unitcells$
{ row <_ {~row~} fields /l fields 0 op [l]
  {Acknowledge the row selection and diagnostic protocol before the image.
   Earlier assemblers silently ignore unknown operations.} //
  {~op~} elf7 = {s3elf7} >? //
  {~op~} elf6 = {s3elf6} >? //
  {~op~} elf5 = {s3elf5} >? //
  {~op~} elf4 = {s3elf4} >? //
  {~op~} elf3 = {s3elf3} >? //
  {~op~} elf2 = {s3elf2} >? //
  0 withfraction# {~op~} {binary64} = 1 withfraction#? //
  {~op~} {stream64} = 1 withfraction#? //
  {branch 1 linekey 1} {~op~} 0 ?) 1 == branch.? //
  {rowplan 1 rowloops 1 rowcolumns 1 rowmatrix 1} {~op~} 0 ?) 1 == rowplan.? //
  {~op~} {leaf} = leaf.? //
  {~op~} {duet} = duet.? //
  {fields 1 columns 1 maskfields 1 weightfields 1} {~op~} 0 ?) 1 == fieldcountcode.? //
  {~op~} unitcells = unitcells.? //
  {walk 1 livewalk 1} {~op~} 0 ?) 1 == walk.? //
  {loop 1 post 1 real 1 fpleft 1 fpright 1 arm 1 lhs 1 guard 1 binary64 1 stream64 1} {~op~} 0 ?) 1 == series.? //
  {~op~} {affine} = affine.? //
} link$
count <_ count~ link &&&
sizes depth #l depth~ 1 == 1 <--! //
sizes 0 length [l] codes 0 code [l]
length~ 120 + =~ value# le.
{7f454c4602010100000000000000000002003e00010000007800400000000000} >
{4000000000000000000000000000000000000000400038000100000000000000} >
{0100000005000000000000000000000000004000000000000000400000000000} >
{~hex~00000000~hex~000000000010000000000000} >
{~code~} >
