{Numeric loop compiler. Input rows carry command IDs, source bytes
 and the reader's tag and value pairs. Keep command IDs separate from
 symbol IDs. A text operand refers to a range in the source.} //
{ 15 forwardedTag# 200 commandBase#
  32 listLimit# 524288 capacity# -2 splitSource#
  65536 flagsBase# 81920 lengthsBase# 82048 conditionOffset# 2097152 listBytes#
  -2147483648 leastInteger# 2147483647 greatestInteger# 10 roleFields#
  16 domainLimit#
  3 mixedStore# 131072 memoryBase# 196608 memoryFlags#
  1 scalarRole# 2 lineRole# 1 numericStore# 2 memoryStore# } constants$

{ commandIndex~ commandCount~ == <-? //
  commands commandIndex~ rawCommand [l]
  rawCommand~ commandBase~ + =~ opcode#
  opcode~ commands commandIndex~ l=
  commandIndex; tagCommands.. } tagCommands$
{ commands commandCount #l
  commandCount~ 23 == reject.! //
  0 commandIndex# tagCommands.
  commands 0 commentOp [l]     commands 1 inputOp [l]
  commands 2 printOp [l]       commands 3 exitOp [l]
  commands 4 addOp [l]         commands 5 subtractOp [l]
  commands 6 multiplyOp [l]    commands 7 remainderOp [l]
  commands 8 lessOp [l]        commands 9 atMostOp [l]
  commands 10 greaterOp [l]    commands 11 atLeastOp [l]
  commands 12 equalOp [l]      commands 13 appendOp [l]
  commands 14 readOp [l]       commands 15 writeOp [l]
  commands 16 splitOp [l]      commands 17 lengthOp [l]
  commands 18 sameOp [l]       commands 19 clearOp [l]
  commands 20 byteInputOp [l]  commands 21 byteOutputOp [l]
  commands 22 byteLoadOp [l]
  } mapCommands$
{ line <_ {~line~} commands /l mapCommands. } readCommands$

{Grow parallel symbol tables up to the highest name used. Tag each
 initialization with the current proof generation.} //
{ slotCount~ symbol~ >> <-? //
  0 0 0 0 0 0 0 0 0 0 roles l 0 stores l -1 known l -1 arrays l -1 scripts l -1 bounds l
  slotCount; grow.. } grow$
{ symbol~ 1 << reject.? //
  symbol~ slotLimit~ >>= reject.? //
  symbol~ unusedHistogram~ eq reject.? //
  grow. } symbolCheck$
{Use inclusive bounds for successful executions. Every call and
 script boundary starts a generation. Conditional writes also
 invalidate the affected slot. Mixed bindings have no single range.} //
{ generation; } forgetRanges$
{ leastInteger~ lower# greatestInteger~ upper# 0 operandSlot# 0 operandFacts# } unrestricted$
{ symbol~ roleFields~ * =~ roleAt#
  roleAt~ 1 + =~ generationAt# roleAt~ 2 + =~ lowerAt#
  roleAt~ 3 + =~ upperAt# roleAt~ 4 + =~ bankAt# roleAt~ 5 + =~ factsAt#
  roleAt~ 6 + =~ listSourceAt# roleAt~ 7 add cellAt# roleAt~ 8 add stringsAt# roleAt~ 9 add inputAt# } roleRow$
{ 0 roles generationAt~ l= } forgetRange$
{ generation~ roles generationAt~ l=
  lower~ roles lowerAt~ l= upper~ roles upperAt~ l=
  operandFacts~ roles factsAt~ l= } saveRange$
{ roles generationAt~ provenAt [l]
  provenAt~ generation~ == <-! //
  roles lowerAt~ provenLow [l] roles upperAt~ provenHigh [l]
  provenLow~ lower# provenHigh~ upper#
  roles factsAt~ rowRef [l] rowRef~ operandFacts# } storedRange$
{A negative identity denotes one stable value before taking a
 remainder. Copies keep it. A new writer or control boundary
 invalidates the slot through the existing range generation.
 Positive identities belong to independent finite choices.} //
{ symbol~ operandSlot# storedRange.
  scoped~ 0 == <-? //
  banks~ mixedStore~ == <-? //
  operandFacts~ 0 == <-! //
  lower~ upper~ == <-? //
  sourceIdentity~ 1 - =~ sourceIdentity#
  sourceIdentity~ operandFacts# saveRange. } readRange$
{ roles roleAt~ priorRole [l]
  priorRole~ 0 == <-? //
  priorRole~ role~ == reject.! // } checkRole$
{ symbolCheck. roleRow. checkRole. role~ roles roleAt~ l= } recordRole$
{ scalarRole~ role# recordRole.
  roles cellAt~ :text [l] :text~ cellMode~ eq reject.! //
  roles bankAt~ banks [l]
  symbol~ 4 * =~ displacement#
  symbol~ flagsBase~ + =~ flag# } slot$
{A negative store records either a pending global read or a
 private slot awaiting its first assignment.} //
{ banks~ mixedStore~ == <-? //
  stores symbol~ priorStore [l]
  priorStore~ 0 <<= <-? //
  priorStore~ storage~ == reject.! // } checkStore$
{ slot. forgetRange. checkStore. storage~ stores symbol~ l= } destination$
{ bindingEpoch~ known symbol~ l= } remember$
{ displacement~ value# dword. } emitSlot$
{ flag~ value# dword. } emitFlag$
{ 128 189 image l emitFlag. 0 image l unboundLabel~ target# equal. remember. } checkSlot$
{ {unresolved name} > 2 <-- } unresolved$
{ -1 stores symbol~ l= } markNeeded$
{ stores symbol~ writer [l]
  writer~ -2 == unresolved.? //
  writer~ 0 == markNeeded.? // } requireWriter$
{Memory takes precedence when both bindings exist. Only mixed
 slots use a second value and presence byte. The usual flag means
 at least one binding is initialized, including on a list miss.} //
{ symbol~ memoryFlags~ + =~ value# dword. } memoryFlag$
{ displacement~ memoryBase~ + =~ value# dword. } memoryAddress$
{ 128 189 image l memoryFlag. 0 image l
  15 69 133 image l memoryAddress. } preferMemory$
{ requireWriter. known symbol~ scope [l] scope~ bindingEpoch~ == checkSlot.! // } checkRead$
{ checkRead. 139 133 image l emitSlot.
  banks~ mixedStore~ == preferMemory.? // } reload$
{ 198 133 image l emitFlag. 1 image l } setFlag$
{ memoryAddress. 198 133 image l memoryFlag. 1 image l } saveMemory$
{ 0 shadowWrite# banks~ mixedStore~ == <-! //
  storage~ memoryStore~ == <-! //
  1 shadowWrite# } chooseBank$
{ chooseBank. 137 133 image l
  shadowWrite~ 1 == saveMemory.? //
  shadowWrite~ 0 == emitSlot.? // } writeBank$
{ writeBank. setFlag. } save$
{A successful read or store in the same straight-line block
 guarantees the presence byte is set. Keep list reads and guarded
 increments fixed length for their short miss displacements.} //
{ known symbol~ initializedAt [l]
  initializedAt~ bindingEpoch~ == setFlag.! // } ensureFlag$

{ arg~ 0 << reject.? //
  arg~ commandBase~ + =~ kind# 0 arg# } command$
{ kind~ textTag~ << reject.? //
  kind~ 144 >> reject.? //
  kind~ textTag~ - =~ textWidth#
  arg~ 0 << reject.? //
  arg~ textWidth~ + =~ textEnd#
  textEnd~ sourceLength~ >> reject.? //
  textTag~ kind# } text$
{ 0 kind# 0 arg#
  posCell~ extentCells~ == <-? //
  tape posCell~ rawTag [l] posCell;
  tape posCell~ rawValue [l] posCell;
  rawTag~ 1 << reject.? //
  rawTag~ forwardedTag~ == reject.? //
  rawTag~ kind# rawValue~ arg#
  rawTag~ memoryUnlessTag~ >> reject.? //
  rawTag~ freshTag~ >>= <-? //
  rawTag~ textTag~ >>= text.? //
  rawTag~ commandTag~ == command.? // } advance$
{ kind~ expected~ == reject.! // advance. } consume$

{Inspect every writer before emitting the first function. A later
 caller can install memory before an earlier script reads the same
 spelling. A parameter pop writes the following destination.} //
{ mixedStore~ storage# } useBoth$
{ symbolCheck. roleRow. roles bankAt~ oldBank [l]
  oldBank~ storage~ == <-? //
  oldBank~ 0 >> useBoth.? //
  storage~ roles bankAt~ l= } noteWriter$
{ numericStore~ storage# arg~ symbol# noteWriter. } noteNumber$
{ memoryStore~ storage# arg~ symbol# noteWriter. } noteMemory$
{ precedingKind~ nameTag~ == <-! //
  precedingValue~ symbol# numericStore~ storage# noteWriter. } noteLength$
{ precedingKind~ nameTag~ == <-! //
  precedingValue~ symbol# memoryStore~ storage# noteWriter. } noteTarget$
{ precedingKind~ popTag~ == noteMemory.? //
  precedingKind~ popTag~ == noteNumber.! // } noteAssignment$
{A scalar and a list may share a spelling.
 Track the two namespaces separately. Iterate over the writer
 graph until every read, copy and subsequent split agrees,
 including scripts compiled before their callers.} //
{ roles stringsAt~ :old [l] :old~ 1 eq <-? //
  :old~ realMode~ eq reject.? //
  1 roles stringsAt~ l= 1 rowChange# 1 hasRows# } markStrings$
{ roles cellAt~ :old [l] :old~ 2 ge reject.? // :old~ 1 eq <-? //
  1 roles cellAt~ l= 1 rowChange# 1 hasRows# } markString$
{ symbolCheck. roleRow. markStrings. } stringList$
{ symbolCheck. roleRow. markString. } stringSlot$
{A name after an index is a read destination. Its list, if any,
 has no relationship to the type of the index.} //
{ posCell~ extentCells~ ge <-? //
  tape posCell~ :tag [l] :tag~ commandTag~ eq {1} {0} if :command#
  posCell~ inc :at# tape :at~ :op [l] :op~ readOp~ commandBase~ sub eq {1} {0} if :read#
  :command~ :read~ mul 1 eq <-? //
  precedingValue~ symbol# symbolCheck. roleRow.
  roles cellAt~ :text [l] :text~ 1 eq <-! //
  arg~ symbol# stringList. } copyStrings$
{ roles cellAt~ :prior [l]
  :prior~ 0 eq {1} {0} if :new#
  :prior~ realMode~ eq {1} {0} if :old#
  :new~ :old~ add 1 eq reject.! //
  realMode~ roles cellAt~ l= } realSlot$
{ precedingValue~ symbol# stringSlot. } stringTarget$
{ precedingValue~ symbol# symbolCheck. roleRow. realSlot. } readRealSlot$
{A copy appends the item just read. If later edits require
 text cells in its destination, preserve the original spelling
 at the split as well. Only follow the same resolved item.} //
{ posCell~ 6 add extentCells~ gt <-? //
  tape posCell~ :tag [l] :tag~ loadTag~ eq <-! //
  posCell~ inc :at# tape :at~ :item [l] :item~ precedingValue~ eq <-! //
  :at; tape :at~ :tag [l] :tag~ nameTag~ eq <-! //
  :at; tape :at~ :list [l]
  :at; tape :at~ :tag [l] :tag~ commandTag~ eq <-! //
  :at; tape :at~ :op [l] :op~ commandBase~ add appendOp~ eq <-! //
  :list~ symbol# symbolCheck. roleRow.
  roles stringsAt~ :words [l] :words~ 1 eq <-! //
  priorList~ symbol# stringList. } copiedWords$
{A word passed straight to interpolation is still text. Parsing
 it as a number would erase a leading sign or zero before the
 copy. Keep ordinary integer lists on their existing path.} //
{ posCell~ extentCells~ ge <-? //
  tape posCell~ :tag [l] :tag~ interpolateTag~ eq <-! //
  posCell~ inc :at# tape :at~ :item [l] :item~ precedingValue~ eq <-! //
  roles listSourceAt~ :source [l] :source~ splitSource~ eq markStrings.? // } interpolatedWord$
{Exact equality compares the original bytes. Propagate the
 requirement back through indexed reads to the input split.} //
{ posCell~ 6 lt <-? //
  posCell~ 6 sub :at# tape :at~ :tag [l] :tag~ interpolateTag~ eq <-! //
  :at; tape :at~ :left [l]
  :at; tape :at~ :tag [l] :tag~ interpolateTag~ eq <-! //
  :at; tape :at~ :right [l]
  :left~ symbol# stringSlot. :right~ symbol# stringSlot. } exactWords$
{ precedingValue~ symbol# symbolCheck. roleRow.
  roles cellAt~ :mode [l] :mode~ 1 eq <-! //
  priorList~ symbol# stringList. } retainWords$
{ priorList~ 0 eq <-? //
  hasRows~ 1 eq copiedWords.? //
  priorList~ symbol# symbolCheck. roleRow. interpolatedWord.
  roles listSourceAt~ :origin [l] :origin~ splitSource~ eq retainWords.? //
  priorList~ symbol# roleRow.
  roles stringsAt~ :text [l] :text~ 0 eq <-? //
  :text~ realMode~ eq readRealSlot.? //
  :text~ 1 eq stringTarget.? // } readString$
{A retained line can be split to validate its width and then
 appended intact. Follow that use even across script boundaries.} //
{ precedingKind~ nameTag~ eq <-! //
  noteTarget. roles inputAt~ :seen [l] :seen~ 1 eq <-? //
  1 roles inputAt~ l= 1 rowChange# } noteInput$
{ posCell~ extentCells~ ge <-? //
  tape posCell~ :tag [l] :tag~ commandTag~ eq <-! //
  posCell~ inc :at# tape :at~ :op [l] :op~ commandBase~ add appendOp~ eq <-! //
  precedingValue~ symbol# symbolCheck. roleRow.
  roles inputAt~ :input [l] :input~ 1 eq markString.? // } retainLine$
{ lastName~ priorList# arg~ lastName#
  precedingKind~ interpolateTag~ eq retainLine.? //
  arg~ symbol# precedingKind~ textTag~ eq stringList.? //
  hasRows~ 0 eq <-? //
  precedingKind~ interpolateTag~ eq copyStrings.? //
  precedingKind~ loadTag~ eq copyStrings.? // } noteName$
{ arg~ symbol# precedingKind~ textTag~ eq stringSlot.? //
  precedingKind~ rowJoinTag~ eq stringSlot.? // } memoryType$
{ lastName~ symbol# symbolCheck. roleRow.
  -1 roles listSourceAt~ l= } numericCells$
{ lastName~ symbol# symbolCheck. roleRow.
  roles listSourceAt~ :source [l] :source~ 0 << <-? //
  1 roles listSourceAt~ l= } byteCells$
{ lastName~ symbol# symbolCheck. roleRow.
  roles listSourceAt~ :source [l] :source~ 0 lt <-? //
  splitSource~ roles listSourceAt~ l= 1 rowChange# } splitCells$
{An immediate numeric split can stream. Keep the bytes for
 joined text, or for a split delayed past another input.} //
{ posCell~ 10 lt <-? //
  posCell~ 8 sub :at# tape :at~ :tag [l] :tag~ commandTag~ eq <-! //
  :at; tape :at~ :op [l] :op~ commandBase~ add inputOp~ eq <-! //
  :at~ 2 sub :at# tape :at~ :slot [l]
  :slot~ symbol~ eq {1} {0} if streamingInput# } immediateRow$
{ lastName~ symbol# symbolCheck. roleRow.
  roles stringsAt~ :text [l] :text~ 1 eq <-? //
  posCell~ extentCells~ eq <-? //
  tape posCell~ :tag [l]
  :tag~ startLineTag~ eq {1} {0} if :printed#
  :tag~ rowJoinTag~ eq {1} {0} if :saved#
  :printed~ :saved~ add 1 eq <-! //
  posCell~ inc :at# tape :at~ :source [l]
  :source~ lastName~ eq markStrings.? // } joinedInput$
{ posCell~ 6 lt <-? //
  posCell~ 6 sub :at# tape :at~ :tag [l] :tag~ interpolateTag~ eq <-! //
  :at; tape :at~ :slot [l] :slot~ symbol#
  0 streamingInput# immediateRow.
  symbolCheck. roleRow.
  roles cellAt~ :held [l] :held~ 1 eq {0} {streamingInput~} if streamingInput#
  streamingInput~ 1 eq joinedInput.? //
  streamingInput~ 0 eq {1} {0} if :delayed#
  lastName~ symbol# symbolCheck. roleRow.
  :delayed~ 1 eq markStrings.? //
  roles stringsAt~ :text [l] :text~ 0 eq <-? //
  :slot~ symbol# stringSlot. } delayedRow$
{A scaled local holds the original checked dividend. Reject
 other writers and reads that would discard its scale.} //
{ noteNumber. roles cellAt~ :prior [l] :prior~ 1 eq reject.? //
  :prior~ realMode~ eq reject.? //
  2 roles cellAt~ l= } noteScale$
{ noteNumber. realSlot. } noteReal$

{ arg~ symbol# symbolCheck. roleRow.
  roles stringsAt~ :old [l] :old~ 1 eq reject.? //
  arg~ lastName# realMode~ roles stringsAt~ l= 1 realArrays# } noteRealList$
{ 1 trackCondition# } needCondition$
{ precedingKind~ yesTag~ eq needCondition.? // } adjacentGuard$
{ advance. kind~ 0 == <-? //
  kind~ nameTag~ == noteName.? //
  kind~ appendOp~ == numericCells.? //
  kind~ splitOp~ == splitCells.? //
  kind~ splitOp~ eq delayedRow.? //
  kind~ writeOp~ == numericCells.? //
  kind~ byteInputOp~ == byteCells.? //
  kind~ byteLoadOp~ == byteCells.? //
  kind~ liveUnlessTag~ == needCondition.? //
  kind~ noTag~ eq adjacentGuard.? //
  kind~ memoryTag~ eq memoryType.? //
  kind~ memoryTag~ == noteMemory.? //
  kind~ sameOp~ eq exactWords.? //
  kind~ memoryIfTag~ eq noteMemory.? //
  kind~ memoryUnlessTag~ eq noteMemory.? //
  kind~ assignIfTag~ eq noteNumber.? //
  kind~ assignUnlessTag~ eq noteNumber.? //
  kind~ storeTag~ == noteAssignment.? //
  kind~ scaledStoreTag~ eq noteScale.? //
  kind~ realStoreTag~ eq noteReal.? //
  kind~ realAppendTag~ eq noteRealList.? //
  kind~ realCopyTag~ eq noteRealList.? //
  kind~ realWriteTag~ eq noteRealList.? //
  kind~ incrementTag~ == noteNumber.? //
  kind~ decrementTag~ eq noteNumber.? //
  kind~ incYesTag~ == noteNumber.? //
  kind~ incNoTag~ == noteNumber.? //
  kind~ inputOp~ == noteInput.? //
  kind~ readOp~ eq readString.? //
  kind~ readOp~ == noteTarget.? //
  kind~ lengthOp~ == noteLength.? //
  kind~ precedingKind# arg~ precedingValue# scanWriters.. } scanWriters$
{ 0 priorList# 0 lastName# 0 precedingKind# 0 rowChange#
  scanWriters. 0 posCell# rowChange~ 0 eq <-? // planBanks.. } planBanks$
{A straight numeric loop can use r8d through r11d, esi and edi.
 The arithmetic emitter keeps eax, ecx and edx as scratch. The
 retired literal buffer maps register numbers to scalar slots.} //
{ registerIndex~ registerCount~ == <-? //
  extras registerIndex~ resident [l]
  resident~ symbol~ == <-? //
  registerIndex; searchRegister.. } searchRegister$
{ 0 registerIndex# searchRegister. } locateRegister$
{ registerIndex~ 2 + =~ registerCode# } legacyRegister$
{ registerIndex~ registerCode#
  registerIndex~ 4 >>= legacyRegister.? //
  registerCode~ 8 * =~ registerField# } encodeRegister$
{ locateRegister. registerIndex~ registerCount~ == reject.? //
  encodeRegister. } assignedRegister$
{ registerIndex~ 4 << <-! //
  68 image l } extendField$
{ registerIndex~ 4 << <-! //
  65 image l } extendBase$
{ assignedRegister. extendField. 137 image l
  registerField~ accumulator~ + =~ moveCode# moveCode~ image l } readRegister$
{ assignedRegister. extendBase. registerCode~ 192 + =~ destinationCode# } registerTarget$
{ registerTarget. 137 image l destinationCode~ image l } writeRegister$
{ 192 accumulator# readRegister. } firstRegister$
{ 193 accumulator# readRegister. } secondRegister$
{ arg~ symbol# slot. registerLoop~ 1 == firstRegister.? //
  registerLoop~ 0 == reload.? // } load$
{ 184 image l arg~ value# dword.
  arg~ lower# arg~ upper# } emitLiteral$
{ 2 cellMode# load. 0 cellMode# } loadScaled$
{ unrestricted.
  kind~ scaledReadTag~ eq loadScaled.? //
  kind~ scaledReadTag~ eq <-? //
  kind~ literalTag~ == emitLiteral.? //
  kind~ literalTag~ == <-? //
  kind~ forwardedTag~ == readRange.? //
  kind~ forwardedTag~ == <-? //
  kind~ loadTag~ == reject.! //
  load. readRange. } emitOperand$
{ emitOperand. advance. } operand$
{ forwardedTag~ kind# } forward$
{ kind~ loadTag~ == <-! //
  arg~ symbol~ == forward.? // } reuse$
{ kind~ storeTag~ == reject.! //
  arg~ symbol# destination.
  banks~ mixedStore~ == saveRange.! //
  registerLoop~ 1 == writeRegister.? //
  registerLoop~ 0 == writeBank.? //
  ensureFlag. remember. advance.
  banks~ mixedStore~ == reuse.! // } storeAs$
{ numericStore~ storage# storeAs. } storeValue$
{ 2 cellMode# storeTag~ kind# storeValue. 0 cellMode# } storeScaled$
{Every direct caller writes the incoming slots before entry.
 A pop binds memory, while a final number binding uses numeric
 storage. Mixed slots select memory at lookup time.} //
{ memoryStore~ storage# } bindMemory$
{ bindMemory. storeTag~ kind# storeAs. } popValue$
{ current~ 0 == reject.? //
  arg~ symbol# numericStore~ storage# destination.
  139 133 image l emitSlot.
  kind~ popTag~ == bindMemory.? //
  unrestricted. advance. storeAs. } bindParameter$
{ registerTarget. 255 image l destinationCode~ image l } incrementRegister$
{ 255 133 image l emitSlot. } incrementSlot$
{Only the final increment of a measured register loop advances
 the verified index. Its upper bound is the list capacity.} //
{ iteratorNext~ target# mark. incrementRegister. } nextMeasuredItem$
{ registerLoop~ 1 == incrementRegister.? //
  registerLoop~ 0 == incrementSlot.? //
  overflow. } checkedIncrement$
{ arg~ symbol# numericStore~ storage# destination.
  measuredLoop~ 1 == nextMeasuredItem.? //
  measuredLoop~ 0 == checkedIncrement.? //
  ensureFlag. remember. advance. } increment$

{ registerLoop~ 1 eq reject.? //
  arg~ symbol# numericStore~ storage# destination.
  255 141 image l emitSlot. overflow.            {dec dword [rbp+slot]} //
  ensureFlag. remember. advance. } decrement$

{A normal call requires a completed script. No register
 holding a cached length survives an arbitrary call.} //
{ -2 boundList# } forgetBound$
{ 68 139 141 image l preload~ value# dword. } loadBound$
{A suspended caller cannot be reentered through a sibling.
 Only jumps may reach into an unfinished group. All scripts
 preceding the group have smaller labels and are complete.} //
{ callee~ groupStart~ ge reject.? // } checkCaller$
{ forgetRanges. forgetBound. arg~ symbol# symbolCheck.
  scripts symbol~ callee [l] callee~ 0 << reject.? //
  pendingBodies~ 0 gt checkCaller.? //
  bounds symbol~ preload [l] } callable$
{ preload~ 0 >>= loadBound.? //
  callee~ target# invoke. } emitCall$
{ callable. emitCall. advance. } callBody$
{The callee can overwrite every scratch register. Save the
 remaining count on the native stack for each invocation.} //
{ callable. reserve. label~ repeatDone# reserve. label~ again#
  133 192 image l numericFailure~ target# negative.
  repeatDone~ target# equal. again~ target# mark.
  80 image l emitCall. 88 255 200 image l
  again~ target# unequal. repeatDone~ target# mark. advance. } repeatBody$
{The public n binding starts at the interpreter's missing-value
 sentinel. Each counted invocation owns its limit and next index
 on the stack. A nested call can change n without changing either.} //
{ ordinalSlot~ symbol# numericStore~ storage# destination. save. } publishOrdinal$
{ 184 image l 404 value# dword. publishOrdinal. } initialOrdinal$
{ ordinalSlot~ 0 eq <-? //
  publishOrdinal. } noteOrdinal$
{ callable. reserve. label~ repeatDone# reserve. label~ again#
  133 192 image l numericFailure~ target# negative.
  repeatDone~ target# equal.
  80 49 192 image l                  {push limit / zero index} //
  again~ target# mark. noteOrdinal.
  80 image l emitCall. 88 255 192 image l
  59 4 36 image l again~ target# below.  {cmp eax,[rsp]} //
  88 image l repeatDone~ target# mark. advance. } countedBody$
{The named list reductions run a counted script. An empty list
 leaves n unchanged. All other results expose the last index.} //
{ reserve. label~ emptyCount#
  133 192 image l emptyCount~ target# equal.
  255 200 image l publishOrdinal. emptyCount~ target# mark. } publishLast$
{ load. publishLast. } lastOrdinal$
{ ordinalSlot~ 0 gt lastOrdinal.? // advance. } finishOrdinal$
{ 12 skip# } longer$
{ callable. 5 skip#
  preload~ 0 >>= longer.? //
  skip~ image l emitCall. } guardedCall$
{ current~ 0 == reject.? //
  1 195 image l } guardedReturn$
{A negative entry below minus one encodes a reserved linker
 label. Multiple incoming edges share that label. The body must
 retain its own length checks since the caller precedes it.} //
{ body~ groupStart# loopEntry~ groupCell# } startGroupLabels$
{ pendingBodies~ 0 eq startGroupLabels.? //
  pendingBodies; reserve. label~ passLabel#
  -2 label~ sub :entry# :entry~ scripts symbol~ l= } reservePass$
{ -2 reservedEntry~ sub passLabel# } decodePass$
{ arg~ symbol# symbolCheck. scripts symbol~ :entry [l] :entry~ reservedEntry#
  :entry~ -1 eq reservePass.? //
  :entry~ -1 lt decodePass.? //
  :entry~ 0 lt <-? //
  :entry~ passLabel# bounds symbol~ preload [l] preload~ passBound# } otherBody$
{ current~ 0 eq reject.? //
  forgetRanges. forgetBound. -1 passBound# body~ passLabel#
  arg~ current~ eq otherBody.! // } passTarget$
{ passBound~ 0 ge loadBound.? //
  targets cycleSite #l passLabel~ target# jump. } jumpBody$
{ direct~ inverse# yesTag~ kind# } invertSense$
{ 15 image l conditionCode~ 16 add :branch# :branch~ image l relative. } conditionalJump$
{ nextLap~ cycleHead# } useContinuation$
{Only a pure two-operand header can be bypassed. Match the tag
 and value of each operand. The emitted branch sense accounts for
 both kinds of return and both kinds of conditional tail transfer.} //
{ groupCell~ 4 add headerCell~ eq useContinuation.? //
  groupCell~ 4 add headerCell~ eq <-? //
  tape headerCell~ :opening [l] tape closingCell~ :closing [l]
  :opening~ :closing~ eq <-! //
  headerCell; closingCell; sameCycleInputs.. } sameCycleInputs$
{ nextLap~ 0 lt <-? //
  conditionCode~ continueIf~ eq <-! //
  groupCell~ headerCell# sameCycleInputs. } matchContinuation$
{ kind~ passNoTag~ eq {1} {0} if :unless#
  posCell~ 8 sub closingCell#
  advance. kind~ commentOp~ eq advance.? //
  {The final pass can fall through to writeback. Earlier passes
   continue directly into the next member unless the guard misses.} //
  posCell~ cycleEnd~ eq {1} {0} if closingGuard#
  closingGuard~ :unless~ eq {inverse~} {direct~} if conditionCode#
  closingGuard~ 1 eq matchContinuation.? //
  closingGuard~ 1 eq {cycleHead~} {cycleExit~} if target# conditionalJump. } cycleGuard$
{ inCycle~ 1 eq cycleGuard.? //
  inCycle~ 1 eq <-? //
  passTarget. kind~ passNoTag~ eq invertSense.? //
  inverse~ image l 5 skip# passBound~ 0 ge longer.? //
  skip~ image l jumpBody. advance.
  kind~ commentOp~ eq advance.? //
  kind~ endTag~ eq reject.! // } jumpIf$
{ 117 inverse# 116 direct# } isEqual$
{ 125 inverse# 124 direct# } isLess$
{ 126 inverse# 127 direct# } isGreater$
{ 127 inverse# 126 direct# } isAtMost$
{ 124 inverse# 125 direct# } isAtLeast$
{ 1 conditionalStore# yesTag~ kind# } ifIncrement$
{ 1 conditionalStore# noTag~ kind# } unlessStore$
{ arg~ symbol# numericStore~ storage# destination.
  {Skip the increment, overflow check and flag store on a miss.
   No initialization fact escapes a conditional write.} //
  19 255 133 image l emitSlot. overflow. setFlag. } guardedIncrement$
{ arg~ 0 == guardedReturn.? //
  arg~ 0 >> guardedCall.? // } guardedAction$
{Keep the comparison inputs separate from temporary values emitted
 inside an arm. Each edge gets its own refinements. Keep the
 enclosing interval and, when small enough, both disjoint ranges.} //
{ symbol~ 0 == <-? //
  lower~ upper~ >> <-? //
  0 operandFacts# slot. banks~ mixedStore~ == saveRange.! // } refineSlot$
{ ceiling~ leastInteger~ == <-? //
  floor~ greatestInteger~ == <-? //
  ceiling~ 1 - =~ ceiling# floor; } strictBounds$
{ ceiling~ highA# } capLeft$
{ floor~ lowB# } raiseRight$
{ ceiling~ highB# } capRight$
{ floor~ lowA# } raiseLeft$
{ highB~ ceiling# lowA~ floor#
  strictEdge~ 1 == strictBounds.? //
  highA~ ceiling~ >> capLeft.? //
  lowB~ floor~ << raiseRight.? // } lessEdge$
{ highA~ ceiling# lowB~ floor#
  strictEdge~ 1 == strictBounds.? //
  highB~ ceiling~ >> capRight.? //
  lowA~ floor~ << raiseLeft.? // } greaterEdge$
{ 1 strictEdge# } strictComparison$
{ testLowA~ lowA# testHighA~ highA#
  testLowB~ lowB# testHighB~ highB#
  {Signed x86 conditions JL, JG, JLE and JGE.} //
  0 strictEdge#
  edge~ 124 == strictComparison.? //
  edge~ 127 == strictComparison.? //
  edge~ 124 == lessEdge.? //
  edge~ 126 == lessEdge.? //
  edge~ 127 == greaterEdge.? //
  edge~ 125 == greaterEdge.? //
  testSlotA~ symbol# lowA~ lower# highA~ upper# refineSlot.
  testSlotB~ symbol# lowB~ lower# highB~ upper# refineSlot. } refineEdge$
{ arg~ joinSlot~ == reject.! //
  joinSlot~ symbol# slot. unrestricted. readRange. } edgeResult$
{ firstLow~ lower# } includeLow$
{ firstHigh~ upper# } includeHigh$
{A comparison selects exactly one arm. Use a near conditional
 displacement because a dependency can expand into many records.
 Both arms must supply the same result slots before the join.} //
{Nested choices suspend the outer labels and interval evidence.
 The reader has finished using the frame buffer by this point.} //
{ edgeTop~ frames l branchState~ frames l joinSlot~ frames l testSlotA~ frames l
  testLowA~ frames l testHighA~ frames l testSlotB~ frames l testLowB~ frames l
  testHighB~ frames l falseEdge~ frames l alternative~ frames l merge~ frames l
  firstLow~ frames l firstHigh~ frames l
  frames edgeTop #l } saveEdge$
{ edgeTop~ 1 - =~ edgeTop# frames edgeTop~ oldFirstHigh [l] oldFirstHigh~ firstHigh#
  edgeTop~ 1 - =~ edgeTop# frames edgeTop~ oldFirstLow [l] oldFirstLow~ firstLow#
  edgeTop~ 1 - =~ edgeTop# frames edgeTop~ oldMerge [l] oldMerge~ merge#
  edgeTop~ 1 - =~ edgeTop# frames edgeTop~ oldAlternative [l] oldAlternative~ alternative#
  edgeTop~ 1 - =~ edgeTop# frames edgeTop~ oldFalseEdge [l] oldFalseEdge~ falseEdge#
  edgeTop~ 1 - =~ edgeTop# frames edgeTop~ oldTestHighB [l] oldTestHighB~ testHighB#
  edgeTop~ 1 - =~ edgeTop# frames edgeTop~ oldTestLowB [l] oldTestLowB~ testLowB#
  edgeTop~ 1 - =~ edgeTop# frames edgeTop~ oldTestSlotB [l] oldTestSlotB~ testSlotB#
  edgeTop~ 1 - =~ edgeTop# frames edgeTop~ oldTestHighA [l] oldTestHighA~ testHighA#
  edgeTop~ 1 - =~ edgeTop# frames edgeTop~ oldTestLowA [l] oldTestLowA~ testLowA#
  edgeTop~ 1 - =~ edgeTop# frames edgeTop~ oldTestSlotA [l] oldTestSlotA~ testSlotA#
  edgeTop~ 1 - =~ edgeTop# frames edgeTop~ oldJoinSlot [l] oldJoinSlot~ joinSlot#
  edgeTop~ 1 - =~ edgeTop# frames edgeTop~ oldBranchState [l] oldBranchState~ branchState#
  edgeTop~ 1 - =~ edgeTop# frames edgeTop~ oldEdgeTop [l] oldEdgeTop~ edgeTop# } restoreEdge$
{ branchState~ 0 >> saveEdge.? //
  0 merge# 0 firstLow# 0 firstHigh#
  1 branchState# forgetBound. arg~ joinSlot#
  leftSlot~ testSlotA# leftLow~ testLowA# leftHigh~ testHighA#
  operandSlot~ testSlotB# lower~ testLowB# upper~ testHighB#
  inverse~ falseEdge# direct~ edge# refineEdge.
  reserve. label~ alternative#
  15 image l inverse~ 16 + =~ nearCondition#
  nearCondition~ image l alternative~ target# relative. advance. } branch$
{ branchState~ 1 == reject.! //
  edgeResult. lower~ firstLow# upper~ firstHigh#
  2 branchState# bindingEpoch; forgetRanges. forgetBound.
  falseEdge~ edge# refineEdge.
  reserve. label~ merge# merge~ target# jump.
  alternative~ target# mark. advance. } alternativeBody$
{A gap in a signed interval can matter after multiplication or
 remainder. Count both arms without subtracting signed endpoints.
 Stop at the finite-domain budget, even for an unrestricted input.
 Use a new origin at every join. Copies may share it, but another
 choice with identical endpoints is an independent observation.} //
{ domainSize; domainSize~ domainLimit~ >> <-? //
  joinPoint~ joinEnd~ == <-? //
  joinPoint; countRange.. } countRange$
{ joinPoint~ fileBytes l joinPoint~ joinEnd~ == <-? //
  joinPoint; appendRange.. } appendRange$
{ fileBytes rowStart #l rowStart~ lastRowStart~ >> <-? //
  0 domainSize#
  firstLow~ joinPoint# firstHigh~ joinEnd# countRange.
  domainSize~ domainLimit~ >> <-? //
  lower~ joinPoint# upper~ joinEnd# countRange.
  domainSize~ domainLimit~ >> <-? //
  rowStart~ operandFacts# rowStart~ fileBytes l domainSize~ fileBytes l
  firstLow~ joinPoint# firstHigh~ joinEnd# appendRange.
  lower~ joinPoint# upper~ joinEnd# appendRange. } separateRanges$
{ 0 operandFacts# scoped~ 0 == <-? //
  firstLow~ firstHigh~ >> <-? //
  lower~ upper~ >> <-? //
  firstHigh~ lower~ << separateRanges.? //
  upper~ firstLow~ << separateRanges.? // } joinRanges$
{ branchState~ 2 == reject.! //
  edgeResult. joinRanges.
  0 branchState# bindingEpoch; forgetRanges. forgetBound.
  firstLow~ lower~ << includeLow.? //
  firstHigh~ upper~ >> includeHigh.? //
  saveRange. remember.
  merge~ target# mark.
  edgeTop~ 0 >> restoreEdge.? //
  advance. } joinBody$
{Only programs that reread the condition need a byte after the
 32 list lengths. SETcc preserves flags for the immediate branch.
 A return through any number of frames leaves the last test live.} //
{ direct~ 32 + =~ setCondition#
  15 image l setCondition~ image l 133 image l conditionOffset~ value# dword. } saveCondition$
{ 128 189 image l conditionOffset~ value# dword. 0 image l } compareCondition$
{ compareCondition.
  0 leftSlot# 0 operandSlot# isEqual. branch. } liveUnless$
{The counted iterator's own exit test is invisible to Slang.
 Only comparisons in the supplied loop body can replace ow.} //
{ 0 arg# yesTag~ kind# } iteratorExit$
{ kind~ conditionKind# conditionKind~ iteratorExitTag~ == iteratorExit.? //
  conditionKind~ iteratorExitTag~ == <-? //
  trackCondition~ 1 == saveCondition.? // } recordCondition$
{On a miss go straight to the next measured item. Before the
 first hit a map may still have unchecked bindings. Only a completed
 callback or a reduction with verified operands can enter the register loop.
 The index is strictly below the list length on both paths.} //
{ 15 image l inverse~ 16 + =~ missCode# missCode~ image l
  iteratorNext~ target# relative. advance. } skipToIncrement$
{ measuredLoop~ 1 == skipToIncrement.? //
  measuredLoop~ 1 == <-? //
  reserve. label~ hitLabel#
  15 image l direct~ 16 + =~ hitCode# hitCode~ image l
  hitLabel~ target# relative. arg~ symbol# slot.
  incrementSlot. targets :miss #l :miss~ firstMiss# body~ target# jump.
  hitLabel~ target# mark. advance. } skipMiss$
{ 0 inverse# 0 direct#
  kind~ equalOp~ == isEqual.? //
  kind~ lessOp~ == isLess.? //
  kind~ greaterOp~ == isGreater.? //
  kind~ atMostOp~ == isAtMost.? //
  kind~ atLeastOp~ == isAtLeast.? // } selectComparison$
{ tape groupCell~ :first [l] :first~ loadTag~ eq <-! //
  groupCell~ 2 add :at# tape :at~ :second [l]
  :second~ loadTag~ eq {1} {0} if :bound#
  :second~ literalTag~ eq {1} {0} if :bound~ add 1 eq <-! //
  kind~ noTag~ eq {direct~} {inverse~} if continueIf#
  reserve. label~ nextLap# nextLap~ target# mark. } markContinuation$
{ kind~ noTag~ eq {inverse~} {direct~} if conditionCode#
  cycleExit~ target# conditionalJump.
  posCell~ groupCell~ sub 8 eq markContinuation.? //
  advance. commentOp~ expected# consume. } cycleReturn$
{A compact pair of script guards shares the comment marker.
 The first call can change the condition. Check its live value
 before invoking the second script, even after a nested return.} //
{ guardKind~ yesTag~ eq reject.! //
  conditionalStore~ 0 eq reject.! //
  trackCondition~ 1 eq reject.! //
  arg~ 0 gt reject.! //
  compareCondition. 117 image l guardedCall. advance. } adjacentUnless$
{ guardKind~ assignUnlessTag~ eq {direct~} {inverse~} if conditionCode#
  reserve. label~ :skip# :skip~ target# conditionalJump.
  arg~ symbol# numericStore~ storage# destination. advance.
  kind~ literalTag~ eq reject.! // emitLiteral. save.
  :skip~ target# mark. advance. commentOp~ expected# consume. } assignLiteral$
{An assignment and an adjacent increment with the same
 predicate share one branch. Facts learned on the taken path
 cannot establish a value on the skipped path.} //
{ guardKind~ memoryIfTag~ eq {inverse~} {direct~} if conditionCode#
  guardKind~ memoryIfTag~ eq {incYesTag~} {incNoTag~} if :step#
  reserve. label~ :skip# :skip~ target# conditionalJump.
  arg~ :destination# advance. kind~ interpolateTag~ eq loadSet.? //
  operand. :destination~ symbol# memoryStore~ storage# destination. save.
  kind~ :step~ eq increment.? //
  commentOp~ expected# consume.
  :skip~ target# mark. bindingEpoch; forgetRanges. } guardedMemory$
{ advance. recordCondition.
  kind~ guardKind# guardKind~ skipItemTag~ == skipMiss.? //
  guardKind~ skipItemTag~ == <-? //
  guardKind~ memoryIfTag~ eq guardedMemory.? //
  guardKind~ memoryIfTag~ eq <-? //
  guardKind~ memoryUnlessTag~ eq guardedMemory.? //
  guardKind~ memoryUnlessTag~ eq <-? //
  guardKind~ assignIfTag~ eq assignLiteral.? //
  guardKind~ assignIfTag~ eq <-? //
  guardKind~ assignUnlessTag~ eq assignLiteral.? //
  guardKind~ assignUnlessTag~ eq <-? //
  guardKind~ branchTag~ == branch.? //
  guardKind~ branchTag~ == <-? //
  guardKind~ passYesTag~ eq jumpIf.? //
  guardKind~ passYesTag~ eq <-? //
  guardKind~ passNoTag~ eq jumpIf.? //
  guardKind~ passNoTag~ eq <-? //
  0 conditionalStore#
  kind~ incYesTag~ == ifIncrement.? //
  kind~ incNoTag~ == unlessStore.? //
  inCycle~ 1 eq cycleReturn.? //
  inCycle~ 1 eq <-? //
  kind~ noTag~ == invertSense.? //
  kind~ yesTag~ == reject.! //
  inverse~ image l
  conditionalStore~ 1 == guardedIncrement.? //
  conditionalStore~ 0 == guardedAction.? //
  advance. kind~ noTag~ eq adjacentUnless.? //
  commentOp~ expected# consume. } comparisonGuard$
{ selectComparison. inverse~ 0 eq reject.? //
  57 200 image l comparisonGuard. } comparison$
{Clamp the mathematical endpoints before evaluating them in
 the compiler. Remember clipping at either end of the interval.
 A bound describes only results that reach the next instruction.} //
{ greatestInteger~ endpoint# 1 clipped# } clipHigh$
{ leastInteger~ endpoint# 1 clipped# } clipLow$
{ greatestInteger~ rhs~ - =~ threshold#
  lhs~ threshold~ >> clipHigh.? // } addingPositive$
{ leastInteger~ rhs~ - =~ threshold#
  lhs~ threshold~ << clipLow.? // } addingNegative$
{ 0 clipped# rhs~ 0 >> addingPositive.? //
  rhs~ 0 << addingNegative.? //
  clipped~ 1 == <-? //
  lhs~ rhs~ + =~ endpoint# } sumEndpoint$
{ leastInteger~ rhs~ + =~ threshold#
  lhs~ threshold~ << clipLow.? // } subtractingPositive$
{ greatestInteger~ rhs~ + =~ threshold#
  lhs~ threshold~ >> clipHigh.? // } subtractingNegative$
{ 0 clipped# rhs~ 0 >> subtractingPositive.? //
  rhs~ 0 << subtractingNegative.? //
  clipped~ 1 == <-? //
  lhs~ rhs~ - =~ endpoint# } differenceEndpoint$
{ measuredLoop~ inCycle~ add :checkedLoop#
  :checkedLoop~ 0 eq overflow.? //
  :checkedLoop~ 0 eq <-? //
  lowClipped~ clipped~ + =~ :unsafeEnds# :unsafeEnds~ 0 >> overflow.? // } checkEndpoints$
{ leftLow~ lhs# rightLow~ rhs# sumEndpoint. endpoint~ lower# clipped~ lowClipped#
  leftHigh~ lhs# rightHigh~ rhs# sumEndpoint. endpoint~ upper# checkEndpoints. } sumRange$
{ leftLow~ lhs# rightHigh~ rhs# differenceEndpoint. endpoint~ lower# clipped~ lowClipped#
  leftHigh~ lhs# rightLow~ rhs# differenceEndpoint. endpoint~ upper# checkEndpoints. } differenceRange$
{ 1 200 image l sumRange. } plus$
{ 41 200 image l differenceRange. } minus$
{ rightLow~ -1 == <-! //
  0 lhs# leftHigh~ rhs# differenceEndpoint. endpoint~ lower#
  leftLow~ rhs# differenceEndpoint. endpoint~ upper# } negateRange$
{ leftLow~ 0 == <-? //
  rightLow~ 0 == <-? //
  1 lower# } largeProduct$
{ leftLow~ 0 << <-? //
  rightLow~ 0 << <-? //
  0 lower#
  {46340 is the largest integer whose square fits a signed word.
   For larger factors keep a weaker positive lower bound.} //
  leftHigh~ 46340 >> largeProduct.? //
  rightHigh~ 46340 >> largeProduct.? //
  leftHigh~ 46340 >> <-? //
  rightHigh~ 46340 >> <-? //
  leftLow~ rightLow~ * =~ lower#
  leftHigh~ rightHigh~ * =~ upper#
  measuredLoop~ safeProduct# } productRange$
{ 15 175 193 image l 0 safeProduct#
  rightHigh~ -1 == negateRange.? //
  rightHigh~ -1 == productRange.! //
  safeProduct~ 0 == overflow.? // } multiply$
{ 133 201 image l numericFailure~ target# nonpositive. } checkDivisor$
{ rightHigh~ 1 - =~ upper# } remainderBound$
{Euclidean remainder modulo a positive power of two is the low
 bits of the dividend, even for the minimum signed integer. The
 linker already has all powers that fit a positive signed word.} //
{ 1 masked# } useMask$
{ exponent~ 31 == <-? //
  powers exponent~ candidateBase [l]
  candidateBase~ divisor~ == useMask.? //
  candidateBase~ divisor~ >>= <-? //
  exponent; findMask.. } findMask$
{ rightLow~ rightHigh~ == <-! //
  rightLow~ divisor# 0 exponent# findMask. } provenMask$
{ 131 224 image l upper~ image l } shortMask$
{ 37 image l upper~ value# dword. } wideMask$
{ upper~ 127 <<= shortMask.? //
  upper~ 127 >> wideMask.? // } emitMask$
{ 141 4 10 133 210 15 73 194 image l } positiveResidue$
{ rightLow~ 0 <<= checkDivisor.? //
  0 lower# rightHigh~ 0 >> remainderBound.? //
  masked~ 0 == provenMask.? //
  masked~ 1 == emitMask.? //
  masked~ 1 == <-? //
  153 247 249 image l positiveResidue. } remainder$
{Small remainders give a complete finite domain. Store a row per
 expression in the reader's retired file buffer. The first cell
 identifies the original remainder or join, followed by the width
 and one result per possible input. Slot copies share the immutable row.
 Stop building rows if the scratch list fills.} //
{ residue~ domainSize~ == <-? //
  residue~ fileBytes l residue; seedDomain.. } seedDomain$
{ leftFacts~ originId# } useSourceIdentity$
{ rightLow~ rightHigh~ == <-! //
  rightLow~ 1 << <-? //
  rightLow~ domainLimit~ >> <-? //
  rightLow~ domainSize# rowStart~ operandFacts#
  rowStart~ originId# leftFacts~ 0 << useSourceIdentity.? //
  originId~ fileBytes l domainSize~ fileBytes l
  0 residue# seedDomain. } remainderDomain$

{ 1 clipped# } loseDomain$
{ group~ rightGroup~ == loseDomain.! // } checkGroup$
{ lhs~ -46340 << loseDomain.? //
  lhs~ 46340 >> loseDomain.? //
  rhs~ -46340 << loseDomain.? //
  rhs~ 46340 >> loseDomain.? //
  clipped~ 1 == <-? //
  lhs~ rhs~ * =~ endpoint# } productPoint$
{ rhs~ 1 << loseDomain.? //
  clipped~ 1 == <-? //
  lhs~ rhs~ % =~ endpoint# } remainderPoint$
{ residue~ leftPeriod~ % =~ cycleIndex#
  cycleIndex~ 2 + =~ pointOffset# leftFacts~ pointOffset~ + =~ pointAt#
  fileBytes pointAt~ leftPoint [l] leftPoint~ lhs# } readLeftPoint$
{ residue~ rightPeriod~ % =~ cycleIndex#
  cycleIndex~ 2 + =~ pointOffset# rightFacts~ pointOffset~ + =~ pointAt#
  fileBytes pointAt~ rightPoint [l] rightPoint~ rhs# } readRightPoint$
{ endpoint~ lowestPoint# } newLow$
{ endpoint~ highestPoint# } newHigh$
{ residue~ domainSize~ == <-? //
  leftLow~ lhs# rightLow~ rhs#
  leftFacts~ 0 >> readLeftPoint.? //
  rightFacts~ 0 >> readRightPoint.? //
  kind~ addOp~ == sumEndpoint.? //
  kind~ subtractOp~ == differenceEndpoint.? //
  kind~ multiplyOp~ == productPoint.? //
  kind~ remainderOp~ == remainderPoint.? //
  clipped~ 1 == <-? //
  endpoint~ lowestPoint~ << newLow.? //
  endpoint~ highestPoint~ >> newHigh.? //
  endpoint~ fileBytes l residue; evaluateDomain.. } evaluateDomain$
{ leftFacts~ 0 <<= <-? //
  fileBytes leftFacts~ leftGroup [l] leftGroup~ group#
  leftFacts~ 1 + =~ periodAt# fileBytes periodAt~ periodSize [l]
  periodSize~ leftPeriod# } leftDomain$
{ rightFacts~ 0 <<= <-? //
  fileBytes rightFacts~ rightGroup [l]
  group~ 0 == checkGroup.! //
  rightGroup~ group#
  rightFacts~ 1 + =~ periodAt# fileBytes periodAt~ periodSize [l]
  periodSize~ rightPeriod# } rightDomain$
{Only a complete common cycle proves a bound. Search multiples
 of the first period up to the same budget as a single row.} //
{ domainSize~ domainLimit~ >> loseDomain.? //
  clipped~ 1 == <-? //
  domainSize~ rightPeriod~ % =~ periodRemainder#
  periodRemainder~ 0 == <-? //
  domainSize~ leftPeriod~ + =~ domainSize# commonPeriod.. } commonPeriod$
{ leftLow~ leftHigh~ == loseDomain.! // } constantLeft$
{ rightLow~ rightHigh~ == loseDomain.! // } constantRight$
{ 0 group# 0 clipped# 1 leftPeriod# 1 rightPeriod#
  leftDomain. rightDomain.
  group~ 0 == <-? //
  leftFacts~ 0 <<= constantLeft.? //
  rightFacts~ 0 <<= constantRight.? //
  clipped~ 1 == <-? //
  leftPeriod~ domainSize# commonPeriod.
  clipped~ 1 == <-? //
  group~ fileBytes l domainSize~ fileBytes l
  greatestInteger~ lowestPoint# leastInteger~ highestPoint#
  0 residue# evaluateDomain.
  clipped~ 1 == <-? //
  rowStart~ operandFacts# lowestPoint~ lower# highestPoint~ upper# } combineDomains$
{ scoped~ 0 == <-? //
  fileBytes rowStart #l rowStart~ lastRowStart~ >> <-? //
  combineDomains.
  operandFacts~ 0 >> <-? //
  fileBytes rowStart #l rowStart~ lastRowStart~ >> <-? //
  kind~ remainderOp~ == remainderDomain.? // } proveDomain$
{ reserve. label~ firstNegative# reserve. label~ printed#
  133 192 image l firstNegative~ target# negative.
  numberLabel~ target# invoke. printed~ target# jump.
  firstNegative~ target# mark.
  102 65 199 69 0 10 32 65 198 69 2 45 73 131 197 3 247 216 image l digitsLabel~ target# invoke.
  printed~ target# mark. } firstNumber$
{ 72 141 149 240 255 95 0 73 57 213 image l badLabel~ target# above.
  firstNumber. advance. } printNumber$
{ lower~ rightLow# upper~ rightHigh# operandFacts~ rightFacts# unrestricted.
  kind~ addOp~ == plus.? //
  kind~ subtractOp~ == minus.? //
  kind~ multiplyOp~ == multiply.? //
  kind~ remainderOp~ == remainder.? //
  proveDomain. advance. resultTag~ expected# consume.
  kind~ printOp~ eq {1} {0} if :print#
  :print~ 1 eq printNumber.? //
  :print~ 0 eq storeValue.? // } arithmetic$

{Lists use separate two-MiB regions. Array IDs follow first use.
 A missed read keeps the previous destination.} //
{ listCount~ listLimit~ == reject.? //
  listCount~ arrayId# arrayId~ arrays symbol~ l= listCount; } allocateList$
{ scalarRole~ role# recordRole.
  roles stringsAt~ stringArray [l]
  roles listSourceAt~ listOrigin [l]
  arrays symbol~ previousArray [l] previousArray~ arrayId#
  arrayId~ 0 << allocateList.? //
  arrayId~ 4 * =~ lengthOffset#
  lengthOffset~ lengthsBase~ + =~ lengthOffset#
  arrayId~ listBytes~ * =~ arrayBase# } locate$
{ kind~ nameTag~ == reject.! //
  arg~ symbol# locate. advance. } array$
{ lengthOffset~ value# dword. } lengthAddress$
{ arrayBase~ value# dword. } baseAddress$
{ boundList~ -1 == forgetBound.? //
  boundList~ arrayId~ == forgetBound.? // } resize$
{ resize. 199 133 image l lengthAddress. space32. advance. } clearList$
{ resize. 139 133 image l lengthAddress. 61 0 0 8 0 image l listFailure~ target# atLeast.
  69 137 132 132 image l baseAddress. 255 133 image l lengthAddress. } appendCell$
{ appendCell. advance. } append$
{ arrayId~ boundList# lengthOffset~ boundSlot# } chooseBound$
{ 1 boundRead# } trackRead$
{ 1 boundWrite# } trackWrite$
{ image checkOffset #l checkOffset~ indexes l
  kind~ nameTag~ == trackRead.? //
  kind~ writeOp~ == trackWrite.? // } track$
{ arg~ symbol# symbolCheck. roleRow.
  roles cellAt~ :text [l] :text~ textOperand# } checkTextSlot$

{ 73 141 52 4 139 14 72 131 198 4 image l } spanSource$  {rsi = bytes, ecx = length} //
{ 1 cellMode# load. 0 cellMode# advance. } loadSpan$
{ reserve. label~ indexReaderLabel# reserve. label~ indexError# 1 readsIndex# } needIndexReader$
{ readsIndex~ 0 eq needIndexReader.? //
  spanSource. 72 141 60 14 image l            {lea rdi,[rsi+rcx]} //
  indexReaderLabel~ target# invoke.
  131 250 255 image l indexError~ target# unequal. } spanNumber$
{ arg~ symbol# symbolCheck. roleRow. roles cellAt~ :mode [l]
  :mode~ 0 eq loadSet.? //
  :mode~ 0 eq operand.? //
  :mode~ 0 eq <-? //
  loadSpan. spanNumber. } namedIndex$
{ kind~ interpolateTag~ eq {1} {0} if :quoted#
  :quoted~ 1 eq namedIndex.? //
  :quoted~ 0 eq operand.? //
  boundList~ -1 == chooseBound.? //
  boundList~ arrayId~ == track.? //
  139 141 image l lengthAddress. 133 192 121 2 1 200 57 200 image l } index$
{ index. writeOp~ expected# consume.
  115 8 69 137 132 132 image l baseAddress. } update$
{ 65 137 192 image l array. stringArray~ 0 gt reject.? // kind~ selection#
  selection~ appendOp~ == append.? //
  selection~ appendOp~ == update.! // } writeList$
{Only byte input and file loads can populate a packed list.
 Any append, split or indexed write anywhere selects word cells
 for all accesses. A packed load needs one extra opcode byte.} //
{ 65 15 182 132 4 image l } readOctet$  {movzx eax,byte [r12+rax+base]} //
{ 65 139 132 132 image l } readWord$   {mov eax,[r12+rax*4+base]} //
{ listOrigin~ 1 eq readOctet.? //
  listOrigin~ 1 eq readWord.! //
  baseAddress. save. } readCell$
{ reserve. label~ miss# reserve. label~ done#
  miss~ target# atLeast. readCell.
  done~ target# jump.
  miss~ target# mark. reload.
  done~ target# mark. } forwardRead$
{ 28 skip# } shadowRead$
{ chooseBank. 21 skip# shadowWrite~ 1 == shadowRead.? //
  listOrigin~ 1 eq skip;? //
  115 image l skip~ image l readCell. } plainRead$
{ symbol~ 8 mul 524288 add value# dword. } realAddress$
{ 242 65 15 16 132 196 image l baseAddress. } loadDouble$  {movsd xmm0,[r12+rax*8+base]} //
{ 242 65 15 17 132 196 image l baseAddress. } storeDouble$
{ 198 133 image l memoryFlag. 1 image l } installReal$
{ reserve. label~ :miss# :miss~ target# atLeast.
  loadDouble. 242 15 17 133 image l realAddress. setFlag.
  banks~ mixedStore~ eq installReal.? //
  :miss~ target# mark. } readDouble$
{ index. kind~ nameTag~ == reject.! //
  stringArray~ cellMode# arg~ symbol# memoryStore~ storage# destination. 0 cellMode#
  advance. readOp~ expected# consume. stringArray~ 0 eq reuse.? //
  stringArray~ realMode~ eq readDouble.? //
  stringArray~ realMode~ eq <-? //
  kind~ forwardedTag~ == forwardRead.? //
  kind~ forwardedTag~ == plainRead.! // } readList$
{ arg~ symbol# numericStore~ storage# destination.
  139 133 image l lengthAddress. save.
  advance. lengthOp~ expected# consume. } listLength$

{Two values are already in r8d and ecx. Check capacity for the full
 run before storing either one. Remaining literals are immediates.} //
{ kind~ literalTag~ == <-! //
  arg~ extras l advance. literals.. } literals$
{ extraIndex~ extraCount~ == <-? //
  65 199 132 132 image l extraIndex~ 4 * =~ wordOffset#
  arrayBase~ wordOffset~ + =~ startOffset#
  startOffset~ 8 + =~ value# dword.
  extras extraIndex~ immediate [l] immediate~ value# dword.
  extraIndex; putExtra.. } putExtra$
{For long runs, keep the words together in the image. One
 capacity check still covers the full append. Skip the embedded
 data and copy into the list starting after the first pair.} //
{ extraIndex~ extraCount~ eq <-? //
  extras extraIndex~ :word [l] :word~ value# dword.
  extraIndex; constantWords.. } constantWords$
{ 72 141 53 5 0 0 0 image l              {lea rsi,[rip+5]} //
  233 image l extraCount~ 4 mul value# dword. constantWords.
  73 141 188 132 image l arrayBase~ 8 add value# dword.
  185 image l extraCount~ value# dword.
  243 165 image l } copyWords$              {rep movsd} //
{ constantPair~ 1 == reject.! //
  65 137 192 image l extras l- literals. array. stringArray~ 0 gt reject.? // appendOp~ expected# consume. resize.
  extras extraCount #l extraCount~ 2 + =~ runLength#
  139 133 image l lengthAddress. 61 image l capacity~ runLength~ - =~ value# dword.
  listFailure~ target# above.
  69 137 132 132 image l baseAddress. 65 137 140 132 image l arrayBase~ 4 + =~ value# dword.
  0 extraIndex#
  extraCount~ 4 lt putExtra.? //
  extraCount~ 4 ge copyWords.? //
  129 133 image l lengthAddress. runLength~ value# dword. } batch$

{Keep the input cursor unchanged until a space terminates a short
 decimal. Signs, longer numbers and refills use the checked parser.} //
{ 67 137 132 132 image l baseAddress. 65 255 192 image l } storeCell$
{ 65 129 248 0 0 8 0 image l listFailure~ target# atLeast. } checkCapacity$
{ 65 15 182 79 image l digitOffset~ image l   {movzx ecx,byte [r15+offset]} //
  131 249 32 image l accepted~ target# equal.
  131 233 48 131 249 9 image l slow~ target# above.
  107 192 10 1 200 image l                     {eax = eax * 10 + ecx} //
  72 255 194 image l } anotherDigit$           {inc rdx} //
{ reserve. label~ accepted#
  73 141 71 4 76 57 240 image l slow~ target# atLeast.
  65 15 182 7 131 232 48 131 248 9 image l slow~ target# above.
  73 141 87 2 image l                          {lea rdx,[r15+2]} //
  1 digitOffset# anotherDigit.
  2 digitOffset# anotherDigit.
  3 digitOffset# anotherDigit.
  65 128 127 4 32 image l slow~ target# unequal.
  accepted~ target# mark. checkCapacity.
  73 137 215 image l storeCell. cell~ target# jump.
  slow~ target# mark. } shortCell$
{A split whose only use is an immediate length query never
 needs numeric cells. Check the entire tape, including earlier
 callees. Another occurrence keeps the materialized row.} //
{ scanAt~ inc :at# tape :at~ :id [l]
  :id~ rowName~ eq rowUses;? // } rowReference$
{ scanAt~ extentCells~ eq <-? //
  rowUses~ 2 gt <-? //
  tape scanAt~ :tag [l] :tag~ nameTag~ eq rowReference.? //
  scanAt~ 2 add scanAt# rowReferences.. } rowReferences$
{ kind~ nameTag~ eq <-! //
  arg~ rowName~ eq <-! //
  posCell~ 4 add extentCells~ gt <-? //
  tape posCell~ :dest [l] :dest~ nameTag~ eq <-! //
  posCell~ 2 add :at# tape :at~ :tag [l] :tag~ commandTag~ eq <-! //
  :at; tape :at~ :code [l] :code~ commandBase~ add lengthOp~ eq <-! //
  0 rowUses# 0 scanAt# rowReferences.
  rowUses~ 2 eq {1} {0} if lengthOnly# } checkRowUse$
{ reserve. label~ wordSpace# 1 countsWords# } needWordSpace$
{ countsWords~ 0 eq needWordSpace.? //
  reserve. label~ cell# reserve. label~ endRow#
  69 49 192 49 201 image l      {zero word count and in-word flag} //
  cell~ target# mark. getbyteLabel~ target# invoke.
  128 250 10 image l endRow~ target# equal.
  wordSpace~ target# invoke.
  65 129 248 image l capacity~ value# dword. listFailure~ target# above.
  cell~ target# jump. endRow~ target# mark.
  68 137 133 image l lengthAddress. } countWords$
{ arg~ rowName# array. resize. splitOp~ expected# consume.
  stringArray~ 0 gt reject.? // 0 lengthOnly# checkRowUse.
  lengthOnly~ 1 eq countWords.? //
  lengthOnly~ 1 eq <-? //
  reserve. label~ cell# reserve. label~ slow# reserve. label~ endRow#
  1 readsRows# reserve. label~ separator#
  69 49 192 image l cell~ target# mark. shortCell.
  getbyteLabel~ target# invoke. 128 250 10 image l endRow~ target# equal.
  128 250 32 image l separator~ target# atMost.
  128 250 128 image l separator~ target# atLeast.
  checkCapacity. signedfirstLabel~ target# invoke. storeCell.
  128 250 32 image l cell~ target# equal.
  128 250 10 image l endRow~ target# equal.
  separator~ target# mark. rowSpace~ target# invoke. cell~ target# jump.
  endRow~ target# mark.
  68 137 133 image l lengthAddress. } readRow$
{ chars textAt~ character [l] textAt; } nextByte$
{ textAt~ textEnd~ == <-? //
  nextByte. getbyteLabel~ target# invoke.
  128 250 image l character~ image l miss~ target# unequal. testBytes.. } testBytes$
{ reserve. label~ miss# reserve. label~ tested# reserve. label~ discard#
  arg~ textAt# testBytes.
  reserve. label~ checkTerminator#
  getbyteLabel~ target# invoke. 128 250 13 image l checkTerminator~ target# unequal.
  getbyteLabel~ target# invoke. checkTerminator~ target# mark.
  128 250 10 image l miss~ target# unequal.
  184 1 0 0 0 image l tested~ target# jump.
  discard~ target# mark. getbyteLabel~ target# invoke.
  miss~ target# mark. 128 250 10 image l discard~ target# unequal.
  49 192 image l tested~ target# mark. 185 1 0 0 0 image l
  advance. kind~ sameOp~ == reject.! //
  equalOp~ kind# comparison. } testLine$
{ signedLabel~ target# invoke. newlineLabel~ target# invoke.
  unrestricted. storeValue. } bindInputNumber$
{ arg~ pending~ == reject.! //
  pending~ symbol# lineRole~ role# recordRole.
  advance. kind~ lineKind#
  lineKind~ storeTag~ eq bindInputNumber.? //
  lineKind~ storeTag~ eq <-? //
  lineKind~ textTag~ == testLine.? //
  lineKind~ textTag~ == readRow.! // } consumeLine$
{ pending~ symbol# memoryStore~ storage# destination.
  signedLabel~ target# invoke. newlineLabel~ target# invoke. save. remember. } readNumber$
{ advance. kind~ inputKind#
  inputKind~ interpolateTag~ == consumeLine.? //
  inputKind~ interpolateTag~ == readNumber.! // } readInput$
{Binary streams use the same input cursor as decimal rows. Carry
 distinguishes EOF from a real newline, including after a refill.} //
{ 67 136 148 4 image l baseAddress.  {mov [r12+r8+base],dl} //
  65 255 192 image l } storeOctet$
{ 137 208 image l storeCell. } widenInput$
{ resize. reserve. label~ readMore# reserve. label~ inputDone#
  69 49 192 image l                   {xor r8d,r8d} //
  readMore~ target# mark. getbyteLabel~ target# invoke.
  inputDone~ target# below.
  checkCapacity. listOrigin~ 1 eq storeOctet.? //
  listOrigin~ 1 eq widenInput.! //
  readMore~ target# jump. inputDone~ target# mark.
  68 137 133 image l lengthAddress. advance. } readBytes$

{Reserve the entire output range before copying. A malformed cell
 takes the failure path without publishing a prefix of the image.} //
{ 133 192 image l fileFailure~ target# equal. } rejectNul$
{ 67 15 182 132 4 image l baseAddress. } copyOctet$
{ 67 139 132 132 image l baseAddress.
  61 255 0 0 0 image l badLabel~ target# above. } copyWord$
{ reserve. label~ copyMore# reserve. label~ copyDone#
  139 141 image l lengthAddress.     {mov ecx,length} //
  73 141 84 13 0 image l             {lea rdx,[r13+rcx]} //
  72 141 133 0 0 96 0 image l        {lea rax,[rbp+0x600000]} //
  72 57 194 image l badLabel~ target# above.
  69 49 192 image l copyMore~ target# mark.
  65 57 200 image l copyDone~ target# equal.
  listOrigin~ 1 eq copyOctet.? //
  listOrigin~ 1 eq copyWord.! //
  packingPath~ 1 == rejectNul.? //
  65 136 69 0 73 255 197 image l     {mov [r13],al / inc r13} //
  65 255 192 image l copyMore~ target# jump.
  copyDone~ target# mark. } packBytes$
{ 1 binaryOutput# 0 packingPath# packBytes. advance. } writeBytes$

{Read a file relative to the working directory. The path occupies
 one page after the file buffer. The next page holds open_how.
 BENEATH and NO_SYMLINKS apply to the entire path lookup.} //
{ 129 189 image l lengthAddress. 255 15 0 0 image l
  badLabel~ target# above.
  65 85 image l                      {save output cursor} //
  76 141 173 0 16 32 0 image l       {lea r13,[rbp+0x201000]} //
  1 packingPath# packBytes. 65 198 69 0 0 image l   {terminate the path} //
  65 93 image l                      {restore output cursor} //
  184 181 1 0 0 image l              {openat2} //
  191 156 255 255 255 image l        {AT_FDCWD} //
  72 141 181 0 16 32 0 image l       {path} //
  72 141 149 0 32 32 0 image l       {open_how, initially zero} //
  199 2 0 8 0 0 image l              {O_RDONLY and O_NONBLOCK} //
  199 66 16 12 0 0 0 image l         {resolve flags} //
  65 186 24 0 0 0 15 5 image l       {sizeof open_how, syscall} //
  72 133 192 image l fileFailure~ target# negative.
  137 195 65 86 65 87 image l        {set fd, save stdin bounds} //
  69 49 255 69 49 246 image l        {force a file refill} //
  readBytes.
  65 95 65 94 137 223 image l        {restore stdin, mov edi,ebx} //
  184 3 0 0 0 15 5 49 219 image l } loadBytes$  {close and select stdin} //
{ listKind~ byteLoadOp~ eq reject.? //
  listKind~ byteInputOp~ eq reject.? //
  listKind~ byteOutputOp~ eq reject.? // } prohibitBytes$
{ pending~ symbol# locate. kind~ listKind#
  stringArray~ 0 gt prohibitBytes.? //
  listKind~ byteLoadOp~ == loadBytes.? //
  listKind~ byteLoadOp~ == <-? //
  listKind~ byteInputOp~ == readBytes.? //
  listKind~ byteInputOp~ == <-? //
  listKind~ byteOutputOp~ == writeBytes.? //
  listKind~ byteOutputOp~ == <-? //
  listKind~ clearOp~ == clearList.? //
  listKind~ clearOp~ == <-? //
  listKind~ nameTag~ == listLength.? //
  listKind~ nameTag~ == readList.! // } namedList$
{Print to the buffered output. Reserve room for sign and digits
 before either conversion.} //
{ 65 198 69 0 image l octet~ image l 73 255 197 image l } putByte$
{ textAt~ textEnd~ == <-? //
  nextByte. character~ octet# putByte. putText.. } putText$
{ load. reserve. label~ suffixDigits#
  133 192 15 137 image l suffixDigits~ target# relative.
  45 octet# putByte. 247 216 image l
  suffixDigits~ target# mark. digitsLabel~ target# invoke. advance. } printSuffix$
{ 72 141 149 112 255 95 0 73 57 213 image l badLabel~ target# above. } reserveText$
{For a signed 32-bit dividend and a divisor through 2^8,
 the exact decimal coefficient fits in 15 significant digits.
 Split the unsigned magnitude so INT_MIN and negative fractions
 below one both print with the correct sign.} //
{ reserve. label~ magnitude#
  133 192 15 137 image l magnitude~ target# relative.  {test eax,eax / jns} //
  45 octet# putByte. 247 216 image l                 {neg eax} //
  magnitude~ target# mark. } unsignedMagnitude$
{ reserve. label~ fractionEnd# reserve. label~ nextDecimal#
  emitMask. fractionEnd~ target# equal.
  46 octet# putByte. nextDecimal~ target# mark.
  107 192 10 image l                            {imul eax,eax,10} //
  137 194 193 234 image l exponent~ image l     {mov edx,eax / shr edx,exponent} //
  128 194 48 65 136 85 0 73 255 197 image l     {write one digit and advance r13} //
  emitMask. nextDecimal~ target# unequal.
  fractionEnd~ target# mark. } printRemainder$
{ arg~ divisor# 0 exponent# 0 masked# findMask.
  masked~ 1 eq reject.! //
  exponent~ 8 gt reject.? //
  reserveText. 10 octet# putByte. 32 octet# putByte.
  unsignedMagnitude. 80 193 232 image l exponent~ image l   {push rax / shr eax,exponent} //
  digitsLabel~ target# invoke. 88 image l                   {pop rax} //
  divisor~ dec upper# printRemainder. advance. } printQuotient$
{The affine numerator can exceed a signed word. Widen before
 applying either constant. Only the integer part is passed to
 the unsigned decimal printer. The low bits give the fraction.} //
{ limits scaleAt~ :base [l] :base~ divisor# scaleAt;
  limits scaleAt~ :factor [l] scaleAt; limits scaleAt~ :bias [l]
  0 exponent# 0 masked# findMask. masked~ 1 eq reject.! //
  exponent~ 5 gt reject.? //
  72 99 192 image l                            {movsxd rax,eax} //
  72 105 192 image l :factor~ value# dword.     {imul rax,rax,factor} //
  72 5 image l :bias~ value# dword. } scaleNumerator$  {add rax,bias} //
{ scaleNumerator.
  reserve. label~ :positive#
  72 133 192 15 137 image l :positive~ target# relative.
  45 octet# putByte. 72 247 216 image l         {neg rax} //
  :positive~ target# mark.
  80 72 193 232 image l exponent~ image l
  digitsLabel~ target# invoke. 88 image l
  divisor~ dec upper# printRemainder. advance. } scaledDigits$
{ arg~ scaleAt# reserveText. 10 octet# putByte. 32 octet# putByte.
  scaledDigits. } printScaled$
{ arg~ scaleAt# advance. kind~ loadTag~ eq reject.! //
  load. reserveText. 32 octet# putByte. scaledDigits. } scaledItem$
{ 32 octet# putByte. arg~ textAt# putText. advance. } textItem$
{ kind~ textTag~ eq <-! //
  reserveText. textItem. moreText.. } moreText$
{ reserveText. 10 octet# putByte. textItem. moreText.
  kind~ suffixTag~ == printSuffix.? //
  printOp~ expected# consume. } printText$
{Text cells are offsets into immutable length-prefixed spans.
 Lists occupy the first 32 banks. Live handles move together
 when the compiler-generated collector reclaims old rows.} //
{ conditionOffset~ 4 add value# dword. } arenaCursor$
{ capacity~ 8 mul listBytes# mappingSize~ patch# listLimit~ listBytes~ mul value# write32. } widenLists$
{The first 64 MiB of text holds the literal pool and live spans.
 The second is scratch. Linux backs only the pages we touch.
 A high bit in an old length means that this span has already
 moved. Repeated handles receive the same new offset.} //
{ conditionOffset~ 8 add value# dword. } collectionPoint$
{ 1024 1024 mul :mib# 64 :mib~ mul arenaBytes# listLimit~ listBytes~ mul arenaBase#
  arenaBase~ arenaBytes~ add arenaLimit#
  reserve. label~ collectEntry# 0 hasAllocation#
  mappingSize~ patch# arenaLimit~ arenaBytes~ add 8 add value# write32.
  199 133 image l collectionPoint. 48 :mib~ mul arenaBase~ add value# dword.

  {Copy literal spans once before any script runs. The binding
   stack is free after scope resolution and holds the pool in
   source order until the linker appends it to the image.} //
  bindings l- reserve. label~ poolLabel#
  72 141 53 image l poolLabel~ target# relative.       {lea rsi,[rip+pool]} //
  73 141 188 36 image l arenaBase~ value# dword.       {lea rdi,[r12+base]} //
  185 image l image poolSizePatch #l space32. 243 164 image l
  199 133 image l arenaCursor. image arenaPatch #l space32. } openArena$
{ poolIndex~ poolBytes~ eq <-? //
  bindings poolIndex~ :byte [l] :byte~ image l poolIndex; appendPool.. } appendPool$
{Collect between operations, never in a partially written span.
 The source of a split lives in eax. It is a root even when it
 is also the destination of the next assignment.} //
{ 1 hasAllocation# reserve. label~ :ready#
  139 149 image l arenaCursor. 59 149 image l collectionPoint.
  :ready~ target# below. collectEntry~ target# invoke. :ready~ target# mark. } pollArena$
{ 49 192 image l pollArena. } pollEmpty$
{Visit one handle at r8. Skip zero and the permanent literals.
 RDI advances only on the first visit. The list loop owns r9.} //
{ reserve. label~ :done# reserve. label~ :moved#
  visitEntry~ target# mark.
  65 139 0 61 image l dynamicStart~ value# dword.  {mov eax,[r8] / cmp eax,start} //
  :done~ target# below.
  73 141 52 4 139 14 133 201 image l      {rsi = source / test length} //
  :moved~ target# negative.
  72 137 248 76 41 224 45 image l arenaBytes~ value# dword.  {eax = new offset} //
  72 137 242 131 193 4 243 164 image l    {remember source and copy header plus bytes} //
  15 186 232 31 137 2 137 193 image l     {set bit 31, forward the original header} //
  :moved~ target# mark.
  15 186 241 31 65 137 8 image l          {clear bit 31 / mov [r8],ecx} //
  :done~ target# mark. 195 image l } emitVisitor$
{ visitEntry~ target# invoke. } visitHandle$
{ reserve. label~ :skip# roles bankAt~ :bank [l]
  :bank~ mixedStore~ eq {memoryFlags~} {flagsBase~} if :flags#
  :bank~ mixedStore~ eq {memoryBase~} {0} if :base#
  128 189 image l :flags~ symbol~ add value# dword. 0 image l :skip~ target# equal.
  76 141 133 image l symbol~ 4 mul :base~ add value# dword.  {lea r8,[rbp+slot]} //
  visitHandle. :skip~ target# mark. } scalarRoot$
{ arrays symbol~ :id [l] :id~ 0 lt <-? //
  reserve. label~ :next# reserve. label~ :end#
  68 139 141 image l :id~ 4 mul lengthsBase~ add value# dword.  {r9d = length} //
  69 133 201 image l :end~ target# equal.
  77 141 132 36 image l :id~ listBytes~ mul value# dword.     {r8 = first cell} //
  :next~ target# mark. visitHandle.
  73 131 192 4 65 255 201 image l :next~ target# unequal.
  :end~ target# mark. } listRoot$
{ rootIndex~ slotCount~ eq <-? //
  rootIndex~ symbol# roleRow.
  roles cellAt~ :scalar [l] :scalar~ 1 eq scalarRoot.? //
  roles stringsAt~ :list [l] :list~ 1 eq listRoot.? //
  rootIndex; emitRoots.. } emitRoots$
{After the move, allow at least half of the remaining space
 before the next scan, even when the retained set is large.} //
{ 72 137 249 76 41 225 129 233 image l arenaBytes~ value# dword.
  137 141 image l arenaCursor.                         {ecx = new cursor} //
  141 129 image l arenaLimit~ value# dword. 209 232 image l
  137 133 image l collectionPoint.                    {eax = midpoint} //
  129 233 image l dynamicStart~ value# dword.
  73 141 180 36 image l scratchStart~ value# dword.
  73 141 188 36 image l dynamicStart~ value# dword.
  243 164 88 195 image l } restoreSpans$              {copy back, pop rax, ret} //
{ arenaBase~ poolBytes~ add dynamicStart# dynamicStart~ arenaBytes~ add scratchStart#
  reserve. label~ visitEntry# emitVisitor.
  collectEntry~ target# mark. 80 73 141 188 36 image l scratchStart~ value# dword.
  73 137 224 image l visitHandle.                      {r8 = saved argument at rsp} //
  0 rootIndex# emitRoots. restoreSpans. } emitCollector$
{ poolLabel~ target# mark. bindings poolBytes #l
  poolSizePatch~ patch# poolBytes~ value# write32.
  arenaPatch~ patch# arenaBase~ poolBytes~ add value# write32.
  0 poolIndex# appendPool. hasAllocation~ 1 eq emitCollector.? // } finishArena$
{ 139 133 image l arenaCursor. } readCursor$
{ 72 141 20 15 76 41 226 image l         {rdx = rdi + rcx - r12} //
  72 129 250 image l arenaLimit~ value# dword.
  listFailure~ target# above. } fitSpan$
{ 137 149 image l arenaCursor. } commitCursor$
{The destination is always the unallocated tail. For up to eight
 bytes copy one machine word and commit only the actual length.
 The padding is never published or counted as spare capacity.} //
{ 131 249 8 119 11 image l          {cmp ecx,8 / ja long} //
  76 139 30 76 137 31 image l       {mov r11,[rsi] / mov [rdi],r11} //
  72 1 207 235 2 image l            {add rdi,rcx / skip rep movsb} //
  243 164 image l } appendBytes$
{ readCursor. 73 141 124 4 4 image l      {lea rdi,[r12+rax+4]} //
  fitSpan. 137 79 252 image l              {store length} //
  commitCursor. appendBytes. } copySpan$
{ textAt~ textEnd~ eq <-? //
  nextByte. character~ bindings l literalBytes.. } literalBytes$
{ bindings :offset #l
  184 image l arenaBase~ :offset~ add value# dword.  {mov eax,handle} //
  textWidth~ bindings l 0 0 0 bindings l arg~ textAt# literalBytes. advance. } literalSpan$
{ 1 cellMode# arg~ symbol# memoryStore~ storage# destination.
  0 cellMode# save. remember. advance. } saveSpan$
{ spanSource. 76 137 239 image l         {mov rdi,r13} //
  72 141 20 15 72 41 234 image l         {rdx = end relative to rbp} //
  72 129 250 0 0 96 0 image l badLabel~ target# above.
  243 164 73 137 253 image l } printSpan$   {rep movsb / mov r13,rdi} //
{ reserveText. 32 octet# putByte. printSpan. } spanItem$
{ reserveText. 10 octet# putByte. spanItem. advance. } spanLine$

{Split using the input reader's Unicode whitespace table. RSI
 scans the original span, R10 holds its end and R9 the start of
 a pending word. Flush that word once at a separator or EOF.} //
{ reserve. label~ :empty#
  77 133 201 image l :empty~ target# equal.  {test r9,r9} //
  checkCapacity. 86 image l                   {save cursor} //
  76 137 217 76 41 201 76 137 206 image l     {rcx = r11 - r9 / rsi = r9} //
  copySpan. storeCell. 94 69 49 201 image l   {restore cursor and clear r9} //
  :empty~ target# mark. } flushWord$
{ resize. pollArena. spanSource. reserve. label~ :scan# reserve. label~ :end#
  reserve. label~ nonspace#
  76 141 20 14 69 49 192 69 49 201 image l  {r10 = rsi + rcx, zero count and start} //
  :scan~ target# mark. 73 137 243 76 57 214 image l
  :end~ target# atLeast.
  spanByte.
  {No byte between ASCII space and the first multibyte lead
   can start a Unicode whitespace sequence.} //
  128 250 32 118 9 128 250 194 image l nonspace~ target# below.
  1 scanningSpan# classifySpace. 0 scanningSpan#
  flushWord. :scan~ target# jump.
  nonspace~ target# mark.
  77 133 201 77 15 68 203 image l             {if no pending word, r9 = r11} //
  :scan~ target# jump.
  :end~ target# mark. flushWord.
  68 137 133 image l lengthAddress. advance. } splitSpan$

{Join into a new span, leaving the source cells untouched.
 Check the separator and each cell before copying.} //
{ arg~ symbol# locate. stringArray~ 1 eq reject.! //
  advance. kind~ memoryTag~ eq reject.! //
  reserve. label~ :next# reserve. label~ :cell# reserve. label~ :end#
  pollEmpty. readCursor. 65 137 193 73 141 124 4 4 image l  {r9d = handle, rdi = output} //
  69 49 192 49 201 image l fitSpan.
  :next~ target# mark. 68 59 133 image l lengthAddress. :end~ target# atLeast.
  69 133 192 image l :cell~ target# equal.
  185 1 0 0 0 image l fitSpan. 198 7 32 72 255 199 image l
  :cell~ target# mark. 67 139 132 132 image l baseAddress.
  spanSource. fitSpan. appendBytes. 65 255 192 image l :next~ target# jump.
  :end~ target# mark. commitCursor.
  68 41 202 131 234 4 image l                {length = end - handle - 4} //
  67 137 20 12 68 137 200 image l saveSpan. } joinSpan$

{A single string may replace a cell, append, or split.
 An indexed miss retains the original cell.} //
{ 65 137 192 image l array. stringArray~ 1 eq reject.! //
  kind~ :op# :op~ splitOp~ eq splitSpan.? //
  :op~ splitOp~ eq <-? //
  :op~ appendOp~ eq append.? //
  :op~ appendOp~ eq update.! // } spanList$
{ kind~ :action#
  :action~ memoryTag~ eq saveSpan.? //
  :action~ memoryTag~ eq <-? //
  :action~ printOp~ eq spanLine.? //
  :action~ printOp~ eq <-? //
  spanList. } useSpan$
{ loadSpan. useSpan. } storedSpan$

{Refills preserve r8 and r9. Keep the next byte offset and
 the row handle in those registers until the terminating LF.} //
{ pollEmpty. readCursor. 65 137 193 68 141 64 4 image l
  65 129 248 image l arenaLimit~ value# dword. listFailure~ target# above.
  reserve. label~ :read# reserve. label~ :end#
  :read~ target# mark. getbyteLabel~ target# invoke.
  128 250 10 image l :end~ target# equal.
  65 129 248 image l arenaLimit~ value# dword. listFailure~ target# atLeast.
  67 136 20 4 65 255 192 image l :read~ target# jump.
  :end~ target# mark. 68 137 194 image l commitCursor.
  68 41 202 131 234 4 67 137 20 12 68 137 200 image l
  pending~ arg# saveSpan. } retainInput$
{ pending~ symbol# symbolCheck. roleRow. roles cellAt~ :text [l]
  :text~ 2 ge reject.? //
  :text~ 1 eq retainInput.? //
  :text~ 0 eq readInput.? // } inputStatement$
{ arg~ pending# advance. kind~ following#
  following~ inputOp~ eq inputStatement.? //
  following~ inputOp~ eq namedList.! // } nameStatement$
{ kind~ textTag~ eq <-! //
  advance. countText.. } countText$
{An integer default for a word read must survive a miss.
 Render it with the ordinary signed writer into a private buffer.
 Only its text enters the arena.} //
{ 80 image l pollEmpty. 88 image l
  65 85 72 131 236 16 73 137 229 image l    {save r13 / reserve 16 bytes / r13 = rsp} //
  unsignedMagnitude. digitsLabel~ target# invoke.
  72 137 230 76 137 233 72 41 225 image l   {rsi = rsp / rcx = r13 - rsp} //
  copySpan. 72 131 196 16 65 93 image l saveSpan. } wordDefault$
{ checkTextSlot. textOperand~ 1 eq wordDefault.? //
  textOperand~ 0 eq popValue.? //
  textOperand~ 2 ge reject.? // } storeMemory$
{ kind~ textTag~ eq <-! //
  literalSpan. 65 137 192 image l appendCell. appendStrings.. } appendStrings$
{ array. stringArray~ 1 eq reject.! //
  kind~ appendOp~ eq {1} {0} if isBatch# } inspectAppend$
{ rawStart~ posCell# advance. } rewindText$
{ posCell~ 2 sub rawStart# countText.
  kind~ memoryTag~ eq {1} {0} if :binding#
  kind~ nameTag~ eq {1} {0} if :named#
  :named~ :binding~ add 0 eq rewindText.? //
  :named~ :binding~ add 0 eq printText.? //
  :named~ :binding~ add 0 eq <-? //
  0 isBatch# :named~ 1 eq inspectAppend.? //
  rewindText.
  isBatch~ 1 eq appendStrings.? //
  isBatch~ 1 eq advance.? //
  isBatch~ 1 eq advance.? //
  isBatch~ 1 eq <-? //
  literalSpan. useSpan. } stringStatement$

{ loadSpan. spanItem. } stringItem$
{ reserve. label~ positive#
  65 198 69 0 32 73 255 197 68 137 192 133 192 15 137 image l positive~ target# relative.
  65 198 69 0 45 73 255 197 247 216 image l positive~ target# mark.
  digitsLabel~ target# invoke. advance. } followingNumber$
{ 72 141 149 224 255 95 0 73 57 213 image l badLabel~ target# above.
  65 137 200 image l firstNumber. followingNumber. } printPair$
{A joined list is one printed string. On an empty list the
 string still gets a space, unlike an empty argument line.} //
{ arg~ symbol# locate.
  131 189 image l lengthAddress. 0 image l
  reserve. label~ hasItems# hasItems~ target# unequal.
  reserveText. 32 octet# putByte. hasItems~ target# mark. } emptyJoin$
{ 72 141 149 255 255 95 0 73 57 213 image l badLabel~ target# above.
  10 octet# putByte. arg~ 0 gt emptyJoin.? // advance. } startLine$
{ load. 133 192 image l reserve. label~ skipItem# skipItem~ target# equal. } testItem$
{ skipItem~ target# mark. } afterItem$
{ load. 65 137 192 image l followingNumber. } numericItem$
{ arg~ printFlagSlot# printFlagSlot~ 0 >> testItem.? //
  advance. kind~ loadTag~ == reject.! //
  72 141 149 240 255 95 0 73 57 213 image l badLabel~ target# above.
  checkTextSlot. textOperand~ 2 ge reject.? //
  textOperand~ 1 eq stringItem.? //
  textOperand~ 0 eq numericItem.? //
  printFlagSlot~ 0 >> afterItem.? // } printItem$
{A runtime fold leaves the condition true only on the empty
 input. Its length slot follows all installed library names.} //
{ load. 133 192 image l isEqual. saveCondition. } emptyCondition$
{ arg~ 1 >> emptyCondition.? //
  arg~ 1 >> <-? //
  198 133 image l conditionOffset~ value# dword. arg~ image l } setLineCondition$
{ trackCondition~ 1 == setLineCondition.? // advance. } lineCondition$

{ 137 195 image l publishstatusLabel~ target# jump. advance. } exitStatus$

{Dispatch once per expression. Further literals after a pair
 belong to a constant list append.} //
{ 0 constantPair# } dynamic$
{Keep the first operand in eax. Load the second directly into ecx
 including the conditional memory selection for a mixed binding.} //
{ 128 189 image l memoryFlag. 0 image l
  15 69 141 image l memoryAddress. } secondMemory$
{ 185 image l arg~ value# dword. arg~ lower# arg~ upper# } secondLiteral$
{ kind~ interpolateTag~ eq loadSet.? //
  kind~ loadTag~ == reject.! //
  dynamic. arg~ symbol# slot. checkRead. readRange.
  registerLoop~ 1 == secondRegister.? //
  registerLoop~ 1 == <-? //
  139 141 image l emitSlot.
  banks~ mixedStore~ == secondMemory.? // } secondLoad$
{ checkTextSlot. textOperand~ 1 eq <-! //
  dynamic. 80 image l loadSpan. spanNumber. 137 193 88 image l
  1 convertedWord# } secondWord$
{ unrestricted. 0 convertedWord#
  kind~ interpolateTag~ eq secondWord.? //
  convertedWord~ 1 eq <-? //
  kind~ literalTag~ == secondLiteral.? //
  kind~ literalTag~ == secondLoad.! //
  advance. } secondOperand$
{An unsigned byte times 2, 4 or 8 plus a signed byte fits a
 signed word at both steps. Match a single register temporary,
 read back immediately and overwritten by the second operation.
 No other binding or intermediate check may disappear.} //
{ 64 rexBits~ add :prefix# :prefix~ image l } emitExtension$
{ 69 scaleCode# } doubled$     {scale 2, no base} //
{ 133 scaleCode# } quadrupled$ {scale 4, no base} //
{ 197 scaleCode# } eightfold$  {scale 8, no base} //
{ scaleInput~ symbol# assignedRegister.
  registerField~ scaleCode~ add scaleCode#
  registerIndex~ 4 lt {2} {0} if rexBits# } scaleIndex$
{Emit lea directly into the result register. REX.X selects an
 extended index and REX.R an extended destination. A forwarded
 operand already in eax uses the default index field.} //
{ 0 rexBits# scaleInput~ 0 gt scaleIndex.? //
  arg~ symbol# assignedRegister.
  registerIndex~ 4 lt {4} {0} if rexBits~ add rexBits#
  rexBits~ 0 gt emitExtension.? //
  registerField~ 4 add :modrm#
  141 image l :modrm~ image l scaleCode~ image l offsetValue~ value# dword.
  numericStore~ storage# destination. } emitScale$
{ 0 offsetValue~ sub offsetValue# addOp~ kind# } subtractOffset$
{ advance. kind~ multiplyOp~ eq <-! //
  advance. kind~ resultTag~ eq <-! //
  advance. kind~ storeTag~ eq <-! //
  arg~ :temporary# advance. kind~ loadTag~ eq <-! //
  arg~ :temporary~ eq <-! //
  advance. kind~ literalTag~ eq <-! //
  arg~ -128 lt <-? //
  arg~ 127 gt <-? //
  arg~ offsetValue# advance.
  kind~ subtractOp~ eq subtractOffset.? //
  kind~ addOp~ eq <-! //
  advance. kind~ resultTag~ eq <-! //
  advance. kind~ storeTag~ eq <-! //
  arg~ :temporary~ eq <-! //
  emitScale. unrestricted.
  leftLow~ scaleFactor~ mul offsetValue~ add lower#
  leftHigh~ scaleFactor~ mul offsetValue~ add upper#
  saveRange. remember. advance. 1 combinedScale# } scaledByte$
{ measuredLoop~ 1 eq <-! //
  leftLow~ 0 lt <-? //
  leftHigh~ 255 gt <-? //
  0 scaleCode# arg~ 2 eq doubled.? //
  arg~ 4 eq quadrupled.? //
  arg~ 8 eq eightfold.? //
  scaleCode~ 0 eq <-? //
  posCell~ :resume# arg~ scaleFactor# scaledByte.
  combinedScale~ 1 eq <-? //
  :resume~ posCell# literalTag~ kind# scaleFactor~ arg# } tryScale$
{When the next operand is a literal modulus, leave the dividend
 in eax. A bound inferred from a variable still uses the ordinary
 operand path so the read and its initialization check execute.} //
{ posCell~ extentCells~ == <-? //
  tape posCell~ nextKind [l] nextKind~ commandTag~ == <-! //
  posCell~ 1 + =~ nextCell# tape nextCell~ nextValue [l]
  nextValue~ commandBase~ + =~ followingOp# followingOp~ remainderOp~ == <-! //
  arg~ divisor# 0 exponent# findMask.
  masked~ 0 == <-? //
  arg~ lower# arg~ upper# 0 operandFacts# advance. arithmetic. } literalModulus$
{The library compares the incoming item with the accumulator,
 then overrides that choice on the first visit. Keep its final
 ordinal test observable. A register pass starts at index one.} //
{ 137 194 image l } keepItem$  {mov edx,eax} //
{ 15 76 193 image l } smaller$  {cmovl eax,ecx} //
{ 15 79 193 image l } larger$   {cmovg eax,ecx} //
{ arg~ symbol# slot. checkRead.
  131 189 image l emitSlot. 0 image l
  15 68 194 image l isEqual. trackCondition~ 1 == saveCondition.? // } firstItem$
{ registerLoop~ 0 == keepItem.? //
  57 193 image l  {cmp ecx,eax} //
  kind~ minimumTag~ == smaller.? //
  kind~ maximumTag~ == larger.? //
  registerLoop~ 0 == firstItem.? //
  unrestricted. advance. storeValue. } extremum$
{ kind~ addOp~ eq <-? //
  kind~ subtractOp~ eq <-? //
  kind~ multiplyOp~ eq <-? //
  kind~ remainderOp~ eq <-? //
  selectComparison. inverse~ 0 eq reject.? // } requireNumericUse$
{ lower~ leftLow# upper~ leftHigh# operandSlot~ leftSlot# operandFacts~ leftFacts#
  0 scaleInput# 0 combinedScale# kind~ literalTag~ eq tryScale.? //
  combinedScale~ 1 eq <-? //
  0 masked# kind~ literalTag~ == literalModulus.? //
  masked~ 1 == <-? //
  secondOperand. kind~ operation#
  {A numeric consumer may parse a text cell. In a print pair
   or list append, converting it would change the spelling.} //
  leftWord~ convertedWord~ add 0 gt requireNumericUse.? //
  operation~ minimumTag~ == extremum.? //
  operation~ minimumTag~ == <-? //
  operation~ maximumTag~ == extremum.? //
  operation~ maximumTag~ == <-? //
  operation~ printOp~ == printPair.? //
  operation~ printOp~ == <-? //
  operation~ literalTag~ == batch.? //
  operation~ literalTag~ == <-? //
  operation~ nameTag~ == batch.? //
  operation~ nameTag~ == <-? //
  operation~ addOp~ == arithmetic.? //
  operation~ addOp~ == <-? //
  operation~ subtractOp~ == arithmetic.? //
  operation~ subtractOp~ == <-? //
  operation~ multiplyOp~ == arithmetic.? //
  operation~ multiplyOp~ == <-? //
  operation~ remainderOp~ == arithmetic.? //
  operation~ remainderOp~ == <-? //
  comparison. } binary$
{The measured loop already owns both operands. Use the source
 register in the ModR/M reg field and the left operand as r/m.
 R8 through R11 need the corresponding REX extension bit.} //
{ pairLeft~ symbol# assignedRegister.
  registerCode~ :target# registerIndex~ 4 lt {1} {0} if :baseBit#
  pairRight~ symbol# assignedRegister.
  registerIndex~ 4 lt {4} {0} if :baseBit~ add rexBits#
  rexBits~ 0 gt emitExtension.? //
  pairOpcode~ image l 192 registerField~ add :target~ add :encoding#
  :encoding~ image l } registerPair$
{ selectComparison. inverse~ 0 eq <-? //
  advance. kind~ skipItemTag~ eq <-! //
  57 pairOpcode# registerPair. skipToIncrement. 1 usedPair# } registerFilter$
{ 1 pairOpcode# } registerSum$
{ 41 pairOpcode# } registerDifference$
{ pairLeft~ symbol# numericStore~ storage# destination. remember. } bindPair$
{The filter contributes four records, the sum five, and the
 increment one. In between, accept only a checked affine map
 that writes one result slot. No aliases with the input, cutoff
 or total are possible if the register assignments below match.} //
{ filterCutoff~ symbol# assignedRegister.
  registerIndex~ 3 eq <-! //
  1 boundCutoff# } registerCutoff$
{ tape mapAt~ mapKind [l] mapAt;
  tape mapAt~ mapValue [l] mapAt; } mapPair$
{ mapLiteral~ 1 lt <-? //
  mapLiteral~ 8 gt <-? //
  mapLiteral~ packedScale# 1 mapAccepted# } acceptScale$
{ mapLiteral~ -128 lt <-? //
  mapLiteral~ 127 gt <-? //
  mapOp~ addOp~ eq {1} {-1} if :sign#
  mapLiteral~ :sign~ mul packedOffset# 1 mapAccepted# } acceptOffset$
{ 0 mapAccepted# mapPair. mapKind~ loadTag~ eq <-! //
  mapValue~ mapInput~ eq <-! //
  mapPair. mapKind~ literalTag~ eq <-! //
  mapValue~ mapLiteral# mapPair. mapKind~ commandTag~ eq <-! //
  mapValue~ commandBase~ add mapOp#
  mapPair. mapKind~ resultTag~ eq <-! //
  mapPair. mapKind~ storeTag~ eq <-! //
  mapValue~ pairRight~ eq <-! //
  mapOp~ multiplyOp~ eq acceptScale.? //
  mapOp~ addOp~ eq acceptOffset.? //
  mapOp~ subtractOp~ eq acceptOffset.? // } inspectMap$
{ mapOp~ multiplyOp~ eq {1} {0} if mapAccepted#
  mapAccepted~ 0 eq <-? //
  pairRight~ mapInput# inspectMap.
  mapOp~ multiplyOp~ eq {0} {mapAccepted~} if mapAccepted# } inspectOffset$
{ 0 mapAccepted#
  filterCells~ 30 eq {1} {0} if :single#
  filterCells~ 40 eq {1} {0} if :double#
  :single~ :double~ add 0 eq <-? //
  pairRight~ symbol# assignedRegister.
  registerIndex~ 3 boundCutoff~ add eq <-! //
  itemSlot~ mapInput# inspectMap. mapAccepted~ 0 eq <-? //
  filterCells~ 40 eq inspectOffset.? //
  mapAccepted~ mappedFilter# } inspectTransform$
{ itemStride~ 1 eq <-! //
  pairOpcode~ 1 eq <-! //
  firstMiss~ 0 lt <-? //
  posCell~ loopWork~ sub filterCells#
  loopWork~ mapAt# mapPair. mapKind~ loadTag~ eq <-! //
  mapValue~ itemSlot~ eq <-! //
  mapPair. mapValue~ filterCutoff#
  mapKind~ loadTag~ eq registerCutoff.? //
  mapKind~ literalTag~ eq {1} {boundCutoff~} if 1 eq <-! //
  mapPair. mapKind~ commandTag~ eq <-! //
  mapValue~ commandBase~ add :predicate#
  mapPair. mapKind~ skipItemTag~ eq <-! //
  filterCells~ 20 eq inspectTransform.! //
  filterCells~ 20 eq {1} {mappedFilter~} if firstPair#
  :predicate~ packedPredicate# } filteredUpdate$
{The first comparison can miss before the arithmetic destination
 exists. Loading and restoring its old bits leaves presence alone.
 Set the flag only on a scalar hit or a group with a selected lane.} //
{ symbol~ mapResultSlot# slot. setFlag. } publishMapResult$
{ kind~ incrementTag~ eq <-! //
  firstPair~ 0 eq filteredUpdate.? //
  firstPair~ 0 eq <-? //
  mappedFilter~ 0 eq {itemSlot~} {pairRight~} if :source#
  pairRight~ :source~ eq <-! //
  pairLeft~ symbol# assignedRegister.
  registerIndex~ 3 boundCutoff~ add mappedFilter~ add eq <-! //
  pairOpcode~ updateOpcode# pairLeft~ updateSlot#
  pairRight~ symbol# mappedFilter~ 1 eq publishMapResult.? // } wholeUpdate$

{ registerPair. overflow. bindPair. advance.
  wholeUpdate. 1 usedPair# } applyUpdate$
{ 137 pairOpcode# registerPair. } emitCopy$
{A seeded fold can name its result before assigning it back to
 the accumulator. Match both stores before emitting anything.
 Keep the temporary live and copy only after checking overflow.} //
{ advance. kind~ resultTag~ eq <-! //
  advance. kind~ storeTag~ eq <-! //
  arg~ pairLeft~ eq applyUpdate.? //
  usedPair~ 1 eq <-? //
  arg~ :temporary# advance. kind~ loadTag~ eq <-! //
  arg~ :temporary~ eq <-! //
  advance. kind~ storeTag~ eq <-! //
  arg~ pairLeft~ eq <-! //
  applyUpdate. updateSlot~ 0 gt {1} {0} if exitCopy#
  pairLeft~ pairRight# :temporary~ pairLeft#
  exitCopy~ 0 eq emitCopy.? //
  bindPair. } registerUpdate$

{ pairLeft~ scaleInput# scaleInput~ symbol# slot.
  unrestricted. storedRange. lower~ leftLow# upper~ leftHigh#
  0 combinedScale# tryScale. combinedScale~ usedPair# } registerScale$
{ advance. kind~ literalTag~ eq registerScale.? //
  usedPair~ 1 eq <-? //
  kind~ loadTag~ eq <-! //
  arg~ pairRight# advance. 0 pairOpcode#
  kind~ addOp~ eq registerSum.? //
  kind~ subtractOp~ eq registerDifference.? //
  pairOpcode~ 0 eq registerFilter.? //
  pairOpcode~ 0 eq <-? //
  usedPair~ 0 eq registerUpdate.? // } matchPair$
{ kind~ loadTag~ eq <-! //
  posCell~ loopWork~ sub 2 eq {1} {0} if firstPair#
  arg~ pairLeft# posCell~ :resume# matchPair.
  usedPair~ 1 eq <-? //
  loadTag~ kind# pairLeft~ arg# :resume~ posCell# } tryPair$
{A signed byte immediate acts directly on its resident register.
 On the continuing edge of an early return the opposite condition
 holds. Use the same range refinement as a selected branch. The
 cycle starts with no assumptions about a previous lap.} //
{ pairLeft~ symbol# registerTarget.
  destinationCode~ immediateField~ add :operand#
  131 image l :operand~ image l immediateValue~ image l } cycleImmediate$
{ pairLeft~ symbol# slot. unrestricted. storedRange. } residentRange$
{ residentRange. pairLeft~ testSlotA# lower~ testLowA# upper~ testHighA#
  0 testSlotB# cycleConstant~ testLowB# cycleConstant~ testHighB#
  guardKind~ noTag~ eq {direct~} {inverse~} if edge# refineEdge. } continuingRange$
{ 56 immediateField# cycleImmediate. comparisonGuard.
  guardKind~ yesTag~ eq continuingRange.? //
  guardKind~ noTag~ eq continuingRange.? //
  1 usedPair# } cycleCompare$
{ advance. kind~ loadTag~ eq <-! //
  arg~ cycleCopy~ eq <-! //
  advance. kind~ storeTag~ eq <-! //
  arg~ pairLeft~ eq <-! //
  1 writeBack# } copyToSource$
{ pairLeft~ pairRight# cycleCopy~ pairLeft# emitCopy. bindPair. } keepTemporary$
{ kind~ addOp~ eq {0} {40} if immediateField#
  advance. kind~ resultTag~ eq <-! //
  advance. kind~ storeTag~ eq <-! //
  arg~ cycleCopy# 0 writeBack#
  cycleCopy~ pairLeft~ eq copyToSource.! //
  cycleCopy~ pairLeft~ eq {1} {writeBack~} if :matched# :matched~ 1 eq <-! //
  residentRange. lower~ leftLow# upper~ leftHigh#
  cycleConstant~ rightLow# cycleConstant~ rightHigh#
  cycleImmediate. immediateField~ 0 eq sumRange.? //
  immediateField~ 0 eq differenceRange.! //
  {The interval has moved. Its previous residue table and source
   identity still describe the operand, so neither can be reused.} //
  bindPair. 0 operandFacts# saveRange.
  writeBack~ 1 eq keepTemporary.? //
  advance. 1 usedPair# } cycleUpdate$
{ advance. kind~ literalTag~ eq <-! //
  arg~ -128 lt <-? //
  arg~ 127 gt <-? //
  arg~ cycleConstant# arg~ 256 mod immediateValue#
  advance. selectComparison.
  inverse~ 0 gt cycleCompare.? //
  usedPair~ 1 eq <-? //
  kind~ addOp~ eq {1} {0} if :sum#
  :sum~ 1 eq cycleUpdate.? //
  :sum~ 1 eq <-? //
  kind~ subtractOp~ eq cycleUpdate.? // } matchImmediate$
{ kind~ loadTag~ eq <-! //
  arg~ pairLeft# posCell~ :resume# matchImmediate.
  usedPair~ 1 eq <-? //
  loadTag~ kind# pairLeft~ arg# :resume~ posCell# } tryImmediate$
{Binary64 values have separate eight-byte slots above the walk
 state. The ordinary binding table still checks initialization.
 XMM0 carries the left result. Each instruction rounds once.} //
{ arg~ symbol# realMode~ cellMode# slot. 0 cellMode# checkRead. } realSource$
{ realSource. 242 15 16 133 image l realAddress. } realLeft$
{ realSource. 242 15 16 141 image l realAddress. } realRight$
{An indexed hit installs memory. Later numeric stores cannot
 replace that binding. Misses leave both presence flags alone.} //
{ reserve. label~ installed# 128 189 image l memoryFlag. 0 image l
  installed~ target# unequal. } guardRealStore$
{ installed~ target# mark. } afterRealStore$
{ arg~ symbol# numericStore~ storage# realMode~ cellMode# destination.
  banks~ mixedStore~ eq guardRealStore.? // 0 cellMode#
  242 15 17 133 image l realAddress. ensureFlag. remember.
  banks~ mixedStore~ eq afterRealStore.? //
  advance. } storeReal$
{ reserve. label~ decimalEntry# 1 usesDecimal# } needDecimal$
{ usesDecimal~ 0 eq needDecimal.? //
  106 0 image l decimalEntry~ target# invoke. advance. } printReal$
{ 184 image l dword. } intConstant$
{ intConstant. 242 15 42 200 image l } rightInteger$  {cvtsi2sd xmm1,eax} //
{ intConstant. 242 15 42 208 image l } scratchInteger$
{The reader supplies floor and millionths. The scaled integer
 fits in 40 bits, so only the final division needs rounding.} //
{ limits arg~ :whole [l] arg~ inc :at# limits :at~ :fraction [l]
  :whole~ value# rightInteger. :fraction~ 0 eq <-? //
  1000000 value# scratchInteger. 242 15 89 202 image l
  :fraction~ value# scratchInteger. 242 15 88 202 image l
  1000000 value# scratchInteger. 242 15 94 202 image l } realLiteral$
{ arg~ addOp~ eq {88} {0} if realOpcode#
  arg~ subtractOp~ eq {92} {realOpcode~} if realOpcode#
  arg~ multiplyOp~ eq {89} {realOpcode~} if realOpcode#
  arg~ slash~ eq {94} {realOpcode~} if realOpcode#
  realOpcode~ 0 eq reject.? // } selectRealOpcode$
{ selectRealOpcode. 242 15 image l realOpcode~ image l 193 image l } realArithmetic$
{ 114 direct# 115 inverse# } realLess$
{ 118 direct# 119 inverse# } realAtMost$
{ 119 direct# 118 inverse# } realGreater$
{ 115 direct# 114 inverse# } realAtLeast$
{ 0 direct# arg~ lessOp~ eq realLess.? //
  arg~ atMostOp~ eq realAtMost.? //
  arg~ greaterOp~ eq realGreater.? //
  arg~ atLeastOp~ eq realAtLeast.? //
  arg~ equalOp~ eq isEqual.? //
  direct~ 0 eq reject.? //
  102 15 46 193 image l                     {ucomisd xmm0,xmm1} //
  15 138 image l numericFailure~ target# relative.  {unordered} //
  comparisonGuard. } realTest$
{ arg~ symbol# locate. stringArray~ realMode~ eq reject.! // } realArray$
{ realArray. resize.
  139 133 image l lengthAddress. 61 image l capacity~ value# dword.
  listFailure~ target# atLeast.
  storeDouble.
  255 133 image l lengthAddress. advance. } appendReal$
{ realArray. advance. index. writeOp~ expected# consume.
  reserve. label~ :miss# :miss~ target# atLeast. storeDouble. :miss~ target# mark. } writeReal$
{ realArray. resize. lengthOffset~ :length#
  73 141 188 36 image l baseAddress.          {lea rdi,[r12+destination]} //
  advance. kind~ nameTag~ eq reject.! // realArray.
  73 141 180 36 image l baseAddress.          {lea rsi,[r12+source]} //
  139 141 image l lengthAddress. 137 141 image l :length~ value# dword.
  243 72 165 image l advance. } copyColumn$  {rep movsq} //
{ realArray. usesDecimal~ 0 eq needDecimal.? //
  reserve. label~ :loop# reserve. label~ :done#
  49 192 image l :loop~ target# mark.
  59 133 image l lengthAddress. :done~ target# atLeast.
  loadDouble. 80 106 1 image l decimalEntry~ target# invoke. 88 255 192 image l
  :loop~ target# jump. :done~ target# mark. advance. } joinReals$
{ advance. kind~ :step#
  :step~ realWriteTag~ eq writeReal.? //
  :step~ realWriteTag~ eq <-? //
  :step~ realAppendTag~ eq appendReal.? //
  :step~ realAppendTag~ eq <-? //
  :step~ realStoreTag~ eq storeReal.? //
  :step~ realStoreTag~ eq <-? //
  :step~ realPrintTag~ eq printReal.? //
  :step~ realPrintTag~ eq <-? //
  :step~ realTestTag~ eq realTest.? //
  :step~ realTestTag~ eq <-? //
  :step~ realLiteralTag~ eq realLiteral.? //
  :step~ realRightTag~ eq realRight.? //
  :step~ realMathTag~ eq realArithmetic.? //
  :step~ realLiteralTag~ lt reject.? //
  :step~ realMathTag~ gt reject.? //
  realSteps.. } realSteps$
{ 242 15 42 192 image l                     {cvtsi2sd xmm0,eax} //
  arg~ value# rightInteger. 242 15 94 193 image l
  realSteps. } startReal$
{ realLeft. realSteps. } resumeReal$
{A column can receive values from several grids. Convert the
 widened numerator exactly before dividing by its own unit.} //
{ arg~ scaleAt# scaleNumerator.
  242 72 15 42 192 image l  {cvtsi2sd xmm0,rax} //
  divisor~ value# rightInteger. 242 15 94 193 image l realSteps. } promoteScale$
{Keep one accumulator. Each addsd rounds before reading the
 next element, including when a later term cancels the sum.} //
{ realArray. reserve. label~ :loop# reserve. label~ :done#
  102 15 87 192 49 192 image l             {xorpd xmm0,xmm0 / xor eax,eax} //
  :loop~ target# mark. 59 133 image l lengthAddress. :done~ target# atLeast.
  242 65 15 88 132 196 image l baseAddress.  {addsd xmm0,[r12+rax*8+base]} //
  255 192 image l :loop~ target# jump. :done~ target# mark.
  ordinalSlot~ 0 gt publishLast.? //
  realSteps. } sumReals$

{ 0 usedPair# measuredLoop~ 1 eq tryPair.? //
  inCycle~ 1 eq tryImmediate.? //
  usedPair~ 1 eq <-? //
  1 constantPair# kind~ literalTag~ == dynamic.! //
  operand. kind~ nextTag#
  nextTag~ countedTag~ eq countedBody.? //
  nextTag~ countedTag~ eq <-? //
  nextTag~ repeatTag~ == repeatBody.? //
  nextTag~ repeatTag~ == <-? //
  nextTag~ memoryTag~ == storeMemory.? //
  nextTag~ memoryTag~ == <-? //
  nextTag~ promoteTag~ eq promoteScale.? //
  nextTag~ promoteTag~ eq <-? //
  nextTag~ realStartTag~ eq startReal.? //
  nextTag~ realStartTag~ eq <-? //
  nextTag~ scaledStoreTag~ eq storeScaled.? //
  nextTag~ scaledStoreTag~ eq <-? //
  nextTag~ scaledPrintTag~ eq printScaled.? //
  nextTag~ scaledPrintTag~ eq <-? //
  nextTag~ storeTag~ == storeValue.? //
  nextTag~ storeTag~ == <-? //
  nextTag~ nameTag~ == writeList.? //
  nextTag~ nameTag~ == <-? //
  nextTag~ quotientTag~ eq printQuotient.? //
  nextTag~ quotientTag~ eq <-? //
  nextTag~ printOp~ == printNumber.? //
  nextTag~ printOp~ == <-? //
  nextTag~ exitOp~ == exitStatus.? //
  0 leftWord# nextTag~ exitOp~ == binary.! // } expression$

{Replace a stable list check with the same number of bytes. The
 call site supplies r9d. Indexed updates preserve the length but
 resizing or calling another script invalidates this proof.} //
{ replacement~ checkWidth~ == <-? //
  pinned replacement~ instruction [l]
  checkSite~ replacement~ + =~ patchIndex#
  instruction~ image patchIndex~ l=
  replacement; copyCheck.. } copyCheck$
{ indexCursor~ indexCount~ == <-? //
  indexes indexCursor~ checkSite [l]
  0 replacement# copyCheck.
  indexCursor; bindIndexes.. } bindIndexes$
{ boundList~ 0 << <-? //
  boundRead~ 0 == <-? //
  boundWrite~ 0 == <-? //
  indexes indexCount #l 0 indexCursor# bindIndexes.
  boundSlot~ bounds current~ l= } hoist$
{Leave the original header and first pass intact. Reaching the
 self call proves every scalar used in straight-line arithmetic
 has been initialized. No presence check moves before a zero-trip
 return or an earlier failure. Reject calls, other exits, indirect
 storage and mixed bindings from the register pass.} //
{ 0 eligible# } declineLoop$
{ arg~ symbol# slot.
  banks~ mixedStore~ == declineLoop.? //
  locateRegister. registerIndex~ registerCount~ << <-? //
  registerCount~ 6 == declineLoop.? //
  eligible~ 0 == <-? //
  symbol~ extras l registerCount; } planRegister$
{ 1 scalarStep# } plainStep$
{ planRegister. plainStep. } scalarAccess$
{The iterator record is issued only for a measured list and
 a fresh zero index. Verify the read is from that same list
 at the header index. The remaining steps cannot resize the
 list, change the bound or advance past the end.} //
{ arg~ iteratorList# 0 arg# plainStep. } measuredList$
{ advance. kind~ nameTag~ == declineLoop.! //
  arg~ iteratorList~ == declineLoop.! //
  eligible~ 0 == <-? //
  arg~ symbol# locate. stringArray~ 0 gt declineLoop.? //
  eligible~ 0 eq <-? // arrayBase~ iteratorBase#
  advance. kind~ loadTag~ == declineLoop.! //
  arg~ iteratorIndex~ == declineLoop.! //
  advance. kind~ nameTag~ == declineLoop.! //
  eligible~ 0 == <-? //
  planRegister. registerCount~ 3 == declineLoop.! //
  advance. kind~ readOp~ == declineLoop.! //
  posCell~ loopWork# } planListRead$
{ arg~ iteratorIndex~ == declineLoop.? //
  arg~ iteratorLimit~ == declineLoop.? // } checkIteratorStore$
{ arg~ iteratorIndex~ == declineLoop.! //
  advance. kind~ tailTag~ == declineLoop.! // } finalIncrement$
{ kind~ tailTag~ == declineLoop.? //
  kind~ memoryTag~ == checkIteratorStore.? //
  kind~ storeTag~ == checkIteratorStore.? // } protectIterator$
{ kind~ incrementTag~ == <-! //
  1 iteratorDone# finalIncrement. } iteratorStep$
{ iteratorList~ 0 == <-? //
  arg~ iteratorIndex~ == plainStep.? // } checkedExtremum$
{ iteratorList~ 0 == <-? //
  advance. kind~ skipItemTag~ == <-! //
  arg~ iteratorIndex~ == plainStep.? // } checkedFilter$
{ advance. iteratorList~ 0 >> protectIterator.? //
  iteratorList~ 0 >> iteratorStep.? //
  iteratorDone~ 1 == <-? //
  kind~ tailTag~ == <-? //
  0 scalarStep#
  kind~ loadTag~ == scalarAccess.? //
  kind~ storeTag~ == scalarAccess.? //
  {A memory-only pop uses the same slot as a numeric write.
   planRegister still rejects any mixed binding.} //
  kind~ memoryTag~ == scalarAccess.? //
  kind~ incrementTag~ == scalarAccess.? //
  kind~ literalTag~ == plainStep.? //
  kind~ resultTag~ == plainStep.? //
  kind~ addOp~ == plainStep.? //
  kind~ subtractOp~ == plainStep.? //
  kind~ multiplyOp~ == plainStep.? //
  kind~ remainderOp~ == plainStep.? //
  kind~ minimumTag~ == checkedExtremum.? //
  kind~ maximumTag~ == checkedExtremum.? //
  kind~ equalOp~ == checkedFilter.? //
  kind~ lessOp~ == checkedFilter.? //
  kind~ greaterOp~ == checkedFilter.? //
  kind~ atMostOp~ == checkedFilter.? //
  kind~ atLeastOp~ == checkedFilter.? //
  scalarStep~ 0 == declineLoop.? //
  eligible~ 0 == <-? //
  scalarSteps.. } scalarSteps$
{A conditional left fold preserves the seed on a miss. Match the
 expanded records, including both arms of the join. The two forms
 either bind the byte once or duplicate it and drop it on a miss.
 Iterator slots come from iteratorSlots. The snapshots are private
 to this expansion. Only the arithmetic destination can outlive a
 hit without being overwritten by the final scalar iteration.} //
{ advance. kind~ expected~ eq declineLoop.! //
  arg~ foldOperand~ eq declineLoop.! // } foldRecord$
{ loadTag~ expected# foldRecord. } foldLoad$
{ storeTag~ expected# foldRecord. } foldStore$
{ memoryTag~ expected# foldRecord. } foldBind$
{ foldJoin~ dec foldByte# } useDuplicate$
{ foldScratch~ foldOperand# foldLoad.
  foldByte~ foldOperand# foldStore. } saveDuplicate$
{ foldJoin~ inc foldOperand# foldStore.
  foldByte~ foldOperand# foldLoad.
  foldScratch~ foldOperand# foldBind.
  foldJoin~ inc foldOperand# foldLoad. } dropDuplicate$
{ foldScratch~ iteratorIndex~ lt declineLoop.! // } checkFoldScratch$
{ filterCutoff~ iteratorIndex~ lt declineLoop.! //
  filterCutoff~ foldScratch~ eq declineLoop.? //
  filterCutoff~ foldOutput~ eq declineLoop.? //
  filterCutoff~ arg# planRegister. } planFoldCutoff$
{ extras 2 :item [l]
  :item~ dec updateSlot#
  updateSlot~ foldOperand# foldLoad.
  advance. kind~ storeTag~ eq declineLoop.! //
  arg~ :saved# :saved~ :item~ gt declineLoop.! //
  :item~ foldOperand# foldLoad.
  advance. kind~ memoryTag~ eq declineLoop.! //
  arg~ foldScratch#
  foldScratch~ :item~ gt checkFoldScratch.! //
  foldScratch~ :saved~ lt declineLoop.! //
  :saved~ foldOperand# foldLoad.
  advance. kind~ storeTag~ eq declineLoop.! //
  eligible~ 0 eq <-? //
  arg~ :total# :total~ :saved~ gt declineLoop.! //
  :total~ inc copiedByte~ add foldJoin#
  foldScratch~ foldByte# copiedByte~ 1 eq useDuplicate.? //
  copiedByte~ 1 eq saveDuplicate.? //
  foldScratch~ foldOperand# foldLoad.
  advance. arg~ filterCutoff#
  kind~ loadTag~ eq {1} {0} if boundCutoff#
  kind~ literalTag~ eq {1} {boundCutoff~} if 0 eq declineLoop.? //
  advance. selectComparison. inverse~ 0 eq declineLoop.? //
  kind~ packedPredicate#
  branchTag~ expected# foldJoin~ foldOperand# foldRecord.
  :total~ foldOperand# foldLoad.
  foldByte~ foldOperand# foldLoad.
  advance. 0 pairOpcode#
  kind~ addOp~ eq registerSum.? //
  kind~ subtractOp~ eq registerDifference.? //
  pairOpcode~ updateOpcode#
  updateOpcode~ 0 eq declineLoop.? //
  resultTag~ expected# 0 foldOperand# foldRecord.
  advance. kind~ storeTag~ eq declineLoop.! //
  arg~ foldOutput# foldOutput~ foldOperand# foldLoad.
  foldJoin~ foldOperand# foldStore.
  alternativeTag~ expected# foldRecord.
  :total~ foldOperand# foldLoad.
  copiedByte~ 1 eq dropDuplicate.? //
  foldJoin~ foldOperand# foldStore.
  joinTag~ expected# foldRecord. foldLoad.
  updateSlot~ foldOperand# foldStore.
  iteratorIndex~ foldOperand# incrementTag~ expected# foldRecord.
  current~ foldOperand# tailTag~ expected# foldRecord.
  eligible~ 0 eq <-? //
  foldOutput~ iteratorIndex~ lt declineLoop.! //
  foldOutput~ foldScratch~ eq declineLoop.? //
  foldScratch~ symbol# slot. banks~ mixedStore~ eq declineLoop.? //
  foldOutput~ symbol# slot. banks~ mixedStore~ eq declineLoop.? //
  boundCutoff~ 1 eq planFoldCutoff.? //
  updateSlot~ arg# planRegister.
  eligible~ seededFilter# } matchFold$
{ iteratorList~ 0 eq <-? //
  listOrigin~ 1 eq <-! //
  afterTailCell~ loopWork~ sub :width#
  {25 or 31 two-cell records including increment and tail.} //
  0 copiedByte# :width~ 50 eq matchFold.? //
  1 copiedByte# :width~ 62 eq matchFold.? //
  {Leave other loops of the same width to the ordinary planner.} //
  loopWork~ posCell# seededFilter~ 1 eq <-? //
  3 registerCount# 1 eligible# } inspectFold$

{A measured map may broadcast its constants after the first
 checked pass. Require exactly one item read, a constant chain,
 one append to a distinct column and the ordinary increment.
 Keep all bindings, calls and integer math on the scalar path.} //
{ advance. kind~ realLiteralTag~ eq <-! //
  mapConstants~ 5 eq <-? //
  advance. kind~ realMathTag~ eq <-! //
  mapConstants; countConstants.. } countConstants$
{ iteratorList~ 0 eq <-? //
  listOrigin~ 1 eq <-? //
  advance. kind~ loadTag~ eq <-! //
  extras 2 :item [l] arg~ :item~ eq <-! //
  advance. kind~ realStartTag~ eq <-! //
  1 mapConstants# countConstants.
  kind~ realAppendTag~ eq <-! //
  arg~ iteratorList~ eq <-? //
  arg~ mapDestination#
  advance. kind~ incrementTag~ eq <-! //
  arg~ iteratorIndex~ eq <-! //
  advance. kind~ tailTag~ eq <-! //
  posCell~ afterTailCell~ eq <-! //
  1 pairedMap# } checkRealMap$
{ realArrays~ 0 eq <-? //
  checkRealMap. loopWork~ posCell# } inspectRealMap$
{ headerComparison~ equalOp~ == declineLoop.! // } requireEquality$
{ loopEntry~ posCell# advance. kind~ loadTag~ == <-! //
  1 eligible# 0 registerCount# 0 iteratorList# 0 iteratorDone#
  arg~ iteratorIndex# extras l- planRegister.
  advance. kind~ loadTag~ == declineLoop.! //
  eligible~ 0 == <-? //
  arg~ iteratorLimit# planRegister. registerCount~ 2 == declineLoop.! //
  eligible~ 0 == <-? //
  advance. 0 scalarStep#
  kind~ equalOp~ == plainStep.? //
  kind~ lessOp~ == plainStep.? //
  kind~ greaterOp~ == plainStep.? //
  kind~ atMostOp~ == plainStep.? //
  kind~ atLeastOp~ == plainStep.? //
  scalarStep~ 0 == declineLoop.? //
  kind~ headerComparison# advance. 0 scalarStep#
  kind~ iteratorExitTag~ == measuredList.? //
  iteratorList~ 0 >> requireEquality.? //
  arg~ 0 == declineLoop.! //
  kind~ noTag~ == plainStep.? //
  kind~ yesTag~ == plainStep.? //
  scalarStep~ 0 == declineLoop.? //
  advance. kind~ commentOp~ == declineLoop.! //
  eligible~ 0 == <-? //
  posCell~ loopWork# iteratorList~ 0 >> planListRead.? //
  eligible~ 1 eq inspectRealMap.? //
  pairedMap~ 1 eq <-? //
  eligible~ 1 eq inspectFold.? //
  seededFilter~ 1 eq <-? //
  eligible~ 1 == scalarSteps.? // } inspectExit$
{ registerIndex~ registerCount~ == <-? //
  extras registerIndex~ loopSymbol [l] loopSymbol~ symbol# slot.
  encodeRegister. extendField. transferCode~ image l
  registerField~ 133 + =~ transferField# transferField~ image l emitSlot.
  registerIndex; transferRegisters.. } transferRegisters$
{ 0 eligible# trackCondition~ 1 == <-? //
  posCell~ afterTailCell# inspectExit. afterTailCell~ posCell# } planLoop$
{R8D holds the ordinal, R9D the list length and R10D the item.
 After the first pass every back edge has tested the next index
 against the invariant length. Keep the checked arithmetic path.} //
{ 0 lower# 255 upper# 0 operandFacts# saveRange. } byteRange$
{ 71 15 182 148 4 image l } iterateOctets$ {movzx r10d,byte [r12+r8+base]} //
{ 71 139 148 132 image l } iterateWords$   {mov r10d,[r12+r8*4+base]} //
{ itemStride~ 1 eq iterateOctets.? //
  itemStride~ 4 eq iterateWords.? //
  itemAddress~ value# dword. } readItemRegister$
{ 1 measuredLoop# reserve. label~ iteratorNext#
  iteratorList~ symbol# roleRow. roles listSourceAt~ :source [l]
  :source~ 1 eq {1} {4} if itemStride#
  iteratorBase~ itemAddress# readItemRegister.
  extras 2 itemSlot [l] itemSlot~ symbol# remember.
  :source~ 1 == <-! //
  roleRow. byteRange. } loadIteratorItem$
{A direct sum and a checked byte map have no other inputs once
 the first predicate has read the threshold. Other callbacks
 still need their first successful pass before entering here.} //
{ reserve. label~ registerEntry# registerEntry~ target# mark. } markTransfer$
{ 1 registerLoop# 0 exitCopy# 0 updateSlot# 0 packedPredicate# 0 boundCutoff#
  0 mappedFilter# 1 packedScale# 0 packedOffset# forgetRanges.
  firstMiss~ 0 ge markTransfer.? //
  139 transferCode# 0 registerIndex# transferRegisters.
  reserve. label~ loopTest# loopTest~ target# jump.
  reserve. label~ loopAgain# loopAgain~ target# mark.
  iteratorList~ 0 >> loadIteratorItem.? //
  loopWork~ posCell# advance. } startRegisterLoop$
{An unguarded seeded update has no other reads or writes.
 EAX counts the remaining items. Subtract the group width
 before the first load. A borrow leaves the scalar loop to
 consume the tail. Each step still branches on its own overflow.} //
{ readItemRegister. registerPair. overflow.
  itemAddress~ itemStride~ add itemAddress# } checkedItem$
{ updateSlot~ pairLeft# itemSlot~ pairRight#
  updateOpcode~ pairOpcode#
  reserve. label~ :tail# reserve. label~ :group#
  68 137 200 68 41 192 image l       {mov eax,r9d / sub eax,r8d} //
  131 232 4 image l :tail~ target# below.
  :group~ target# mark. iteratorBase~ itemAddress#
  checkedItem. checkedItem. checkedItem. checkedItem.
  65 131 192 4 131 232 4 image l     {add r8d,4 / sub eax,4} //
  :group~ target# atLeast. :tail~ target# mark. } checkedWords$

{Packed bytes contribute at most 255 times the list capacity.
 Check that much headroom in the direction of the operation.
 If it is unavailable, the scalar loop still checks every item.} //
{ greatestInteger~ maxContribution~ sub value# dword.
  15 143 image l scalarTail~ target# relative. } guardSum$       {jg} //
{ leastInteger~ maxContribution~ add value# dword.
  15 140 image l scalarTail~ target# relative. } guardDifference$ {jl} //
{For a bound threshold R11D holds the cutoff and ESI the total.
 Unsigned comparison sends negative and oversized cutoffs back
 to the signed scalar test. Broadcast one byte into all 16 lanes.} //
{ 186 image l filterCutoff~ value# dword. } immediateCutoff$  {mov edx,cutoff} //
{ 68 137 218 image l } readCutoff$                          {mov edx,r11d} //
{ boundCutoff~ 1 eq readCutoff.? //
  boundCutoff~ 0 eq immediateCutoff.? //
  129 250 255 0 0 0 image l scalarTail~ target# above.
  102 15 110 218 image l           {movd xmm3,edx} //
  102 15 96 219 image l            {punpcklbw xmm3,xmm3} //
  242 15 112 219 0 image l         {pshuflw xmm3,xmm3,0} //
  102 15 108 219 image l } broadcastCutoff$  {punpcklqdq xmm3,xmm3} //
{ 102 15 218 227 image l } lowerByte$       {pminub xmm4,xmm3} //
{ 102 15 222 227 image l } higherByte$      {pmaxub xmm4,xmm3} //
{ 102 15 223 225 102 15 111 204 image l } excludeLanes$  {pandn xmm4,xmm1 then movdqa xmm1,xmm4} //
{ 102 15 219 204 image l } includeLanes$    {pand xmm1,xmm4} //
{A mapped reduction also needs the number of selected lanes
 and the final selected index. A trailing group of misses leaves
 EDX unchanged, preserving the last observable callback result.} //
{ 186 image l -1 value# dword.                  {no match in a packed group yet} //
  102 15 239 246 image l                       {pxor xmm6,xmm6} //
  102 15 116 237 102 15 113 213 15 image l     {eight unsigned words of one} //
  102 15 103 237 image l } startMap$           {packuswb xmm5,xmm5} //
{ 102 15 116 255 102 15 239 231 image l } invertMask$  {xor xmm4 with all ones} //
{ packedPredicate~ greaterOp~ eq invertMask.? //
  packedPredicate~ lessOp~ eq invertMask.? //
  includeLanes.
  102 15 215 204 image l } selectedMask$      {pmovmskb ecx,xmm4} //
{ selectedMask. 9 207 image l } collectHits$  {or edi,ecx including zero-valued hits} //
{ selectedMask.
  15 189 201 116 4 65 141 20 8 image l         {bsr ecx,ecx then lea edx,[r8+rcx] on hit} //
  102 15 219 229 image l                       {pand xmm4,xmm5} //
  102 15 246 224 102 15 212 244 image l } countLanes$  {sum selected ones into xmm6} //
{Equality compares the cutoff directly. Min and max equal the
 item on inclusive matches. Invert the mask for strict tests.} //
{ packedPredicate~ equalOp~ eq {227} {225} if :source#
  102 15 111 image l :source~ image l       {movdqa xmm4,xmm3 or xmm1} //
  packedPredicate~ greaterOp~ eq lowerByte.? //
  packedPredicate~ atMostOp~ eq lowerByte.? //
  packedPredicate~ lessOp~ eq higherByte.? //
  packedPredicate~ atLeastOp~ eq higherByte.? //
  102 15 116 225 image l                    {pcmpeqb xmm4,xmm1} //
  seededFilter~ 1 eq collectHits.? //
  seededFilter~ 1 eq <-? //
  mappedFilter~ 1 eq countLanes.? //
  mappedFilter~ 1 eq <-? //
  packedPredicate~ greaterOp~ eq excludeLanes.? //
  packedPredicate~ greaterOp~ eq <-? //
  packedPredicate~ lessOp~ eq excludeLanes.? //
  packedPredicate~ lessOp~ eq includeLanes.! // } maskItems$
{ updateSlot~ symbol# registerTarget.
  destinationCode~ 56 add :compare# 129 image l :compare~ image l } compareTotal$
{ updateSlot~ symbol# registerTarget.
  updateOpcode~ image l destinationCode~ image l } updateTotal$
{The range covers every prefix, including negative offsets. Even
 the largest absolute sum fits in a signed word at list capacity.} //
{ compareTotal. 0 packedOffset~ sub capacity~ mul maxContribution#
  guardDifference. } negativeMap$
{ packedOffset~ 0 lt negativeMap.? //
  compareTotal. packedScale~ 255 mul packedOffset~ add capacity~ mul maxContribution#
  updateOpcode~ 1 eq guardSum.? //
  updateOpcode~ 41 eq guardDifference.? // } guardTotal$
{ 107 192 image l packedScale~ image l } scaleSum$  {imul eax,eax,scale} //
{ 15 18 206 102 15 212 241 image l           {movhlps xmm1,xmm6 then paddq} //
  102 15 126 241 image l                     {movd ecx,xmm6} //
  105 201 image l packedOffset~ value# dword.
  1 200 image l } biasSum$                   {add eax,ecx} //
{ packedScale~ 1 eq scaleSum.! //
  packedOffset~ 0 eq biasSum.! //
  reserve. label~ :miss#
  133 210 image l :miss~ target# negative.
  65 15 182 140 20 image l iteratorBase~ value# dword.   {movzx ecx,byte [r12+rdx+base]} //
  107 201 image l packedScale~ image l
  129 193 image l packedOffset~ value# dword.
  mapResultSlot~ symbol# registerTarget.
  destinationCode~ 8 add :move# 137 image l :move~ image l
  slot. setFlag.
  :miss~ target# mark. } finishMapSum$

{ 137 transferCode# 0 registerIndex# transferRegisters.
  133 255 image l scalarTail~ target# equal.     {test edi,edi} //
  updateSlot~ symbol# firstRegister.
  foldOutput~ symbol# slot. 137 133 image l emitSlot. setFlag. } publishFold$

{ reserve. label~ scalarTail# reserve. label~ :group#
  {Reserve one item for the scalar tail to publish the final R10D.} //
  68 137 200 68 41 192 image l       {mov eax,r9d / sub eax,r8d} //
  131 232 17 image l scalarTail~ target# below.
  packedPredicate~ 0 gt broadcastCutoff.? //
  guardTotal. mappedFilter~ 1 eq startMap.? //
  102 15 239 192 102 15 239 210 image l  {zero xmm0 and xmm2} //
  :group~ target# mark.
  243 67 15 111 140 4 image l iteratorBase~ value# dword.
  {movdqu xmm1,[r12+r8+base]. Sum two groups of eight unsigned
   bytes against zero with SSE2, accumulating in two 64-bit lanes.} //
  packedPredicate~ 0 gt maskItems.? //
  102 15 246 200 image l             {psadbw xmm1,xmm0} //
  102 15 212 209 image l             {paddq xmm2,xmm1} //
  65 131 192 16 131 232 16 image l   {add r8d,16 / sub eax,16} //
  :group~ target# atLeast.
  15 18 202 102 15 212 209 image l   {movhlps xmm1,xmm2 / paddq xmm2,xmm1} //
  102 15 126 208 image l             {movd eax,xmm2} //
  mappedFilter~ 1 eq finishMapSum.? //
  updateTotal. seededFilter~ 1 eq publishFold.? //
  scalarTail~ target# mark. } packedUpdates$
{ registerEntry~ targets firstMiss~ l= } enterOnMiss$
{ pairLeft~ :savedLeft# pairRight~ :savedRight#
  packedPredicate~ 0 gt enterOnMiss.? //
  itemStride~ 1 eq packedUpdates.? //
  itemStride~ 4 eq checkedWords.? //
  :savedLeft~ pairLeft# :savedRight~ pairRight# } groupedUpdates$
{The original conditional return skips ret on the continuing
 edge. Reuse its signed condition for the backward jump after
 comparing r8d and r9d. Publish all live bindings on exit.} //
{ loopTest~ target# mark. updateSlot~ 0 gt groupedUpdates.? //
  69 57 200 15 image l
  {An item predicate can replace the last condition. Measured
   iterators always exit on equality at their own header.} //
  iteratorList~ 0 >> isEqual.? //
  inverse~ 16 + =~ continueCode# continueCode~ image l
  loopAgain~ target# relative.
  exitCopy~ 1 eq emitCopy.? //
  137 transferCode# 0 registerIndex# transferRegisters.
  0 measuredLoop# 0 registerLoop# advance. kind~ endTag~ == reject.! // } endRegisterLoop$
{ 0 mappedFilter# 1 packedScale# 0 packedOffset#
  139 transferCode# 0 registerIndex# transferRegisters.
  49 255 image l                       {xor edi,edi} //
  packedUpdates. body~ target# jump.
  advance. kind~ endTag~ eq reject.! // } packedFold$
{XMM1 and XMM2 build the same rounded literal as a scalar step.
 XMM3 through XMM7 each hold two copies for the map.} //
{ 102 15 20 201 image l               {unpcklpd xmm1,xmm1} //
  102 15 40 image l mapRegister~ 8 mul 193 add image l   {movapd xmmN,xmm1} //
  mapRegister; } broadcastReal$
{ advance. kind~ realLiteralTag~ eq <-! //
  realLiteral. broadcastReal. advance. prepareTerms.. } prepareTerms$
{ loopWork~ 2 add posCell# advance. arg~ value# rightInteger.
  3 mapRegister# broadcastReal. prepareTerms. } prepareConstants$
{ advance. kind~ realLiteralTag~ eq <-! //
  advance. selectRealOpcode.
  102 15 image l realOpcode~ image l mapRegister~ 192 add image l
  mapRegister; applyTerms.. } applyTerms$
{The first append established a live output. If the output length
 differs from the next source index, the usual checked loop owns
 the rest. Otherwise each pair fits because the source fits.
 Return to the ordinary header for a single tail or the exit.} //
{ mapDestination~ symbol# locate. stringArray~ realMode~ eq reject.! //
  139 transferCode# 0 registerIndex# transferRegisters.
  68 59 133 image l lengthAddress. body~ target# unequal.
  prepareConstants. reserve. label~ :pair# reserve. label~ :tail#
  68 137 192 image l                       {eax = first unprocessed index} //
  :pair~ target# mark. 141 80 1 68 57 202 image l :tail~ target# atLeast.
  243 65 15 126 132 132 image l iteratorBase~ value# dword.
  243 15 230 192 102 15 94 195 image l    {cvtdq2pd xmm0,xmm0 / divpd xmm0,xmm3} //
  loopWork~ 4 add posCell# 4 mapRegister# applyTerms.
  102 65 15 17 132 196 image l baseAddress.  {movupd [r12+rax*8+base],xmm0} //
  131 192 2 image l :pair~ target# jump.
  :tail~ target# mark. 137 133 image l lengthAddress.
  65 137 192 69 139 148 132 image l iteratorBase~ 4 sub value# dword.
  137 transferCode# 0 registerIndex# transferRegisters.
  body~ target# jump. afterTailCell~ posCell# advance. kind~ endTag~ eq reject.! // } pairedColumn$
{ current~ 0 == reject.? //
  arg~ current~ == reject.! //
  registerLoop~ closingLoop#
  closingLoop~ 1 == endRegisterLoop.? //
  closingLoop~ 1 == <-? //
  0 pairedMap# 0 seededFilter# 0 eligible# scoped~ 1 == planLoop.? //
  pairedMap~ 1 eq pairedColumn.? //
  pairedMap~ 1 eq <-? //
  seededFilter~ 1 eq packedFold.? //
  seededFilter~ 1 eq <-? //
  eligible~ 1 == startRegisterLoop.? //
  eligible~ 1 == <-? //
  body~ target# jump. hoist.
  advance. kind~ endTag~ == reject.! // } selfTail$

{ passTarget. jumpBody. advance. kind~ endTag~ eq reject.! // } siblingTail$
{ inCycle~ 1 eq advance.? //
  inCycle~ 1 eq <-? //
  current~ 0 eq callBody.? //
  current~ 0 eq <-? //
  arg~ :callee# :callee~ current~ eq selfTail.? //
  :callee~ current~ eq <-? //
  siblingTail. } transfer$
{ reserve. label~ body# } newBody$
{ -2 existing~ sub body# forgetBound. } linkedBodyLabel$
{ pendingBodies~ dec pendingBodies# } finishLinkedBody$
{ current~ 0 == reject.! //
  arg~ symbol# symbolCheck.
  scripts symbol~ existing [l] existing~ 0 >>= reject.? //
  reserve. label~ after# after~ target# jump.
  -1 boundList#
  existing~ -1 eq newBody.? //
  existing~ -1 lt linkedBodyLabel.? //
  body~ target# mark.
  -1 firstMiss# 0 boundRead# 0 boundWrite# indexes l-
  -1 cycleSite# posCell~ loopEntry# bindingEpoch; forgetRanges. arg~ current# advance. } beginBody$
{A forward group can form one ring in declaration order. Only the
 closing jump can enter the register loop. Keep every public entry
 intact for other callers and for a partial first lap.} //
{ arg~ 0 eq plainStep.? // } returnOnly$
{ 0 scalarStep#
  kind~ loadTag~ eq scalarAccess.? //
  kind~ storeTag~ eq scalarAccess.? //
  kind~ incrementTag~ eq scalarAccess.? //
  kind~ literalTag~ eq plainStep.? //
  kind~ resultTag~ eq plainStep.? //
  kind~ addOp~ eq plainStep.? //
  kind~ subtractOp~ eq plainStep.? //
  kind~ multiplyOp~ eq plainStep.? //
  kind~ remainderOp~ eq plainStep.? //
  kind~ commentOp~ eq plainStep.? //
  kind~ yesTag~ eq returnOnly.? //
  kind~ noTag~ eq returnOnly.? //
  selectComparison. inverse~ 0 gt plainStep.? //
  scalarStep~ 0 eq declineLoop.? // } cycleStep$
{ advance.
  kind~ tailTag~ eq <-? //
  kind~ passYesTag~ eq <-? //
  kind~ passNoTag~ eq <-? //
  cycleStep. eligible~ 0 eq <-? //
  inspectMember.. } inspectMember$
{ inspectMember. eligible~ 0 eq <-? //
  arg~ :next# advance. kind~ commentOp~ eq advance.? //
  kind~ endTag~ eq declineLoop.! //
  eligible~ 0 eq <-? //
  posCell~ cycleEnd~ eq <-? //
  advance. kind~ beginTag~ eq declineLoop.! //
  arg~ :next~ eq declineLoop.! //
  eligible~ 0 eq <-? //
  inspectRing.. } inspectRing$
{A caller can enter the last member directly. A missing slot must
 take the ordinary path, where a return can precede the first read.
 Once every slot is present, scalar steps cannot make it absent.} //
{ registerIndex~ registerCount~ eq <-? //
  extras registerIndex~ :slot [l] :slot~ symbol# slot.
  128 189 image l emitFlag. 0 image l groupStart~ target# equal.
  remember. registerIndex; requireCycleSlots.. } requireCycleSlots$
{Each complete pair of turns consumes two units and increments
 distinct counters. Only the verified closing transfer enters here.
 Public entries and a partial first lap keep their ordinary code.} //
{ 0 matchedGuard#
  advance. kind~ loadTag~ eq <-! //
  arg~ turnCount~ eq <-! //
  advance. kind~ limitKind~ eq <-! //
  arg~ turnLimit~ eq <-! //
  advance. kind~ greaterOp~ eq {1} {0} if :greater#
  kind~ atMostOp~ eq {1} {0} if :atMost#
  :greater~ :atMost~ add 1 eq <-! //
  :greater~ 1 eq {onGreater~} {onAtMost~} if :sense#
  advance. kind~ :sense~ eq <-! //
  1 matchedGuard# } turnGuard$
{ 0 matchedCopy#
  arg~ turnCopy~ eq <-! //
  advance. kind~ loadTag~ eq <-! //
  arg~ turnCopy~ eq <-! //
  advance. kind~ storeTag~ eq <-! //
  1 matchedCopy# } turnCopyBack$
{ 0 matchedTurn#
  noTag~ onGreater# yesTag~ onAtMost# turnGuard.
  matchedGuard~ 1 eq <-! //
  arg~ 0 eq <-! //
  advance. kind~ commentOp~ eq <-! //
  advance. kind~ loadTag~ eq <-! //
  arg~ turnCount~ eq <-! //
  advance. kind~ literalTag~ eq <-! //
  arg~ 1 eq <-! //
  advance. kind~ subtractOp~ eq <-! //
  advance. kind~ resultTag~ eq <-! //
  advance. kind~ storeTag~ eq <-! //
  1 matchedCopy# turnSlots~ 4 eq turnCopyBack.? //
  matchedCopy~ 1 eq <-! //
  arg~ turnCount~ eq <-! //
  advance. kind~ incrementTag~ eq <-! //
  arg~ turnCounter~ eq <-! //
  1 matchedTurn# } matchTurn$

{The countdown is always R8D. A loaded bound must occupy R9D
 by itself. The exact turn matcher accounts for every writer,
 so the copy and the two increments cannot alias that bound.
 Keep both checked sums in scratch until they have succeeded.} //
{ 112 conditionCode# cycleHead~ target# conditionalJump. } retryTurns$
{ turnCopy~ symbol# assignedRegister.
  registerCode~ 192 add :copy#
  69 137 image l :copy~ image l } saveTurnCopy$  {mov copy,r8d} //
{ 45 image l turnLimit~ value# dword. } subtractLimit$
{ 68 41 200 image l } subtractBound$   {sub eax,r9d} //
{ 68 137 192 image l                    {mov eax,r8d} //
  limitKind~ literalTag~ eq subtractLimit.? //
  limitKind~ loadTag~ eq subtractBound.? //
  209 232 image l                       {shr eax,1 for the unsigned distance} //
  firstCounter~ symbol# secondRegister.
  1 193 image l retryTurns.             {add ecx,eax} //
  secondCounter~ symbol# 194 accumulator# readRegister.
  1 194 image l retryTurns.             {add edx,eax} //
  firstCounter~ symbol# registerTarget. 137 image l
  destinationCode~ 8 add :fromFirst# :fromFirst~ image l
  secondCounter~ symbol# registerTarget. 137 image l
  destinationCode~ 16 add :fromSecond# :fromSecond~ image l
  1 192 65 41 192 image l              {double the pair count and subtract it from r8d} //
  turnSlots~ 4 eq saveTurnCopy.? // } emitTurns$
{ extras 1 :bound [l] :bound~ turnLimit~ eq <-! //
  registerCount~ dec turnSlots# 2 copyIndex# 1 stableLimit# } boundRegister$
{ registerCount~ 3 lt <-? //
  registerCount~ 5 gt <-? //
  groupCell~ 2 add :at# tape :at~ limitKind [l]
  :at; tape :at~ turnLimit [l]
  registerCount~ turnSlots# 1 copyIndex#
  limitKind~ literalTag~ eq {1} {0} if stableLimit#
  limitKind~ loadTag~ eq boundRegister.? //
  stableLimit~ 1 eq <-! //
  turnSlots~ 3 lt <-? //
  turnSlots~ 4 gt <-? //
  extras 0 turnCount [l] extras copyIndex~ turnCopy [l]
  registerCount~ 2 sub firstTurnReg#
  extras firstTurnReg~ firstCounter [l] firstCounter~ turnCounter#
  groupCell~ posCell# matchTurn. matchedTurn~ 1 eq <-! //
  advance. kind~ tailTag~ eq <-! //
  advance. kind~ endTag~ eq <-! //
  posCell~ cycleEnd~ ge <-? //
  advance. kind~ beginTag~ eq <-! //
  firstTurnReg~ inc :next# extras :next~ secondCounter [l] secondCounter~ turnCounter#
  matchTurn. matchedTurn~ 1 eq <-! //
  passYesTag~ onGreater# passNoTag~ onAtMost# turnGuard.
  matchedGuard~ 1 eq <-! //
  advance. kind~ commentOp~ eq advance.? //
  kind~ endTag~ eq <-! //
  posCell~ cycleEnd~ eq emitTurns.? // } batchTurns$

{ reserve. label~ targets cycleSite~ l= label~ target# mark.
  bindingEpoch; forgetRanges. 0 registerIndex# requireCycleSlots.
  139 transferCode# 0 registerIndex# transferRegisters.
  reserve. label~ cycleExit# reserve. label~ cycleHead# batchTurns. cycleHead~ target# mark.
  -1 nextLap# 0 closingGuard# 1 registerLoop# 1 inCycle# groupCell~ posCell# advance. } enterCycle$
{ hasRows~ 1 eq <-? //
  pendingBodies~ 1 eq <-! //
  existing~ -1 lt <-! //
  cycleSite~ 0 lt <-? //
  targets cycleSite~ :entry [l] :entry~ groupStart~ eq <-! //
  trackCondition~ 1 eq <-? //
  posCell~ cycleEnd# groupCell~ posCell#
  1 eligible# 0 registerCount# extras l- inspectRing.
  cycleEnd~ posCell# eligible~ 0 eq <-? //
  registerCount~ 0 gt enterCycle.? // } planCycle$
{ cycleHead~ target# closingGuard~ 0 eq jump.? //
  cycleExit~ target# mark.
  137 transferCode# 0 registerIndex# transferRegisters.
  0 registerLoop# 0 inCycle# 195 image l } leaveCycle$
{ posCell~ cycleEnd~ eq leaveCycle.? //
  inCycle~ 0 eq <-? //
  advance. advance. } nextMember$
{ forgetBound. 195 image l planCycle. } ordinaryEnd$
{ current~ 0 eq reject.? //
  inCycle~ :replay#
  :replay~ 0 eq ordinaryEnd.? //
  :replay~ 1 eq nextMember.? //
  inCycle~ 1 eq <-? //
  after~ target# mark.
  existing~ -1 lt finishLinkedBody.? //
  bindingEpoch; forgetRanges. body~ scripts current~ l= 0 current# advance. } endBody$

{Private slots reset on every entry, including tail transfers.} //
{ 198 133 image l memoryFlag. 0 image l } clearMemory$
{ checkTextSlot. textOperand~ cellMode# arg~ symbol# slot. 0 cellMode# forgetRange.
  banks~ mixedStore~ == clearMemory.? //
  -2 stores symbol~ l=
  199 133 image l emitSlot. space32.
  198 133 image l emitFlag. 0 image l advance. } freshSlot$
{Decode one complete hexadecimal line before entering the program.
 Reserve the last eight list banks for the 16 MiB byte input limit.
 ECX counts decoded octets. A failed read leaves a negative length
 so the source failure guard runs only if the walk is reached.} //
{ 262144 value# dword. } walkLengthField$  {above the scalar flags} //
{ walkDataBase~ value# dword. } walkDataField$
{ reserve. label~ :digit#
  131 234 48 131 250 9 image l       {sub edx,'0' / cmp edx,9} //
  :digit~ target# atMost.
  131 202 32 131 234 49 image l      {fold case / subtract 'a' minus '0'} //
  131 250 5 image l discardHex~ target# above.
  131 194 10 image l :digit~ target# mark. } decodeDigit$
{ reserve. label~ :next# reserve. label~ :done#
  reserve. label~ :carriage# reserve. label~ discardHex#
  reserve. label~ :failed#
  76 141 21 image l classLabel~ target# relative.   {lea r10,[rip+classes]} //
  49 201 image l                     {xor ecx,ecx} //
  :next~ target# mark. getbyteLabel~ target# invoke.
  128 250 10 image l :done~ target# equal.
  128 250 13 image l :carriage~ target# equal.
  129 249 image l walkCapacity~ value# dword. discardHex~ target# atLeast.
  decodeDigit. 65 137 208 65 193 224 4 image l  {mov r8d,edx / shl r8d,4} //
  getbyteLabel~ target# invoke.
  128 250 10 image l :failed~ target# equal.
  decodeDigit. 68 9 194 image l      {or edx,r8d} //
  65 15 182 20 18 image l          {movzx edx,byte [r10+rdx]} //
  65 136 148 12 image l walkDataField. 255 193 image l
  :next~ target# jump.
  :carriage~ target# mark. getbyteLabel~ target# invoke.
  128 250 13 image l :carriage~ target# equal.
  128 250 10 image l :done~ target# equal.
  discardHex~ target# mark. getbyteLabel~ target# invoke.
  128 250 10 image l discardHex~ target# unequal.
  :failed~ target# mark. 185 image l -1 value# dword.
  :done~ target# mark. 137 141 image l walkLengthField. } readHexLine$
{ walkCell~ walkEnd~ eq <-? //
  chars walkCell~ :cell [l] :cell~ image l walkCell; emitWalkCells.. } emitWalkCells$
{Wide rows and instruction operands use the same little-endian writer.} //
{ walkCell~ walkEnd~ eq <-? //
  chars walkCell~ :cell [l] :cell~ halfValue# appendHalf.
  walkCell; emitWideCells.. } emitWideCells$

{ literalLeft~ 0 eq <-? //
  literalLeft~ dec literalLeft# literalStart~ literalLeft~ add :at#
  chars :at~ :byte [l] :byte~ image l emitLiteralBytes.. } emitLiteralBytes$
{ reserve. label~ literalLabel# literalLabel~ target# mark.
  literalBytes~ literalLeft# emitLiteralBytes. } embedWalkInput$
{ 16 1024 mul 1024 mul walkCapacity#
  listLimit~ 8 sub listLimit# listLimit~ listBytes~ mul walkDataBase#
  readHexLine. } loadWalkInput$
{ reserve. label~ classLabel# classLabel~ target# mark.
  walkClasses~ walkCell# walkTable~ walkEnd# emitWalkCells. } embedClasses$
{ walkInput~ symbol# lineRole~ role# recordRole.
  reserve. label~ :begin# reserve. label~ walkRows#
  :begin~ target# jump.
  fixedInput~ 0 eq embedClasses.? //
  walkRows~ target# mark. walkTable~ walkCell#
  orderCells~ walkTable~ add walkEnd#
  stopMask~ 128 eq emitWalkCells.? //
  stopMask~ 128 eq emitWideCells.! //
  fixedInput~ 1 eq embedWalkInput.? //
  :begin~ target# mark. fixedInput~ 0 eq loadWalkInput.? // } walkPrelude$
{ 68 139 141 image l walkLengthField.              {mov r9d,length} //
  69 133 201 image l walkFailed~ target# negative. } lineLengthCheck$
{ 76 141 29 image l literalLabel~ target# relative. {lea r11,[rip+bytes]} //
  65 185 image l literalBytes~ value# dword. } literalLengthCheck$
{ 65 15 182 148 12 image l walkDataField. } readWalkByte$
{ 65 15 182 20 11 image l } readLiteralByte$       {movzx edx,byte [r11+rcx]} //
{ 187 image l walkStatus~ value# dword.
  publishstatusLabel~ target# jump. } walkExit$
{ arg~ :at# chars :at~ :position [l] :at;
  chars :at~ :state [l] :at; chars :at~ :status [l]
  :position~ walkPosition# :state~ walkState# :status~ walkStatus#
  reserve. label~ walkFailed# } walkSite$

{ slot. banks~ numericStore~ eq reject.! // checkRead. } walkBinding$
{ -1 walkStatus~ sub arg# callable. emitCall. } callWalkFailure$
{ 1 arg# setLineCondition.
  reserve. label~ :after# :after~ target# jump.
  walkFailed~ target# mark.
  walkStatus~ 0 ge walkExit.? //
  0 arg# setLineCondition. walkStatus~ -1 lt callWalkFailure.? //
  :after~ target# mark. advance. } finishWalk$
{ lineLengthCheck. finishWalk. } checkWalkInput$
{ 65 15 182 4 2 image l       {movzx eax,byte [r10+rax]} //
  255 193 168 128 image l } byteTransition$   {inc ecx / test al,128} //
{ 65 15 183 4 66 image l      {movzx eax,word [r10+rax*2]} //
  255 193 246 196 128 image l } wordTransition$  {inc ecx / test ah,128} //
{ 131 224 127 image l } byteDestination$        {and eax,127} //
{ 37 255 127 0 0 image l } wordDestination$     {and eax,32767} //
{ walkMode~ 1 eq reject.! //
  walkSite. forgetRanges. forgetBound.
  walkPosition~ 0 eq checkWalkInput.? //
  walkPosition~ 0 eq <-? //
  reserve. label~ :finish# reserve. label~ :next#
  walkPosition~ symbol# walkBinding. 139 141 image l emitSlot.
  walkState~ symbol# walkBinding. 139 133 image l emitSlot.
  61 image l walkStates~ value# dword. walkFailed~ target# atLeast.
  fixedInput~ 0 eq lineLengthCheck.? //
  fixedInput~ 1 eq literalLengthCheck.? //
  68 57 201 image l walkFailed~ target# above.     {cmp ecx,r9d} //
  :finish~ target# equal.
  76 141 21 image l walkRows~ target# relative.    {lea r10,[rip+rows]} //
  :next~ target# mark.
  fixedInput~ 0 eq readWalkByte.? //
  fixedInput~ 1 eq readLiteralByte.? //
  105 192 image l walkStride~ value# dword.        {imul eax,eax,stride} //
  1 208 image l                                   {add eax,edx} //
  stopMask~ 128 eq byteTransition.? //
  stopMask~ 128 eq wordTransition.! //
  :finish~ target# unequal.
  68 57 201 image l :next~ target# below.
  :finish~ target# mark.
  stopMask~ 128 eq byteDestination.? //
  stopMask~ 128 eq wordDestination.! //
  137 133 image l emitSlot.
  walkPosition~ symbol# slot. 137 141 image l emitSlot.
  finishWalk. } emitWalk$

{A lane's numeric assignment hides an outer number, but an
 installed memory value still wins. Select it only on a hit.
 No caller storage is changed by the capture.} //
{ 128 189 image l emitFlag. 0 image l
  15 69 133 image l emitSlot. } preferInstalled$
{ arg~ :outer# advance. kind~ loadTag~ eq reject.! //
  operand. :outer~ symbol# slot.
  banks~ memoryStore~ eq preferInstalled.? //
  banks~ mixedStore~ eq preferMemory.? //
  unrestricted. storeValue. } captureNumber$
{Compare lengths before the bytes. Equal empty spans keep
 the zero flag from the length comparison. Every other pair
 leaves the result of the first differing byte in the flags.} //
{ spanSource. 72 137 247 65 137 200 image l  {rdi = left bytes, r8d = length} //
  loadSpan. spanSource. kind~ sameOp~ eq reject.! //
  68 57 193 117 2 243 166 image l           {cmp ecx,r8d / jne done / repe cmpsb} //
  0 leftSlot# 0 operandSlot# isEqual. comparisonGuard. } compareWords$
{ kind~ interpolateTag~ eq <-! //
  posCell~ extentCells~ ge <-? //
  tape posCell~ :tag [l] :tag~ commandTag~ eq <-! //
  posCell~ inc :at# tape :at~ :op [l] :op~ sameOp~ commandBase~ sub eq {1} {0} if exactPair# } inspectWords$
{An interpolated cell can start an integer expression reduced
 by a positive divisor. With one initial factor up to 65535
 and at most 16 more signed words, the magnitude stays below
 2^48. Every intermediate is therefore exact in binary64.
 Only cross the private store and reload made by continueResult.} //
{ 0 validFactor# wideTerms~ 0 gt <-? //
  wideLiteral~ 0 eq <-? //
  wideFactor~ 65535 gt <-? // wideFactor~ -65535 lt <-? //
  1 validFactor# } checkFactor$
{ kind~ literalTag~ eq {1} {0} if :constant#
  kind~ loadTag~ eq {1} {0} if :load#
  kind~ interpolateTag~ eq {1} {0} if :word#
  :constant~ :load~ add :word~ add 1 eq <-! //
  :constant~ wideLiteral# arg~ wideFactor# advance. kind~ :op#
  :op~ remainderOp~ eq {1} {0} if :last#
  :op~ multiplyOp~ eq {1} {0} if :product#
  :op~ addOp~ eq {1} {0} if :plus#
  :op~ subtractOp~ eq {1} {0} if :minus#
  :plus~ :minus~ add :product~ add :last~ add 1 eq <-! //
  :product~ 1 eq checkFactor.? //
  validFactor~ 0 eq <-? //
  advance. kind~ resultTag~ eq <-! //
  :last~ 1 eq {1} {0} if wideChain#
  :last~ 1 eq <-? //
  wideTerms~ 16 ge <-? //
  arg~ :slot# :slot~ 0 le <-? //
  advance. kind~ storeTag~ eq <-! // arg~ :slot~ eq <-! //
  advance. kind~ loadTag~ eq <-! // arg~ :slot~ eq <-! //
  wideTerms; advance. inspectWide.. } inspectWide$
{ checkDivisor. 72 99 201 72 153 72 247 249 image l  {movsxd rcx,ecx / cqo / idiv rcx} //
  positiveResidue. unrestricted.
  advance. resultTag~ expected# consume.
  kind~ printOp~ eq {1} {0} if :print#
  :print~ 1 eq printNumber.? //
  :print~ 0 eq storeValue.? // } reduceWide$
{ 72 15 175 193 image l } wideProduct$
{ 72 1 200 image l } wideAddition$
{ 72 41 200 image l } wideDifference$
{ secondOperand. kind~ :op#
  :op~ remainderOp~ eq reduceWide.? //
  :op~ remainderOp~ eq <-? //
  72 99 201 image l
  :op~ multiplyOp~ eq wideProduct.? //
  :op~ addOp~ eq wideAddition.? //
  :op~ subtractOp~ eq wideDifference.? //
  advance. resultTag~ expected# consume.
  storeTag~ expected# consume. loadTag~ expected# consume.
  wideStep.. } wideStep$
{ posCell~ 2 sub :start# 0 wideTerms# 0 wideChain# 1 validFactor# inspectWide.
  :start~ posCell# advance.
  wideChain~ 0 eq <-? //
  72 99 192 image l wideStep. } tryWide$
{ loadSpan. 0 exactPair# inspectWords. exactPair~ :same#
  :same~ 1 eq compareWords.? //
  :same~ 1 eq <-? //
  kind~ literalTag~ eq {1} {0} if :literal#
  kind~ loadTag~ eq {1} {0} if :load#
  kind~ interpolateTag~ eq {1} {0} if :quoted#
  :literal~ :load~ add :quoted~ add 0 eq {1} {0} if :span#
  :span~ 1 eq useSpan.? //
  :span~ 1 eq <-? //
  unrestricted. 0 constantPair# spanNumber. tryWide.
  1 leftWord# wideChain~ 0 eq binary.? // } interpolateWord$
{ checkTextSlot. textOperand~ 2 ge reject.? //
  textOperand~ 1 eq {1} {0} if :word#
  :word~ 1 eq interpolateWord.? //
  :word~ 1 eq <-? //
  loadSet. expression. } interpolateValue$
{ checkTextSlot. textOperand~ 2 ge reject.? //
  textOperand~ 1 eq storedSpan.? //
  textOperand~ 0 eq expression.? // } scalarStatement$
{ kind~ statementTag#
  statementTag~ realAppendTag~ eq reject.? //
  statementTag~ realJoinTag~ eq joinReals.? //
  statementTag~ realJoinTag~ eq <-? //
  statementTag~ realCopyTag~ eq copyColumn.? //
  statementTag~ realCopyTag~ eq <-? //
  statementTag~ realSumTag~ eq sumReals.? //
  statementTag~ realSumTag~ eq <-? //
  statementTag~ realReadTag~ eq resumeReal.? //
  statementTag~ realReadTag~ eq <-? //
  statementTag~ scaledItemTag~ eq scaledItem.? //
  statementTag~ scaledItemTag~ eq <-? //
  statementTag~ rowJoinTag~ eq joinSpan.? //
  statementTag~ rowJoinTag~ eq <-? //
  statementTag~ interpolateTag~ eq interpolateValue.? //
  statementTag~ interpolateTag~ eq <-? //
  statementTag~ loadTag~ eq scalarStatement.? //
  statementTag~ loadTag~ eq <-? //
  statementTag~ captureTag~ eq captureNumber.? //
  statementTag~ captureTag~ eq <-? //
  statementTag~ finalOrdinalTag~ eq finishOrdinal.? //
  statementTag~ finalOrdinalTag~ eq <-? //
  statementTag~ walkStepTag~ eq emitWalk.? //
  statementTag~ walkStepTag~ eq <-? //
  statementTag~ lineConditionTag~ == lineCondition.? //
  statementTag~ lineConditionTag~ == <-? //
  statementTag~ startLineTag~ == startLine.? //
  statementTag~ startLineTag~ == <-? //
  statementTag~ printItemTag~ == printItem.? //
  statementTag~ printItemTag~ == <-? //
  statementTag~ liveUnlessTag~ == liveUnless.? //
  statementTag~ liveUnlessTag~ == <-? //
  statementTag~ alternativeTag~ == alternativeBody.? //
  statementTag~ alternativeTag~ == <-? //
  statementTag~ joinTag~ == joinBody.? //
  statementTag~ joinTag~ == <-? //
  statementTag~ parameterTag~ == bindParameter.? //
  statementTag~ parameterTag~ == <-? //
  statementTag~ popTag~ == bindParameter.? //
  statementTag~ popTag~ == <-? //
  statementTag~ freshTag~ == freshSlot.? //
  statementTag~ freshTag~ == <-? //
  statementTag~ textTag~ == stringStatement.? //
  statementTag~ textTag~ == <-? //
  statementTag~ beginTag~ == beginBody.? //
  statementTag~ beginTag~ == <-? //
  statementTag~ endTag~ == endBody.? //
  statementTag~ endTag~ == <-? //
  statementTag~ callTag~ == callBody.? //
  statementTag~ callTag~ == <-? //
  statementTag~ tailTag~ == transfer.? //
  statementTag~ tailTag~ == <-? //
  statementTag~ decrementTag~ eq decrement.? //
  statementTag~ decrementTag~ eq <-? //
  statementTag~ incrementTag~ == increment.? //
  statementTag~ incrementTag~ == <-? //
  statementTag~ nameTag~ == nameStatement.? //
  statementTag~ nameTag~ == expression.! // } statement$
{ kind~ 0 == <-? //
  statement. compile.. } compile$

{ writerIndex~ slotCount~ == <-? //
  stores writerIndex~ written [l]
  written~ -1 == unresolved.? //
  writerIndex; checkWriters.. } checkWriters$
{ reserve. label~ unboundLabel# reserve. label~ listFailure# } scopedErrors$
{ unboundLabel~ target# mark.
  reserve. label~ bindingMessage# bindingMessage~ target# invoke.
  {uninitialized binding followed by LF} //
  117 110 105 110 105 116 105 97 108 105 122 101 100 32 98 105 110 100 105 110 103 10 image l
  bindingMessage~ target# mark.
  94 186 22 0 0 0 image l
  reserve. label~ reportError# reportError~ target# jump.
  listFailure~ target# mark.
  reserve. label~ listMessage# listMessage~ target# invoke.
  {list capacity exceeded followed by LF} //
  108 105 115 116 32 99 97 112 97 99 105 116 121 32 101 120 99 101 101 100 101 100 10 image l
  listMessage~ target# mark.
  94 186 23 0 0 0 image l
  reportError~ target# mark. 187 2 0 0 0 137 223 image l
  writeLabel~ target# jump. } bindingFailure$
{Linux places argc at the initial stack pointer. Slang counts
 only user arguments. No call has moved the stack yet.} //
{ argumentCountSlot~ symbol# numericStore~ storage# destination.
  139 4 36 255 200 image l  {mov eax,[rsp] / dec eax} //
  save. } loadArgumentCount$
{A memory binding takes precedence over a numeric assignment.
 Wait for the full writer scan before trusting any load in the
 entry or its callees. An unrelated mixed slot is harmless.} //
{ 0 completeCoverage# } keepLawTest$
{ lawSlot~ argumentCountSlot~ == <-? //
  lawSlot~ symbol# symbolCheck. roleRow.
  roles bankAt~ :bank [l] :bank~ mixedStore~ == keepLawTest.? //
  :bank~ 0 == keepLawTest.? // } checkLawBank$
{ lawSlot~ 1 gt checkLawBank.? // } checkPresenceBank$
{ lawSlot~ lawFrom# } resumeSegment$
{ lawFrom~ lawUntil~ == <-? //
  frames lawFrom~ :tag [l] lawFrom;
  frames lawFrom~ lawSlot [l] lawFrom;
  :tag~ scratchTag~ eq resumeSegment.? //
  :tag~ loadTag~ == checkLawBank.? //
  :tag~ lineConditionTag~ eq checkPresenceBank.? //
  completeCoverage~ 0 == <-? //
  checkLawReads.. } checkLawReads$
{ lawRead~ lawReadEnd~ == <-? //
  tape lawRead~ :cell [l] :cell~ tape lawWrite~ l=
  lawRead; lawWrite; keepCells.. } keepCells$
{ recordOffset~ 2 * =~ :delta#
  rootRecords~ :delta~ + =~ cellOffset# } rootOffset$
{ lawSlot~ symbol# symbolCheck. roleRow.
  roles bankAt~ :bank [l] :bank~ 0 == unresolved.? // } requireLawWriter$
{ lawRead~ lawReadEnd~ == <-? //
  tape lawRead~ :tag [l] lawRead;
  tape lawRead~ lawSlot [l] lawRead;
  :tag~ loadTag~ == requireLawWriter.? //
  checkDiscarded.. } checkDiscarded$
{Copy surviving records in source order. All offsets refer to
 the original tape. No call or intervening write is duplicated.} //
{ testAt~ recordOffset# rootOffset. cellOffset~ lawReadEnd# keepCells.
  hitAt~ recordOffset# rootOffset. cellOffset~ lawRead#
  hitEnd~ recordOffset# rootOffset. cellOffset~ lawReadEnd# keepCells.
  testEnd~ recordOffset# rootOffset. cellOffset~ lawReadEnd# checkDiscarded. } keepHit$
{ siteAt~ sitesEnd~ == <-? //
  limits siteAt~ :field [l] :field~ testAt# siteAt;
  limits siteAt~ :field [l] :field~ hitAt# siteAt;
  limits siteAt~ :field [l] :field~ hitEnd# siteAt;
  limits siteAt~ :field [l] :field~ testEnd# siteAt;
  limits siteAt~ :field [l] :field~ lawUntil# siteAt;
  checkLawReads. completeCoverage~ 0 == <-? //
  keepHit. specializeSites.. } specializeSites$
{ ⟨lastTest lastHit lastEnd afterLast lastCovered⟩private
  testAt~ lastTest# hitAt~ lastHit# hitEnd~ lastEnd# testEnd~ afterLast#
  completeCoverage~ lastCovered#
  1 completeCoverage# firstBodyRecord~ lawFrom# scriptEnd~ lawUntil# checkLawReads.
  completeCoverage~ 0 == <-? //
  rootRecords~ lawRead# rootRecords~ lawWrite#
  entryFrom~ lawFrom# regionEnd~ siteAt# specializeSites.
  lastTest~ testAt# lastHit~ hitAt# lastEnd~ hitEnd# afterLast~ testEnd#
  entryEnd~ lawUntil# lastCovered~ 1 == checkLawReads.? //
  lastCovered~ completeCoverage~ * =~ :elide# :elide~ 1 == keepHit.? //
  extentCells~ lawReadEnd# keepCells. lawWrite~ extentCells# } specializeLaw$

{ tape extentCells #l
3 realMode# 0 realArrays# 0 usesDecimal# 0 hasRows# 0 cellMode# 0 scanningSpan# header. prelude.
badLabel~ unboundLabel# badLabel~ listFailure# scoped~ 1 == scopedErrors.? //
{test eax,eax / jns nonnegative / add eax,r9d / cmp eax,r9d} //
133 192 15 137 3 0 0 0 68 1 200 68 57 200 pinned l
pinned checkWidth #l
0 seededFilter# 0 inCycle# 0 pendingBodies# 0 edgeTop# 0 measuredLoop# 0 registerLoop# plainGuard~ trackCondition# 1 bindingEpoch# 0 branchState# 1 generation# 0 sourceIdentity# 0 current# 0 posCell# 0 slotCount# 0 listCount# forgetBound.
fileBytes l- 0 fileBytes l capacity~ domainLimit~ - =~ lastRowStart#
lastRowStart~ 2 - =~ lastRowStart#
scoped~ typedPlain~ add 0 gt planBanks.? //
realArrays~ 1 eq widenLists.? //
hasRows~ 1 eq openArena.? //
hasLaws~ 1 eq specializeLaw.? //
frames l- argumentCountSlot~ 0 >> loadArgumentCount.? //
ordinalSlot~ 0 gt initialOrdinal.? //
walkMode~ 1 eq walkPrelude.? //
advance. compile. pendingBodies~ 0 gt unresolved.? // branchState~ 0 == reject.! // current~ 0 == reject.! //
runtime. scoped~ 1 == bindingFailure.? //
hasRows~ 1 eq finishArena.? //
usesDecimal~ 1 eq emitDecimalKernel.? // } compileImage$
