{Direct compiler scope reader. Source spans and interned spellings
 stay on the shared input tape. A binding maps a spelling to a fresh
 slot only in the declaring script. Bare data keeps its spelling.} //
{ {invalid private declaration} > 2 <-- } badDeclaration$
{ 1 scoped# } useScopes$
{ wordFrom~ 0 eq useScopes.? //
  wordFrom~ 0 eq <-? //
  wordFrom~ dec pos# peek.
  ch~ openBrace~ eq useScopes.? //
  space~ 1 eq useScopes.? // } builtinBoundary$
{ inspectAt~ 0 eq <-? //
  inspectAt~ dec wordFrom# chars wordFrom~ :end [l]
  :end~ 110 eq builtinBoundary.? //
  :end~ 99 eq <-! //
  inspectAt~ 4 lt <-? //
  inspectAt~ 4 sub wordFrom# inspectAt~ inc wordTo#
  argcMarker~ keyword# 5 wordSize# keywordMatch.
  matchedWord~ 1 eq builtinBoundary.? // } inspectBuiltin$

{ inspectAt~ inc :next# :next~ sourceLength~ eq <-? //
  chars :next~ :lead [l]
  :lead~ slash~ eq useScopes.? //
  :lead~ 99 eq <-! //
  inspectAt~ 5 add wordTo# wordTo~ sourceLength~ gt <-? //
  inspectAt~ wordFrom# copyMarker~ keyword# 5 wordSize# keywordMatch.
  matchedWord~ 1 eq useScopes.? // } inspectList$
{ inspectAt~ 0 eq <-? //
  inspectAt~ inc sourceLength~ ge <-? //
  inspectAt~ inc pos# peek. space~ 0 eq <-? //
  inspectAt~ dec pos# peek. space~ 1 eq useScopes.? // } inspectDivision$
{ inspectAt~ sourceLength~ == <-? //
  chars inspectAt~ :leadByte [l]
  :leadByte~ colon~ == useScopes.? //
  :leadByte~ atSign~ eq useScopes.? //
  :leadByte~ 226 == useScopes.? //
  :leadByte~ 108 eq inspectList.? //
  :leadByte~ escape~ eq useScopes.? //
  :leadByte~ ampersand~ eq useScopes.? //
  :leadByte~ tilde~ eq inspectBuiltin.? //
  :leadByte~ slash~ eq inspectDivision.? //
  scoped~ 1 == <-? //
  inspectAt; inspectSource.. } inspectSource$

{ 0 argument~ - =~ argument# resolve.
  assigned~ 0 == newLocal.? // } colonBinding$
{Bare names are data. An explicit local can be the destination
 of an indexed read, a length query or a numeric input. Check
 the consuming command before giving that name a local slot.} //
{ cursor; cursor~ count~ == invalid.? //
  fetch. 1 wantCommand# find. cursor~ 1 - =~ cursor#
  code~ -1 << invalid.! //
  -2 code~ - =~ consumer# consumer~ commandBase~ + =~ consumer#
  consumer~ readOp~ == <-? //
  consumer~ lengthOp~ == <-? //
  consumer~ inputOp~ == invalid.! // } localDestination$
{ kind~ nameTag~ == localDestination.? //
  resolve. assigned~ 0 == colonBinding.? //
  assigned~ argument# } explicit$
{ assigned~ argument# } useBinding$
{ resolve. assigned~ 0 >> useBinding.? // } implicit$
{ argument~ extras l } noteLookup$
{ kind~ loadTag~ == noteLookup.? //
  kind~ interpolateTag~ == noteLookup.? //
  explicitLocal~ 1 == explicit.? //
  explicitLocal~ 1 == <-? //
  kind~ loadTag~ == implicit.? //
  kind~ storeTag~ == implicit.? //
  kind~ incrementTag~ == implicit.? //
  kind~ decrementTag~ eq implicit.? //
  kind~ incYesTag~ == implicit.? //
  kind~ incNoTag~ == implicit.? //
  kind~ callTag~ == implicit.? //
  kind~ tailTag~ == implicit.? //
  kind~ passYesTag~ eq implicit.? //
  kind~ passNoTag~ eq implicit.? //
  kind~ yesTag~ == implicit.? //
  kind~ noTag~ == implicit.? //
  kind~ interpolateTag~ == implicit.? // } applyBindings$

{A declaration is the first token in a script. Delimiters are
 UTF-8 encodings of the two mathematical angle brackets.} //
{ ⟨pastAngle⟩private
  pos~ 3 + =~ pastAngle#
  pastAngle~ length~ >> badDeclaration.? //
  chars pos~ :openingByte [l] :openingByte~ 226 == badDeclaration.! //
  pos; chars pos~ :middleByte [l] :middleByte~ 159 == badDeclaration.! //
  pos; chars pos~ :finalByte [l] :finalByte~ angleEnd~ == badDeclaration.! //
  pos; } angleBytes$
{ pos~ length~ == badDeclaration.? //
  chars pos~ :symbolByte [l]
  :symbolByte~ 226 == <-? //
  pos; closeNames.. } closeNames$
{ nextspan. start~ length~ == <-? //
  start~ left# pos~ right# bounds.
  first~ colon~ == badDeclaration.? //
  0 explicitLocal# 0 kind# classify. kind~ nameTag~ == badDeclaration.! //
  resolve. assigned~ 0 >> badDeclaration.? //
  newLocal. declarations.. } declarations$
{ ⟨namesFrom namesTo afterNames afterBody⟩private
  168 angleEnd# angleBytes. pos~ namesFrom#
  closeNames. pos~ namesTo# 169 angleEnd# angleBytes.
  pos~ wordFrom# pos~ 7 + =~ pos# pos~ length~ >> badDeclaration.? //
  pos~ wordTo# 7 wordSize# privateStart~ keyword# keywordMatch.
  matchedWord~ 1 == badDeclaration.! //
  pos~ length~ == badDeclaration.? //
  peek. space~ 1 == badDeclaration.! //
  pos~ afterNames# length~ afterBody#
  namesFrom~ pos# namesTo~ length# declarations.
  bindingEnd~ bindingBase~ == badDeclaration.? //
  afterNames~ pos# afterBody~ length# skipspace.
  pos~ length~ == badDeclaration.? // } privateNames$

{Each scope owns a backward chain of operand pairs. Finish children
 before their callers. Copy each chain in reverse into its final
 positions, preserving the source order inside every script.} //
{ owner~ 0 eq unresolved.? // } requireProcedure$
{ openPasses~ 0 gt requireProcedure.? //
  kinds recordIndex #l
  kind~ kinds l argument~ arguments l lastRecord~ bodies l
  recordIndex~ lastRecord# recordCount; } saveRecord$
{ recordCount~ 0 == <-? //
  0 0 tape l recordCount~ 1 - =~ recordCount# makeRoom.. } makeRoom$
{A following unless reads the condition again. Numeric frames that
 only move and calculate values leave that condition alone. Treat
 nested calls and unfamiliar instructions as possible changes.} //
{ 0 conditionStable# } changedCondition$
{ savedValue~ commandBase~ + =~ effectOp#
  effectOp~ addOp~ == <-? //
  effectOp~ subtractOp~ == <-? //
  effectOp~ multiplyOp~ == <-? //
  effectOp~ remainderOp~ == <-? //
  changedCondition. } numericEffect$
{ savedKind~ literalTag~ == <-? //
  savedKind~ loadTag~ == <-? //
  savedKind~ storeTag~ == <-? //
  savedKind~ resultTag~ == <-? //
  savedKind~ popTag~ == <-? //
  savedKind~ parameterTag~ == <-? //
  savedKind~ memoryTag~ == <-? //
  savedKind~ commandTag~ == numericEffect.? //
  savedKind~ commandTag~ == changedCondition.! // } checkEffect$
{ savedKind~ commandTag~ == changedCondition.! //
  savedValue~ printCommand~ == changedCondition.! // } checkPrint$
{ savedKind~ textTag~ <<= checkPrint.? // } checkOutput$
{ lastRecord~ 0 << <-? //
  kinds lastRecord~ savedKind [l] arguments lastRecord~ savedValue [l]
  arity~ 0 >> checkEffect.? //
  arity~ 0 == checkOutput.? //
  endCell~ 1 - =~ endCell# savedValue~ tape endCell~ l=
  endCell~ 1 - =~ endCell# savedKind~ tape endCell~ l=
  bodies lastRecord~ :previousRecord [l] :previousRecord~ lastRecord#
  copyRecords.. } copyRecords$
{ resetIndex~ bindingEnd~ >>= <-? //
  bindings resetIndex~ :localSlot [l]
  freshTag~ tape l :localSlot~ tape l
  resetIndex~ 2 + =~ resetIndex# resetSlots.. } resetSlots$
{Numeric frames use one contiguous range of incoming slots and
 a result line. Numeric calls require completed scripts, so a nested
 call cannot overwrite a live invocation of the same frame.} //
{ {invalid numeric frame} > 2 <-- } badFrame$
{ left~ wordFrom# right~ wordTo# keywordMatch. } tokenIs$
{ parameterIndex~ arity~ == <-? //
  fresh. parameterIndex; reserveInputs.. } reserveInputs$
{ parameterTag~ kind# last~ pound~ == badFrame.! //
  parameterIndex~ 1 + =~ consumed#
  consumed~ arity~ == badFrame.! // } lastInput$
{ assigned~ 0 == badFrame.? // } requireLocal$
{ parameterIndex~ arity~ == <-? //
  cursor~ count~ == badFrame.? //
  fetch. popTag~ kind# last~ atSign~ == lastInput.! //
  inputBase~ parameterIndex~ + =~ argument# saveRecord.
  0 explicitLocal# storeTag~ kind# stem.
  explicitLocal~ 0 == resolve.? //
  explicitLocal~ 0 == requireLocal.? //
  applyBindings. saveRecord.
  cursor; parameterIndex; bindInputs.. } bindInputs$
{ ⟨firstBody⟩private
  coreEnabled~ 0 == <-? //
  cursor~ 2 + =~ firstBody# firstBody~ count~ >>= <-? //
  cursor; fetch. frameStart~ keyword# frameWidthBytes~ wordSize# tokenIs.
  cursor~ 1 - =~ cursor# matchedWord~ 1 == <-! //
  fetch. first~ zero~ << badFrame.? //
  first~ nine~ >> badFrame.? //
  0 kind# left~ digitPos# parseNumber.
  kind~ literalTag~ == badFrame.! //
  argument~ count~ >> badFrame.? //
  argument~ arity#
  count~ 1 - =~ count# count~ cursor#
  fetch. endFrameStart~ keyword# endWidthBytes~ wordSize# tokenIs.
  matchedWord~ 1 == badFrame.! //
  firstBody~ cursor# arity~ 0 == <-? //
  nextSlot~ inputBase# 0 parameterIndex# reserveInputs.
  0 parameterIndex# bindInputs. } readFrame$
{The expression records point backward. Take the pending numeric
 values off the tail, top first. A completed arithmetic expression
 needs a destination before another call can consume its result.
 The file buffer is free between import reads.} //
{ fresh. storeTag~ kind# assigned~ argument# saveRecord.
  loadTag~ fileBytes l assigned~ fileBytes l } captureResult$
{ bodies lastRecord~ :priorRecord [l] :priorRecord~ lastRecord#
  recordCount~ 1 - =~ recordCount# } unlinkValue$
{ arguments lastRecord~ :pendingValue [l]
  pendingKind~ fileBytes l :pendingValue~ fileBytes l
  unlinkValue. 1 moreValues# } takeValue$
{ lastRecord~ 0 << <-? //
  kinds lastRecord~ pendingKind [l]
  pendingKind~ resultTag~ == captureResult.? //
  pendingKind~ resultTag~ == <-? //
  pendingKind~ literalTag~ == takeValue.? //
  pendingKind~ loadTag~ == takeValue.? //
  moreValues~ 0 == <-? //
  0 moreValues# collectValues.. } collectValues$
{ fileBytes pairAt~ pairKind [l]
  pairAt~ 1 + =~ valueAt# fileBytes valueAt~ pairValue [l]
  pairKind~ kind# pairValue~ argument# saveRecord. } emitPair$
{ fileBytes l- 0 moreValues# collectValues. fileBytes lineCells #l } readLine$
{Fixed results use one contiguous run of slots. Only a composed
 fallthrough can reconcile a change of width between exits.} //
{ fresh. resultCount; } addResult$
{ pairAt~ inputCells~ == <-? //
  pairAt~ 2 - =~ pairAt# emitPair.
  firstExit~ 1 == addResult.? //
  storeTag~ kind# returnSlot~ argument# saveRecord.
  returnSlot; returnValues.. } returnValues$
{ 1 firstExit# nextSlot~ resultSlot# } beginResults$
{ lineCells~ inputCells~ <<= badFrame.? //
  0 firstExit# resultCount~ 0 == beginResults.? //
  resultSlot~ returnSlot# lineCells~ pairAt# returnValues.
  resultSlot~ resultCount~ + =~ resultEnd#
  resultEnd~ returnSlot~ == badFrame.! // } writeResults$
{ resultCount~ mixedExits~ eq badFrame.? //
  resultCount~ 0 lt <-? //
  readLine. 0 inputCells# writeResults. } finishResults$

{On the first change of width, reuse the earlier result slots.
 The first exits share the entry default. Later guards overwrite
 presence before testing, so a miss never leaks into the next exit.
 The five fields match the composed line returned by a fold.} //
{ fresh. assigned~ exitTail# 0 initialPresence# } extendExit$
{ exitLimit~ dec exitLimit# exitLimit~ exitTail# 1 initialPresence# } shortenExit$
{ resultSlot~ resultCount~ add exitLimit#
  exitCells~ expectedCells~ gt extendExit.? //
  exitCells~ expectedCells~ lt shortenExit.? //
  limits :shape #l fresh.
  assigned~ limits l exitTail~ limits l
  resultSlot~ limits l exitLimit~ limits l initialPresence~ limits l
  :shape~ resultSlot# mixedExits~ resultCount# } splitExits$
{ resultSlot~ :at#
  limits :at~ exitPresence [l] :at;
  limits :at~ :tail [l] :tail~ exitTail# :at;
  limits :at~ exitBase [l] :at;
  limits :at~ :limit [l] :limit~ exitLimit#
  exitLimit~ exitBase~ sub exitWidth# } readExits$
{ inputCells~ 2 add inputCells# 1 hasTail# } includeTail$
{ pairAt~ 2 sub pairAt# emitPair.
  storeTag~ kind# exitTail~ argument# saveRecord. } writeTail$
{ readExits. exitWidth~ 2 mul :prefixCells#
  0 hasTail# exitCells~ :prefixCells~ 2 add eq includeTail.? //
  lineCells~ inputCells~ sub :prefixCells~ eq badFrame.! //
  0 firstExit# exitBase~ returnSlot# lineCells~ pairAt# returnValues.
  hasTail~ 1 eq writeTail.? //
  literalTag~ kind# hasTail~ argument# saveRecord.
  storeTag~ kind# exitPresence~ argument# saveRecord. } writeMixedExit$
{ resultCount~ 0 le <-? //
  resultCount~ 2 mul expectedCells#
  exitCells~ expectedCells~ eq splitExits.! // } compareWidths$
{ lineCells~ inputCells~ sub exitCells# compareWidths.
  resultCount~ mixedExits~ eq writeMixedExit.? //
  resultCount~ mixedExits~ eq writeResults.! // } writeExit$

{Reset presence on every call. A fixed exit can supply just
 the prefix or the prefix and its final item. A forwarded line
 without early exits already has its own presence slot.} //
{ limits resultSlot~ :presence [l]
  literalTag~ tape l initialPresence~ tape l
  storeTag~ tape l :presence~ tape l } initializePresence$
{ 1 initialPresence# initializePresence. } expectValue$
{ resultSlot~ 4 add :field# limits :field~ :present [l]
  :present~ 0 lt <-? //
  :present~ initialPresence# initializePresence. } expectTail$
{ beginTag~ tape l owner~ tape l
  {The initial presence belongs to the replayed body as well.} //
  tape frameFrom #l
  resultCount~ optionalValue~ eq expectValue.? //
  resultCount~ composedLine~ eq expectTail.? // } startScript$

{The scanner already gives each spelling a slot. Use that slot
 to find the end of a completed signature in limits. Scripts and
 words have separate entries because they can share a spelling.
 The emitter reuses both lists after the reader finishes.} //
{ indexedSlots~ nextSlot~ >>= <-? //
  0 scripts l 0 known l indexedSlots; growSignatures.. } growSignatures$
{ growSignatures. limits signatureEnd #l } endSignature$
{ signatureEnd~ known wordName~ l= } nameFrame$
{Only an empty-line procedure at the same top level can fill
 a forward slot. Numeric frames need their signature at each call.} //
{ nesting~ 1 eq badFrame.! //
  arity~ 0 eq badFrame.! //
  wordName~ 0 eq badFrame.! //
  activePath~ 0 eq badFrame.! // } sibling$
{ sibling. openPasses~ dec openPasses# } closePass$
{ endTag~ tape l 0 tape l owner~ limits l conditionStable~ limits l
  inputBase~ limits l arity~ limits l
  resultSlot~ limits l resultCount~ limits l wordName~ limits l
  endSignature. scripts owner~ :prior [l]
  :prior~ 0 lt closePass.? //
  signatureEnd~ scripts owner~ l=
  wordName~ 0 >> nameFrame.? // } stopScript$
{Keep the emitted body range, a lazy proof address and the
 backward chain beside each numeric signature. The tape includes
 the entry resets for private bindings.} //
{ frameFrom~ limits l endCell~ limits l 0 limits l
  lastRecord~ limits l } recordFrame$
{ arity~ 0 gt finishResults.? //
  owner~ 0 gt startScript.? //
  bindingBase~ inc resetIndex# resetSlots.
  1 conditionStable# printOp~ commandBase~ sub printCommand#
  makeRoom. tape endCell #l
  arity~ 0 gt recordFrame.? //
  copyRecords.
  owner~ 0 gt stopScript.? // } finishScope$

{The same scanner supplies all token ranges. Earlier spans survive
 while a child is being parsed. Limit nesting independently of input.} //
{ pos~ 3 add length~ gt badDeclaration.? //
  pos~ wordFrom# pos~ 3 add wordTo# forkOpen~ keyword# 3 wordSize# keywordMatch.
  matchedWord~ 0 eq privateNames.? // } angleHeader$
{ ch~ 226 == angleHeader.? // } readHeader$
{ starts cursor #l
  skipspace. pos~ length~ << peek.? //
  pos~ length~ << readHeader.? //
  scan. starts count #l -1 lastRecord# 0 recordCount# } openScope$
{ 0 arity# 0 inputBase# 0 resultSlot# 0 resultCount# 0 wordName#
  0 activePath# 0 nextExport# 0 exportEnd# 0 codeFrom# 0 codeTo#
  0 importingPath# 0 actionId# 0 parameter# 0 dispatch# } clearModule$
{ nesting~ frameLimit~ >>= invalid.? //
  nesting; saveTokens.
  owner~ frames frameAt~ l= frameAt;
  bindingBase~ frames frameAt~ l= frameAt;
  lastRecord~ frames frameAt~ l= frameAt;
  recordCount~ frames frameAt~ l= frameAt;
  activePath~ frames frameAt~ l= frameAt;
  nextExport~ frames frameAt~ l= frameAt;
  exportEnd~ frames frameAt~ l= frameAt;
  codeFrom~ frames frameAt~ l= frameAt;
  codeTo~ frames frameAt~ l= frameAt;
  importingPath~ frames frameAt~ l= frameAt;
  actionId~ frames frameAt~ l= frameAt;
  parameter~ frames frameAt~ l= frameAt;
  dispatch~ frames frameAt~ l= frameAt;
  inputBase~ frames frameAt~ l= frameAt;
  arity~ frames frameAt~ l= frameAt;
  wordName~ frames frameAt~ l= frameAt;
  resultSlot~ frames frameAt~ l= frameAt;
  resultCount~ frames frameAt~ l= frameAt;
  clearModule. bindingEnd~ bindingBase#
  child~ owner# inner~ pos# limit~ length# openScope. } descend$
{ bindingBase~ bindingEnd#
  restoreField. restored~ resultCount#
  restoreField. restored~ resultSlot#
  restoreField. restored~ wordName#
  restoreField. restored~ arity#
  restoreField. restored~ inputBase#
  restoreField. restored~ dispatch#
  restoreField. restored~ parameter#
  restoreField. restored~ actionId#
  restoreField. restored~ importingPath#
  restoreField. restored~ codeTo#
  restoreField. restored~ codeFrom#
  restoreField. restored~ exportEnd#
  restoreField. restored~ nextExport#
  restoreField. restored~ activePath#
  restoreField. restored~ recordCount#
  restoreField. restored~ lastRecord#
  restoreField. restored~ bindingBase#
  restoreField. restored~ owner#
  restoreTokens.
  nesting~ 1 - =~ nesting# } ascend$
{ 1 finished# } doneReading$
{ 1 atEnd# } endScope$
{ cursor; } skipComment$
{ finishScope. nesting~ 0 == doneReading.? //
  nesting~ 0 >> ascend.? // } leave$
{ explicitLocal~ 1 == explicit.? //
  explicitLocal~ 1 == <-? //
  resolve. assigned~ 0 >> useBinding.? //
  assigned~ 0 >> <-? //
  owner~ 0 >> badDeclaration.? // } applyDefinition$
{ beginTag~ kind# stem. applyDefinition. argument~ child# cursor; descend. readFrame. } script$
{Each completed definition records its callable slot and optional
 word spelling. A word and a dotted script can share a spelling.} //
{ declared~ 1 - =~ declared# limits declared~ :storedWord [l] :storedWord~ boundWord#
  declared~ 1 - =~ declared# limits declared~ callCount [l]
  declared~ 1 - =~ declared# limits declared~ callResult [l]
  declared~ 1 - =~ declared# limits declared~ :storedArity [l] :storedArity~ callArity#
  declared~ 1 - =~ declared# limits declared~ callInputs [l]
  declared~ 1 - =~ declared# limits declared~ keepsCondition [l]
  declared~ 1 - =~ declared# limits declared~ completedScript [l] } signature$
{ 0 scriptFound# argument~ indexedSlots~ >>= <-? //
  scripts argument~ :scriptSignature [l]
  :scriptSignature~ 0 le <-? //
  :scriptSignature~ declared# signature. 1 scriptFound# } findScript$
{A replacement can call only words visible at its declaration.
 Reading the signature moves declared back to the start of its
 record. That position becomes the cutoff for the next expansion.} //
{ declared~ wordCutoff~ >> <-? //
  signature. } earlierWord$
{ 0 boundWord# argument~ indexedSlots~ >>= <-? //
  known argument~ :entry [l]
  :entry~ 0 == <-? //
  :entry~ declared#
  expansionDepth~ 0 >> earlierWord.? //
  expansionDepth~ 0 == signature.? // } findWord$

{ tokenIs. matchedWord~ 1 == badFrame.? // } reserveWord$
{ frameStart~ keyword# frameWidthBytes~ wordSize# reserveWord.
  endFrameStart~ keyword# endWidthBytes~ wordSize# reserveWord.
  modulesEnabled~ 0 == <-? //
  usingStart~ keyword# 5 wordSize# reserveWord.
  moduleStart~ keyword# 6 wordSize# reserveWord.
  sameStart~ keyword# 4 wordSize# reserveWord.
  dropStart~ keyword# 4 wordSize# reserveWord. } checkWord$
{A frame owns arguments and results. An unframed replacement
 operates on the caller's line. Keep the source range with its
 declaration so later replacements cannot change its dependencies.} //
{ 0 0 limits l inner~ limits l compoundArity~ limits l
  limit~ limits l 0 limits l spellingId~ limits l
  endSignature. signatureEnd~ known spellingId~ l= } compoundWord$
{ fresh. assigned~ child# descend.
  spellingId~ wordName# readFrame. arity~ 0 == badFrame.? // } framedWord$
{ inner~ pos# limit~ length# nextspan.
  start~ length~ == badFrame.? //
  chars start~ :initialByte [l]
  :initialByte~ 226 == framedWord.? //
  :initialByte~ 226 == <-? //
  nextspan. tokenRange. frameStart~ keyword# frameWidthBytes~ wordSize# keywordMatch.
  matchedWord~ wordFrame# wordFrame~ 1 == framedWord.? //
  wordFrame~ 0 == compoundWord.? // } wordBody$
{ owner~ 0 >> badFrame.? //
  coreEnabled~ 0 == badFrame.? //
  quoteChar~ openBrace~ == badFrame.! //
  left; right~ 1 - =~ right# bounds. checkWord.
  0 kind# 0 explicitLocal# classify.
  kind~ nameTag~ == badFrame.! //
  explicitLocal~ 1 == badFrame.? //
  findWord. boundWord~ 0 >> badFrame.? //
  argument~ spellingId# cursor; cursor~ count~ == badFrame.? //
  fetch. width~ 2 == badFrame.! //
  first~ greaterByte~ == badFrame.! //
  last~ less~ == badFrame.! //
  cursor; wordBody.
  1 definedWord# 1 hasWords# } defineWord$
{ scanText~ limit~ == <-? //
  chars scanText~ textByte [l] textByte~ tilde~ == <-? //
  scanText; findSuffix.. } findSuffix$
{ scanText~ inner~ - =~ prefixWidth#
  prefixWidth~ literalLimit~ >> invalid.? //
  textTag~ prefixWidth~ + =~ kind# inner~ argument# saveRecord.
  scanText~ 1 + =~ left# limit~ 1 - =~ right#
  chars right~ closingMark [l] closingMark~ tilde~ == invalid.! //
  intern. resolve. assigned~ 0 == invalid.? //
  suffixTag~ kind# assigned~ argument# saveRecord. } numericSuffix$
{ quoteChar~ openBrace~ == <-! //
  inner~ scanText# findSuffix.
  scanText~ inner~ == <-? //
  scanText~ limit~ == <-? //
  numericSuffix. 1 withSuffix# } checkSuffix$
{When a second operand follows a result, use the same private
 slot as a frame input. The checked operation still runs first.} //
{ lastRecord~ 0 lt <-? //
  kinds lastRecord~ :prior [l] :prior~ resultTag~ eq <-! //
  kind~ :nextKind# argument~ :nextValue#
  {Identify the anonymous continuation on its result. A user
   store followed by a load must still publish its value.} //
  fresh. assigned~ arguments lastRecord~ l=
  assigned~ argument# storeTag~ kind# saveRecord.
  loadTag~ kind# saveRecord.
  :nextKind~ kind# :nextValue~ argument# } continueResult$
{ fetch. width~ 2 == commentCheck.? //
  comment~ 1 == skipComment.? //
  comment~ 1 == <-? //
  0 definedWord# first~ apostrophe~ == defineWord.? //
  definedWord~ 1 == <-? //
  libraryTop~ 1 == badImport.? //
  last~ followingByte# followingByte~ dollar~ == script.? //
  followingByte~ dollar~ == <-? //
  0 withSuffix# checkSuffix. withSuffix~ 1 == <-? //
  literal. applyBindings. kind~ interpolateTag~ eq continueResult.? //
  saveRecord. } quotedToken$
{ first~ quoteChar# left~ 1 + =~ inner# right~ 1 - =~ limit#
  cursor; cursor~ count~ == invalid.? //
  quotedToken. } quoteOperand$
{ argument~ 0 == <-? //
  findScript. scriptFound~ 0 == unresolved.? // } requireScript$
{ emitPair. fresh. storeTag~ kind# assigned~ argument# saveRecord.
  loadTag~ fileBytes pairAt~ l= assigned~ fileBytes valueAt~ l= } snapshot$
{ pairAt~ inputCells~ == <-? //
  pairAt~ 2 - =~ pairAt# snapshot. savePrefix.. } savePrefix$
{ readLine. callArity~ 2 * =~ inputCells#
  lineCells~ inputCells~ << badFrame.? //
  nextSlot~ savedStart# lineCells~ pairAt# } splitLine$
{ splitLine. savePrefix. } takeInputs$
{ pairAt~ inputCells~ == <-? //
  pairAt~ 2 - =~ pairAt# emitPair. restorePrefix.. } restorePrefix$
{ lineCells~ pairAt# restorePrefix. } restoreLine$
{ pairAt~ 0 == <-? //
  pairAt~ 2 - =~ pairAt# emitPair.
  incoming~ 1 - =~ incoming# storeTag~ kind# incoming~ argument# saveRecord.
  passValues.. } passValues$
{ kind~ tailTag~ == <-? //
  lineCells~ 2 == badFrame.? // } requirePass$
{ returnIndex~ callCount~ == <-? //
  loadTag~ kind# callResult~ returnIndex~ + =~ argument# saveRecord.
  returnIndex; receive.. } receive$
{A negative result count describes a line that must be consumed
 at the call site. Only a complete statement can resume traversal.} //
{ expansionDepth~ 0 >> badFrame.? //
  pendingArms~ 0 >> badFrame.? //
  returnedLine~ kind# } passLine$
{ invocationKind~ kind# callArity~ 1 == requirePass.? //
  callInputs~ callArity~ + =~ incoming# passValues.
  callTag~ kind# invoked~ argument# saveRecord.
  restoreLine. 0 kind#
  callCount~ 0 << passLine.? //
  callCount~ 0 << <-? //
  0 returnIndex# receive. 0 kind# } passArguments$
{ argument~ invoked# kind~ invocationKind# takeInputs. passArguments. } numericCall$
{ kind~ tailTag~ eq <-! //
  arity~ 0 gt badFrame.? //
  owner~ 0 gt <-? //
  callTag~ kind# } finalCall$
{A single value before a dotted call is a repeat count. The pass
 form never repeats. A frame that requires inputs cannot consume
 the same value as both its argument and its repeat count.} //
{A literal zero never performs the interpreter's second lookup.
 A nonzero or unknown local count cannot be linked safely.} //
{ fileBytes 0 countKind [l] countKind~ literalTag~ == badFrame.! //
  fileBytes 1 repetitions [l] repetitions~ 0 == badFrame.! //
  0 kind# } emptyRepeat$
{ assigned~ resolvedLocal# argument~ repeatedScript# readLine.
  lineCells~ 0 == <-? //
  lineCells~ 2 == badFrame.! //
  {The interpreter resolves repeated names again outside the
   private scope. Do not turn a failed lookup into a local call.} //
  resolvedLocal~ 0 >> emptyRepeat.? //
  resolvedLocal~ 0 >> <-? //
  0 pairAt# emitPair. repeatTag~ kind# repeatedScript~ argument# } repeatCall$
{ kind~ callTag~ == repeatCall.? //
  finalCall. } procedureCall$
{ arity~ 0 >> badFrame.? // } checkSelf$
{A negative signature reserves a sibling without making it
 callable. The group must close before the next root statement.} //
{ sibling. growSignatures. scripts argument~ :prior [l]
  :prior~ 0 lt <-? //
  -1 scripts argument~ l= openPasses; } openPass$
{ kind~ tailTag~ eq unresolved.! //
  openPass. } futureCall$
{ callArity~ 0 gt numericCall.? //
  callArity~ 0 eq procedureCall.? // } knownCall$

{ argument~ owner~ eq checkSelf.? //
  argument~ owner~ eq <-? //
  findScript.
  scriptFound~ 0 eq futureCall.? //
  scriptFound~ 1 eq knownCall.? // } directCall$
{ requireProcedure. checkSelf.
  argument~ owner~ eq <-? //
  findScript. scriptFound~ 0 eq openPass.? //
  scriptFound~ 0 eq <-? //
  callArity~ 0 gt badFrame.? // } passGuard$
{The comparison consumes two numbers. Save everything below them
 before testing the return. On a miss the following line clear
 discards those values, and the next exit writes a fresh result.} //
{ lastRecord~ 0 << badFrame.? //
  kinds lastRecord~ exitKind [l] exitKind~ commandTag~ == badFrame.! //
  arguments lastRecord~ exitTest [l] kind~ exitSense# unlinkValue.
  2 callArity# splitLine. writeExit.
  2 pairAt# emitPair. 0 pairAt# emitPair.
  commandTag~ kind# exitTest~ argument# saveRecord.
  exitSense~ kind# 0 argument# } numericExit$
{ arity~ 0 >> numericExit.? // } checkReturn$
{ argument~ 0 == checkReturn.? //
  argument~ 0 == <-? //
  requireScript. callArity~ 0 >> badFrame.? // } guardedScript$
