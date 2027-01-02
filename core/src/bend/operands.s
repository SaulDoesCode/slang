{Loop operands. Source bytes occupy the first sourceLength cells of
 chars. The remaining records hold the shared command and reserved
 vocabulary. Each record has a signed code, a width and its bytes.
 Compare names in place so the reader never constructs executable text.} //
{ {unsupported loop operand} > 2 <-- } invalid$
{ bucket~ tableSize~ eq <-? //
  -1 -1 -1 -1 -1 -1 -1 -1 heads l
  bucket~ 8 add bucket# initialize.. } initialize$
{ right~ left~ sub width#
  width~ 1 lt invalid.? //
  chars left~ first [l]
  right~ dec finalIndex#
  chars finalIndex~ last [l] } bounds$

{Chain equal hashes. Only an exact byte match can reuse a slot.
 The first half holds names and reserved stems. The second holds
 commands with codes below minus one. The same spelling can be
 both a command and a numeric binding.} //
{ left~ inc :next# chars :next~ :second [l]
  seed~ 31 mul :second~ add seed# } mixSecond$
{ first~ 31 mul last~ add seed#
  width~ 1 gt mixSecond.? //
  seed~ 31 mul width~ add seed#
  seed~ bucketCount~ mod wantCommand~ bucketCount~ mul add bucket# } hash$
{ offsets size #l
  heads bucket~ head [l] head~ links l
  size~ heads bucket~ l=
  left~ offsets l width~ widths l code~ codes l } enter$
{ position~ extent~ eq <-? //
  chars position~ tokenCode [l] position;
  chars position~ tokenWidth [l] position;
  position~ left# left~ tokenWidth~ add right#
  bounds. tokenCode~ -1 lt {1} {0} if wantCommand# hash. tokenCode~ code# enter.
  right~ position# vocabulary.. } vocabulary$
{ offset~ width~ eq <-? //
  left~ offset~ add here#
  origin~ offset~ add there#
  chars here~ a [l] chars there~ b [l]
  a~ b~ eq <-! //
  offset; compare.. } compare$
{ widths probe~ otherWidth [l]
  width~ otherWidth~ eq <-! //
  offsets probe~ origin [l]
  0 offset# compare.
  offset~ width~ eq <-! //
  candidate~ code# } match$
{ probe~ 0 lt <-? //
  codes probe~ candidate [l] match.
  code~ 0 eq <-! //
  links probe~ earlier [l] earlier~ probe# lookup.. } lookup$
{ hash. heads bucket~ chain [l] chain~ probe#
  0 code# lookup. } find$

{Names are scoped to this compilation. Slot zero is never allocated.} //
{ nextSlot~ slotLimit~ ge invalid.? //
  nextSlot~ code# enter. nextSlot; } allocate$
{ index~ 2 add third#
  third~ right~ ge <-? //
  chars third~ closing [l] closing~ 168 eq <-! //
  index~ inc middle#
  chars middle~ continuation [l] continuation~ 159 eq invalid.? // } angleCheck$
{ index~ right~ eq <-? //
  chars index~ character [l]
  character~ tilde~ eq invalid.? //
  character~ openBrace~ eq invalid.? //
  character~ apostrophe~ eq invalid.? //
  character~ 226 eq angleCheck.? //
  index; checkName.. } checkName$
{Only the allocating occurrence needs a full syntax check.
 Reuse requires the same width and every byte to match.} //
{ left~ index# checkName. allocate. } newName$
{ scoped~ 0 eq invalid.? //
  1 explicitLocal# left; bounds. first~ colon~ eq invalid.? // } localPrefix$
{ bounds.
  first~ colon~ eq localPrefix.? //
  first~ escape~ eq invalid.? //
  0 wantCommand# find.
  code~ -1 eq invalid.? //
  code~ 0 eq newName.? //
  code~ argument# } intern$
{ right~ dec right# bounds. } shorten$
{ shorten. intern. } stem$

{Accumulate negative digits so the smallest signed integer fits.
 Canonical integer spelling has no leading zero or negative zero.} //
{ digit~ 8 gt invalid.? // } lastDigit$
{ digitPos; } skipSign$
{ literalTag~ kind# } signedValue$
{ width~ 1 eq <-? //
  invalid. } leadingZero$
{ digitPos~ right~ eq <-? //
  chars digitPos~ digitChar [l]
  digitChar~ zero~ lt <-? //
  digitChar~ nine~ gt <-? //
  digitPos; digits.. } digits$
{ digitPos~ right~ eq <-? //
  chars digitPos~ digitChar [l]
  digitChar~ zero~ sub digit#
  number~ decimalFloor~ lt invalid.? //
  number~ decimalFloor~ eq lastDigit.? //
  number~ 10 mul number#
  number~ digit~ sub number#
  digitPos; decimal.. } decimal$
{ digitPos~ right~ eq <-? //
  chars digitPos~ leading [l]
  leading~ zero~ eq leadingZero.? //
  digitPos~ beginDigits# digits.
  digitPos~ right~ eq <-! //
  beginDigits~ digitPos# 0 number# decimal.
  number~ argument#
  first~ minus~ eq signedValue.? //
  first~ minus~ eq <-? //
  number~ -2147483648 eq invalid.? //
  0 number~ sub argument# literalTag~ kind# } parseNumber$
{ nameTag~ kind# intern.
  left~ digitPos#
  first~ minus~ eq skipSign.? //
  parseNumber. } plain$

{Classify suffixes only after checking whole command spellings.} //
{ tailTag~ kind# shorten. } tailCall$
{ first~ less~ eq <-! //
  last~ minus~ eq <-! //
  1 returning# } returnCheck$
{ yesTag~ kind# } yesTagSet$
{ noTag~ kind# } noTagSet$
{ loadTag~ kind# } loadSet$
{ storeTag~ kind# } storeSet$
{ incrementTag~ kind# } incrementSet$
{ decrementTag~ kind# } decrementSet$
{ commandTag~ kind# -2 code~ sub argument# } commandSet$
{ callTag~ kind# shorten.
  last~ dot~ eq tailCall.? //
  intern. } dotted$
{ incNoTag~ kind# } unlessIncrement$
{ incYesTag~ kind# } thenIncrement$
{ scoped~ 0 eq invalid.? //
  kind~ noTag~ eq unlessIncrement.? //
  kind~ yesTag~ eq thenIncrement.? //
  stem. } conditionalIncrement$
{ kind~ yesTag~ eq {passYesTag~} {passNoTag~} if kind#
  shorten. last~ dot~ eq invalid.? // } guardedPass$
{ shorten.
  width~ 2 eq returnCheck.? //
  returning~ 1 eq <-? //
  last~ semicolon~ eq conditionalIncrement.? //
  kind~ incYesTag~ eq <-? //
  kind~ incNoTag~ eq <-? //
  last~ dot~ eq invalid.! //
  shorten. last~ dot~ eq guardedPass.? //
  intern. } conditional$
{ 0 returning# 0 argument#
  last~ question~ eq yesTagSet.? //
  last~ bang~ eq noTagSet.? //
  conditional. } guard$
{ first~ equals~ eq <-! //
  last~ tilde~ eq <-! //
  resultTag~ kind# 0 argument# } resultCheck$
{ width~ 2 eq resultCheck.? //
  kind~ resultTag~ eq <-? //
  1 wantCommand# find.
  code~ -1 lt commandSet.? //
  code~ -1 lt <-? //
  last~ dollar~ eq invalid.? //
  last~ atSign~ eq invalid.? //
  last~ grave~ eq invalid.? //
  last~ dot~ eq dotted.? //
  kind~ 0 eq <-! //
  last~ question~ eq guard.? //
  kind~ 0 eq <-! //
  last~ bang~ eq guard.? //
  kind~ 0 eq <-! //
  last~ tilde~ eq loadSet.? //
  last~ pound~ eq storeSet.? //
  last~ semicolon~ eq incrementSet.? //
  last~ colon~ eq decrementSet.? //
  kind~ 0 eq plain.? //
  kind~ nameTag~ eq <-? //
  kind~ literalTag~ eq <-? //
  stem. } classify$

{Collect the outer scope before reading script bodies. A quotation
 looks ahead by one token to distinguish comments and definitions.} //
{ nextspan. start~ length~ eq <-? //
  start~ starts l pos~ ends l scan.. } scan$
{ starts l- ends l- scan.
  starts count #l 0 cursor# } collect$
{ starts cursor~ low [l] ends cursor~ high [l]
  low~ left# high~ right# bounds. } fetch$
{ nested~ 1 eq invalid.? //
  started~ 1 eq invalid.? //
  stem. beginTag~ kind#
  inner~ bodies l limit~ limits l } definition$
{ first~ slash~ eq <-! //
  last~ slash~ eq <-! //
  1 comment# } commentCheck$
{ fetch. 0 comment#
  width~ 2 eq commentCheck.? //
  comment~ 1 eq <-? //
  last~ dollar~ eq definition.? //
  kind~ beginTag~ eq <-? //
  cursor~ dec cursor# } following$
{ last~ tilde~ eq invalid.! //
  left; right~ dec right#
  intern. interpolateTag~ kind# } interpolation$
{ index~ right~ eq <-? //
  chars index~ mark [l]
  mark~ tilde~ eq invalid.? //
  index; checkText.. } checkText$
{ first~ tilde~ eq interpolation.? //
  kind~ interpolateTag~ eq <-? //
  left~ index# checkText. } braceText$
{ left~ index# checkText. } rawText$
{ quoteChar~ apostrophe~ eq rawText.? // } nestedText$
{ textTag~ kind# inner~ argument# } emptyText$
{ inner~ limit~ eq emptyText.? //
  inner~ limit~ eq <-? //
  inner~ left# limit~ right# bounds.
  quoteChar~ openBrace~ eq braceText.? //
  kind~ interpolateTag~ eq <-? //
  nested~ 1 eq nestedText.? //
  width~ literalLimit~ gt invalid.? //
  textTag~ width~ add kind# left~ argument# } literal$
{ cursor~ dec cursor# } restore$
{ first~ quoteChar#
  left~ inc inner# right~ dec limit#
  cursor;
  cursor~ count~ lt following.? //
  cursor~ count~ eq restore.? //
  kind~ beginTag~ eq <-? //
  comment~ 1 eq <-? //
  literal. } quotation$
{ kind~ tape l argument~ tape l } recordPair$
{ previousOperand~ yesTag~ eq {1} {plainGuard~} if plainGuard# } guardPair$
{ previousOperand~ textTag~ ge {1} {typedPlain~} if typedPlain# } checkQuotedList$
{ kind~ 0 eq <-? //
  kind~ noTag~ eq guardPair.? //
  kind~ nameTag~ eq checkQuotedList.? //
  kind~ previousOperand#
  nested~ 1 eq recordPair.? //
  nested~ 1 eq <-? //
  kind~ kinds l argument~ arguments l
  kind~ beginTag~ eq <-? //
  1 started# } record$
{ 0 ordinary# } skipClassify$
{ cursor~ count~ ge <-? //
  fetch. 0 kind# 0 comment# 1 ordinary#
  first~ quoteType#
  quoteType~ openBrace~ eq quotation.? //
  quoteType~ apostrophe~ eq quotation.? //
  quoteType~ openBrace~ eq skipClassify.? //
  quoteType~ apostrophe~ eq skipClassify.? //
  ordinary~ 1 eq classify.? //
  record. cursor; readscope.. } readscope$
{ bodies body~ from [l] limits body~ to [l]
  from~ pos# to~ length#
  collect. readscope. endTag~ tape l 0 tape l
  body; } expand$
{ item~ total~ eq <-? //
  kinds item~ tag [l] arguments item~ itemValue [l]
  tag~ tape l itemValue~ tape l
  tag~ beginTag~ eq expand.? //
  item; emitrows.. } emitrows$

{Record tags for the numeric stage protocol. Text encodes its
 width in the tag and its source offset in the second field.} //
{ 0 scoped# 0 typedPlain# 0 plainGuard# 0 previousOperand# 145 freshTag# 146 incYesTag# 147 incNoTag# 148 suffixTag# 149 parameterTag# 150 popTag# 151 memoryTag#
  152 branchTag# 153 alternativeTag# 154 joinTag# 155 repeatTag# 156 liveUnlessTag# 157 iteratorExitTag#
  158 minimumTag# 159 maximumTag# 160 startLineTag# 161 printItemTag# 162 lineConditionTag# 163 skipItemTag#
  164 passYesTag# 165 passNoTag# 166 walkStepTag# 167 countedTag# 168 finalOrdinalTag# 169 captureTag# 170 quotientTag#
  171 rowJoinTag# 172 assignIfTag# 173 assignUnlessTag# 174 decrementTag#
  175 scaledReadTag# 176 scaledStoreTag# 177 scaledPrintTag# 178 scaledItemTag#
  179 realStartTag# 180 realReadTag# 181 realStoreTag# 182 realPrintTag#
  183 realLiteralTag# 184 realRightTag# 185 realMathTag# 186 realTestTag#
  187 realAppendTag# 188 realSumTag#
  189 realCopyTag# 190 realWriteTag# 191 realJoinTag# 192 promoteTag#
  193 memoryIfTag# 194 memoryUnlessTag#
  1 nameTag#    2 literalTag#   3 commandTag#  4 resultTag#
  5 loadTag#    6 storeTag#     7 incrementTag#
  8 callTag#    9 tailTag#     10 yesTag#     11 noTag#
  12 beginTag# 13 endTag#      14 interpolateTag#  16 textTag#
  {ASCII punctuation and decimal digits.} //
  35 pound#      36 dollar#   38 ampersand# 39 apostrophe#  45 minus#
  46 dot#        47 slash#    48 zero#        57 nine#
  58 colon#      59 semicolon# 60 less#       61 equals#
  63 question#   33 bang#     64 atSign#      92 escape#
  96 grave#     123 openBrace# 126 tilde#
  -214748364 decimalFloor#
  16384 slotLimit# 128 literalLimit#
  2048 bucketCount# bucketCount~ 2 mul tableSize# 0 bucket# initialize. } prepareOperands$
{ firstSlot~ nextSlot# chars extent #l
  sourceLength~ position# vocabulary. } loadVocabulary$
{ readscope. kinds total #l 0 item# 0 body# 1 nested# emitrows. } ordinaryRecords$
{ 0 pos# sourceLength~ length# 0 nested# 0 started#
  collect. ordinaryRecords. } ordinarySource$
{ loadVocabulary. ordinarySource. } parseSource$
{ prepareOperands.
  inputLength <_ reservedCount <_
  inputLength~ sourceLength# reservedCount~ firstSlot#
  line <_ {~line~} chars /l } readOperandInput$
{ readOperandInput. parseSource. } readOperands$
