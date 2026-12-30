{Loop operands. Source bytes occupy the first sourceLength cells of
 chars. The remaining records hold the shared command and reserved
 vocabulary. Each record has a signed code, a width and its bytes.
 Compare names in place so the reader never constructs executable text.} //
{ {unsupported loop operand} > 2 <-- } invalid$
{ bucket~ bucketCount~ == <-? //
  -1 heads l bucket; initialize.. } initialize$
{ right~ left~ - =~ width#
  width~ 1 << invalid.? //
  chars left~ first [l]
  right~ 1 - =~ finalIndex#
  chars finalIndex~ last [l] } bounds$

{Chain equal hashes. Only an exact byte match can reuse a slot.
 Commands have codes below minus one. A command used as a stem
 can still have its own numeric binding.} //
{ first~ 31 * =~ seed#
  seed~ last~ + =~ seed#
  seed~ width~ + =~ seed#
  seed~ bucketCount~ % =~ bucket# } hash$
{ offsets size #l
  heads bucket~ head [l] head~ links l
  size~ heads bucket~ l=
  left~ offsets l width~ widths l code~ codes l } enter$
{ position~ extent~ == <-? //
  chars position~ tokenCode [l] position;
  chars position~ tokenWidth [l] position;
  position~ left# left~ tokenWidth~ + =~ right#
  bounds. hash. tokenCode~ code# enter.
  right~ position# vocabulary.. } vocabulary$
{ offset~ width~ == <-? //
  left~ offset~ + =~ here#
  origin~ offset~ + =~ there#
  chars here~ a [l] chars there~ b [l]
  a~ b~ == <-! //
  offset; compare.. } compare$
{ widths probe~ otherWidth [l]
  width~ otherWidth~ == <-! //
  offsets probe~ origin [l]
  0 offset# compare.
  offset~ width~ == <-! //
  candidate~ code# } match$
{ wantCommand~ 1 == match.? // } commandEntry$
{ wantCommand~ 0 == match.? // } nameEntry$
{ probe~ 0 << <-? //
  codes probe~ candidate [l]
  candidate~ -1 << commandEntry.? //
  candidate~ -1 >>= nameEntry.? //
  code~ 0 == <-! //
  links probe~ earlier [l] earlier~ probe# lookup.. } lookup$
{ hash. heads bucket~ chain [l] chain~ probe#
  0 code# lookup. } find$

{Names are scoped to this compilation. Slot zero is never allocated.} //
{ nextSlot~ slotLimit~ >>= invalid.? //
  nextSlot~ code# enter. nextSlot; } allocate$
{ index~ 2 + =~ third#
  third~ right~ >>= <-? //
  chars third~ closing [l] closing~ 168 == <-! //
  index~ 1 + =~ middle#
  chars middle~ continuation [l] continuation~ 159 == invalid.? // } angleCheck$
{ index~ right~ == <-? //
  chars index~ character [l]
  character~ tilde~ == invalid.? //
  character~ openBrace~ == invalid.? //
  character~ apostrophe~ == invalid.? //
  character~ 226 == angleCheck.? //
  index; checkName.. } checkName$
{ scoped~ 0 == invalid.? //
  1 explicitLocal# left; bounds. first~ colon~ == invalid.? // } localPrefix$
{ bounds.
  first~ colon~ == localPrefix.? //
  first~ escape~ == invalid.? //
  left~ index# checkName.
  0 wantCommand# find.
  code~ -1 == invalid.? //
  code~ 0 == allocate.? //
  code~ argument# } intern$
{ right~ 1 - =~ right# bounds. } shorten$
{ shorten. intern. } stem$

{Accumulate negative digits so the smallest signed integer fits.
 Canonical integer spelling has no leading zero or negative zero.} //
{ digit~ 8 >> invalid.? // } lastDigit$
{ digitPos; } skipSign$
{ literalTag~ kind# } signedValue$
{ width~ 1 == <-? //
  invalid. } leadingZero$
{ digitPos~ right~ == <-? //
  chars digitPos~ digitChar [l]
  digitChar~ zero~ << <-? //
  digitChar~ nine~ >> <-? //
  digitPos; digits.. } digits$
{ digitPos~ right~ == <-? //
  chars digitPos~ digitChar [l]
  digitChar~ zero~ - =~ digit#
  number~ -214748364 << invalid.? //
  number~ -214748364 == lastDigit.? //
  number~ 10 * =~ number#
  number~ digit~ - =~ number#
  digitPos; decimal.. } decimal$
{ digitPos~ right~ == <-? //
  chars digitPos~ leading [l]
  leading~ zero~ == leadingZero.? //
  digitPos~ beginDigits# digits.
  digitPos~ right~ == <-! //
  beginDigits~ digitPos# 0 number# decimal.
  number~ argument#
  first~ minus~ == signedValue.? //
  first~ minus~ == <-? //
  number~ -2147483648 == invalid.? //
  0 number~ - =~ argument# literalTag~ kind# } parseNumber$
{ nameTag~ kind# intern.
  left~ digitPos#
  first~ minus~ == skipSign.? //
  parseNumber. } plain$

{Classify suffixes only after checking whole command spellings.} //
{ tailTag~ kind# shorten. } tailCall$
{ first~ less~ == <-! //
  last~ minus~ == <-! //
  1 returning# } returnCheck$
{ yesTag~ kind# } yesTagSet$
{ noTag~ kind# } noTagSet$
{ loadTag~ kind# } loadSet$
{ storeTag~ kind# } storeSet$
{ incrementTag~ kind# } incrementSet$
{ commandTag~ kind# -2 code~ - =~ argument# } commandSet$
{ callTag~ kind# shorten.
  last~ dot~ == tailCall.? //
  intern. } dotted$
{ incNoTag~ kind# } unlessIncrement$
{ incYesTag~ kind# } thenIncrement$
{ scoped~ 0 == invalid.? //
  kind~ noTag~ == unlessIncrement.? //
  kind~ yesTag~ == thenIncrement.? //
  stem. } conditionalIncrement$
{ shorten.
  width~ 2 == returnCheck.? //
  returning~ 1 == <-? //
  last~ semicolon~ == conditionalIncrement.? //
  kind~ incYesTag~ == <-? //
  kind~ incNoTag~ == <-? //
  last~ dot~ == invalid.! //
  stem. last~ dot~ == invalid.? // } conditional$
{ 0 returning# 0 argument#
  last~ question~ == yesTagSet.? //
  last~ bang~ == noTagSet.? //
  conditional. } guard$
{ first~ equals~ == <-! //
  last~ tilde~ == <-! //
  resultTag~ kind# 0 argument# } resultCheck$
{ width~ 2 == resultCheck.? //
  kind~ resultTag~ == <-? //
  1 wantCommand# find.
  code~ -1 << commandSet.? //
  code~ -1 << <-? //
  last~ dollar~ == invalid.? //
  last~ atSign~ == invalid.? //
  last~ grave~ == invalid.? //
  last~ colon~ == invalid.? //
  last~ dot~ == dotted.? //
  kind~ 0 == <-! //
  last~ question~ == guard.? //
  kind~ 0 == <-! //
  last~ bang~ == guard.? //
  kind~ 0 == <-! //
  last~ tilde~ == loadSet.? //
  last~ pound~ == storeSet.? //
  last~ semicolon~ == incrementSet.? //
  kind~ 0 == plain.? //
  kind~ nameTag~ == <-? //
  kind~ literalTag~ == <-? //
  stem. } classify$

{Collect the outer scope before reading script bodies. A quotation
 looks ahead by one token to distinguish comments and definitions.} //
{ nextspan. start~ length~ == <-? //
  start~ starts l pos~ ends l scan.. } scan$
{ starts l- ends l- scan.
  starts count #l 0 cursor# } collect$
{ starts cursor~ low [l] ends cursor~ high [l]
  low~ left# high~ right# bounds. } fetch$
{ nested~ 1 == invalid.? //
  started~ 1 == invalid.? //
  stem. beginTag~ kind#
  inner~ bodies l limit~ limits l } definition$
{ first~ slash~ == <-! //
  last~ slash~ == <-! //
  1 comment# } commentCheck$
{ fetch. 0 comment#
  width~ 2 == commentCheck.? //
  comment~ 1 == <-? //
  last~ dollar~ == definition.? //
  kind~ beginTag~ == <-? //
  cursor~ 1 - =~ cursor# } following$
{ last~ tilde~ == invalid.! //
  left; right~ 1 - =~ right#
  intern. interpolateTag~ kind# } interpolation$
{ index~ right~ == <-? //
  chars index~ mark [l]
  mark~ tilde~ == invalid.? //
  index; checkText.. } checkText$
{ first~ tilde~ == interpolation.? //
  kind~ interpolateTag~ == <-? //
  left~ index# checkText. } braceText$
{ left~ index# checkText. } rawText$
{ quoteChar~ apostrophe~ == rawText.? // } nestedText$
{ inner~ left# limit~ right# bounds.
  quoteChar~ openBrace~ == braceText.? //
  kind~ interpolateTag~ == <-? //
  nested~ 1 == nestedText.? //
  width~ literalLimit~ >> invalid.? //
  textTag~ width~ + =~ kind# left~ argument# } literal$
{ cursor~ 1 - =~ cursor# } restore$
{ first~ quoteChar#
  left~ 1 + =~ inner# right~ 1 - =~ limit#
  cursor;
  cursor~ count~ << following.? //
  cursor~ count~ == restore.? //
  kind~ beginTag~ == <-? //
  comment~ 1 == <-? //
  literal. } quotation$
{ kind~ tape l argument~ tape l } recordPair$
{ kind~ 0 == <-? //
  nested~ 1 == recordPair.? //
  nested~ 1 == <-? //
  kind~ kinds l argument~ arguments l
  kind~ beginTag~ == <-? //
  1 started# } record$
{ 0 ordinary# } skipClassify$
{ cursor~ count~ >>= <-? //
  fetch. 0 kind# 0 comment# 1 ordinary#
  first~ quoteType#
  quoteType~ openBrace~ == quotation.? //
  quoteType~ apostrophe~ == quotation.? //
  quoteType~ openBrace~ == skipClassify.? //
  quoteType~ apostrophe~ == skipClassify.? //
  ordinary~ 1 == classify.? //
  record. cursor; readscope.. } readscope$
{ bodies body~ from [l] limits body~ to [l]
  from~ pos# to~ length#
  collect. readscope. endTag~ tape l 0 tape l
  body; } expand$
{ item~ total~ == <-? //
  kinds item~ tag [l] arguments item~ itemValue [l]
  tag~ tape l itemValue~ tape l
  tag~ beginTag~ == expand.? //
  item; emitrows.. } emitrows$

{Record tags for the numeric stage protocol. Text encodes its
 width in the tag and its source offset in the second field.} //
{ 0 scoped# 145 freshTag# 146 incYesTag# 147 incNoTag# 148 suffixTag# 149 parameterTag# 150 popTag# 151 memoryTag#
  152 branchTag# 153 alternativeTag# 154 joinTag# 155 repeatTag# 156 liveUnlessTag# 157 iteratorExitTag#
  158 minimumTag# 159 maximumTag# 160 startLineTag# 161 printItemTag# 162 lineConditionTag# 163 skipItemTag#
  1 nameTag#    2 literalTag#   3 commandTag#  4 resultTag#
  5 loadTag#    6 storeTag#     7 incrementTag#
  8 callTag#    9 tailTag#     10 yesTag#     11 noTag#
  12 beginTag# 13 endTag#      14 interpolateTag#  16 textTag#
  {ASCII punctuation and decimal digits.} //
  35 pound#      36 dollar#   39 apostrophe#  45 minus#
  46 dot#        47 slash#    48 zero#        57 nine#
  58 colon#      59 semicolon# 60 less#       61 equals#
  63 question#   33 bang#     64 atSign#      92 escape#
  96 grave#     123 openBrace# 126 tilde#
  16384 slotLimit# 128 literalLimit#
  257 bucketCount# 0 bucket# initialize. } prepareOperands$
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
