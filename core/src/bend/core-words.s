{Index literal word declarations from the installed standard library.
 Slot zero marks a source span. Ordinary words have positive slots.
 The frame aliases are taken from the two escaped delimiters.} //
{ {unsupported core definition} > 2 <-- } badCore$
{ definitionLeft~ frameStart# definitionSize~ frameWidthBytes# } openingAlias$
{ definitionLeft~ endFrameStart# definitionSize~ endWidthBytes# } closingAlias$
{ bodyEnd~ bodyStart~ - =~ bodySize#
  bodySize~ 2 == <-! //
  chars bodyStart~ aliasEscape [l] aliasEscape~ escape~ == <-! //
  bodyStart~ 1 + =~ aliasAt# chars aliasAt~ delimiter [l]
  delimiter~ 40 == openingAlias.? //
  delimiter~ 41 == closingAlias.? // } frameAlias$
{ findWord. boundWord~ 0 == badCore.! // } uniqueDefinition$
{Reserve the decoded operation beside the source signature.
 A lookup still resolves the declaration at every use.} //
{ 0 0 0 0 limits l
  0 0 limits l bodyStart~ limits l sourceArity~ limits l
  bodyEnd~ limits l 0 limits l argument~ limits l
  endSignature. signatureEnd~ known argument~ l= } indexSource$
{The working library supplies the definitions. Compare each one
 to its installed token sequence, retaining the dependencies of
 matching bodies. During reading, arrays holds one eligibility
 flag per spelling and roles holds pairs of caller and callee.} //
{ checkedSlots~ nextSlot~ >>= <-? //
  0 arrays l checkedSlots; reserveChecks.. } reserveChecks$
{ intern. reserveChecks. checkedWord~ roles l argument~ roles l } noteDependency$
{ last~ dot~ == <-! //
  shorten. last~ dot~ == <-! //
  shorten. noteDependency. } helperDependency$
{ first~ 95 == <-! //  {_helper.. or _helper..?} //
  last~ question~ == shorten.? //
  helperDependency. } scriptDependency$
{ foldName~ keyword# 4 wordSize# tokenIs.
  matchedWord~ 1 == noteDependency.? //
  matchedWord~ 0 == scriptDependency.? // } lineDependency$
{ localNext~ pos# callResult~ length# nextspan.
  start~ localFrom# pos~ localNext#
  templateNext~ pos# bodyEnd~ length# nextspan.
  start~ left# pos~ right# pos~ templateNext#
  left~ right~ == <-? //
  bounds. localFrom~ keyword# localNext~ localFrom~ - =~ wordSize#
  tokenIs. matchedWord~ 1 == <-! //
  lineDependency. compareBody.. } compareBody$
{ findWord. boundWord~ 0 == <-? //
  callArity~ sourceArity~ == <-! //
  argument~ checkedWord# reserveChecks.
  callInputs~ localNext# bodyStart~ templateNext# compareBody.
  left~ right~ == <-! //
  localFrom~ callResult~ == <-! //
  1 arrays checkedWord~ l= } checkBody$
{ ⟨resumeFrom resumeTo⟩private
  pos~ resumeFrom# length~ resumeTo#
  checkBody.
  resumeFrom~ pos# resumeTo~ length# } checkDeclaration$
{ checkingLine~ 1 == checkDeclaration.? //
  checkingLine~ 1 == <-? //
  indexingLibrary~ 1 == uniqueDefinition.? //
  indexSource. frameAlias. } registerWord$
{ last~ apostrophe~ == badCore.! //
  left; right~ 1 - =~ right# left~ definitionLeft# intern. width~ definitionSize#
  nextspan. start~ left# pos~ right# bounds.
  width~ 2 == badCore.! //
  first~ greaterByte~ == badCore.! //
  last~ less~ == badCore.! //
  registerWord. } indexWord$
{ nextspan. start~ length~ == <-? //
  start~ left# pos~ right# bounds.
  first~ apostrophe~ == indexWord.? //
  start~ 1 + =~ bodyStart# pos~ 1 - =~ bodyEnd#
  indexCore.. } indexCore$
{ 0 indexingLibrary# 0 sourceArity#
  chars coreStart #l fileBytes fileLength #l
  0 fileAt# appendFile. chars coreEnd #l
  0 frameWidthBytes# 0 endWidthBytes#
  0 explicitLocal# coreStart~ pos# coreEnd~ length# indexCore.
  frameWidthBytes~ 0 == badCore.? //
  endWidthBytes~ 0 == badCore.? //
  1 hasWords# fileBytes l- } readCore$

{Read a frame containing an optional literal, a named arithmetic
 destination, an escaped built-in and a lookup of the same name.} //
{ nextspan. start~ length~ == badCore.? //
  start~ left# pos~ right# bounds. } coreToken$
{ width~ 2 == badCore.! //
  first~ escape~ == badCore.! // } escaped$
{A source library has a fixed load guard followed by comments
 and literal declarations. Check its header token by token before
 indexing any definitions. Never execute top-level file contents.} //
{ keyword~ headerEnd~ == <-? //
  chars keyword~ headerByte [l] headerByte~ blankByte~ == <-? //
  keyword; headerWord.. } headerWord$
{ keyword~ headerEnd~ >>= <-? //
  keyword~ headerFrom# headerWord. keyword~ headerFrom~ - =~ wordSize#
  keyword~ 1 + =~ nextHeader# headerFrom~ keyword#
  coreToken. tokenIs. matchedWord~ 1 == badCore.! //
  nextHeader~ keyword# checkHeader.. } checkHeader$
{ listFrame~ sourceArity# } lineFrame$
{ first~ escape~ == <-! //
  last~ 40 == <-! //
  width~ 2 == <-! //
  0 sourceArity# lineEnabled~ 1 == lineFrame.? // } escapedFrame$
{ start~ left# pos~ right# bounds. escapedFrame. } inspectFrame$
{ compoundArity~ sourceArity# pos~ afterDefinition# length~ libraryEnd#
  bodyStart~ pos# bodyEnd~ length# nextspan. nextspan.
  start~ length~ << inspectFrame.? //
  afterDefinition~ pos# libraryEnd~ length#
  coreToken. first~ apostrophe~ == badCore.! //
  indexWord. } libraryDefinition$
{ lineEnabled~ 0 == badCore.? //
  stem. listHelper~ sourceArity#
  checkingLine~ 1 == checkDeclaration.? //
  checkingLine~ 1 == <-? //
  uniqueDefinition. indexSource. } indexHelper$
{ last~ definitionSuffix# definitionSuffix~ dollar~ == indexHelper.? //
  definitionSuffix~ dollar~ == <-? //
  afterBodyToken~ pos# libraryDefinition. } beginDefinition$
{ escaped. last~ 41 == badCore.! //
  nextspan. start~ length~ == badCore.! // } closeLibrary$
{ coreToken. first~ libraryLead#
  libraryLead~ escape~ == closeLibrary.? //
  libraryLead~ escape~ == <-? //
  libraryLead~ openBrace~ == badCore.! //
  start~ 1 + =~ bodyStart# pos~ 1 - =~ bodyEnd#
  pos~ afterBodyToken# coreToken. 0 comment#
  width~ 2 == commentCheck.? //
  comment~ 0 == beginDefinition.? //
  libraryWords.. } libraryWords$
{ libraryPath~ left# left~ 10 + =~ right# fileName. loadFile.
  required. coreToken. width~ 2 == badCore.! //
  0 comment# commentCheck. comment~ 1 == badCore.! //
  32 blankByte# chars keyword #l } libraryHeader$
{ chars headerEnd #l checkHeader.
  1 indexingLibrary# libraryWords. fileBytes l- } readDefinitions$
{Reject a changed dependency transitively. The installed library
 uses mutually recursive helpers, so propagate mismatches until
 no more callers change. The emitter later reuses both lists.} //
{ arrays callerId~ :valid [l] :valid~ 0 == <-? //
  0 arrays callerId~ l= 1 changedChecks# } invalidateCaller$
{ dependencyAt~ dependencyEnd~ == <-? //
  roles dependencyAt~ callerId [l] dependencyAt;
  roles dependencyAt~ :callee [l] dependencyAt;
  arrays :callee~ :valid [l] :valid~ 0 == invalidateCaller.? //
  checkDependencies.. } checkDependencies$
{ 0 changedChecks# 0 dependencyAt# checkDependencies.
  changedChecks~ 0 == <-? //
  propagateChanges.. } propagateChanges$
{ referenceAt~ referenceSize~ == <-? //
  extras referenceAt~ :byte [l] :byte~ chars l
  referenceAt; appendTemplate.. } appendTemplate$
{ extras referenceSize #l referenceSize~ 0 == <-? //
  chars :from #l 0 referenceAt# appendTemplate. chars :to #l
  :from~ pos# :to~ length#
  required. coreToken. headerStart~ keyword# checkHeader.
  1 checkingLine# 0 checkedSlots# libraryWords. 0 checkingLine#
  roles dependencyEnd #l propagateChanges. roles l-
  1 installedLine# } verifyLine$
{ tokenIs. matchedWord~ 0 == <-? //
  intern. argument~ checkedSlots~ >>= badCore.? //
  arrays argument~ :valid [l] :valid~ 0 == badCore.? // } lineWord$
{ linePath~ libraryPath# libraryHeader. keyword~ headerStart#
  {0 \( _line.s~ 1 \= \) <-?} //
  48 32 92 40 32 95 108 105 110 101 46 115 126 32 49 32 92 61 32 92 41 32 60 45 63 chars l
  {0 \( 1 _line.s# 0 _lv# std/core.s.} //
  32 48 32 92 40 32 49 32 95 108 105 110 101 46 115 35 32 48 32 95 108 118 35 32 115 116 100 47 99 111 114 101 46 115 46 chars l
  readDefinitions. verifyLine.
  {The counted iterator \&&& and its ordinal n~.} //
  chars iteratorStart #l 92 38 38 38 chars l
  chars ordinalStart #l 110 126 chars l } readLineLibrary$
{ mathPath~ libraryPath# libraryHeader.
  {0 \( _math.s~ 1 \= \) <-?} //
  48 32 92 40 32 95 109 97 116 104 46 115 126 32 49 32 92 61 32 92 41 32 60 45 63 chars l
  {0 \( 1 _math.s# std/line.s.} //
  32 48 32 92 40 32 49 32 95 109 97 116 104 46 115 35 32 115 116 100 47 108 105 110 101 46 115 46 chars l
  readDefinitions. } readMath$
{ 1 supported# } supportedOp$
{ first~ escape~ == badCore.! //
  left; bounds. 1 wantCommand# find.
  code~ -1 << badCore.! //
  -2 code~ - =~ coreCommand#
  coreCommand~ commandBase~ + =~ operationId# } readOperator$
{ readOperator.
  0 supported#
  operationId~ addOp~ == supportedOp.? //
  operationId~ subtractOp~ == supportedOp.? //
  operationId~ multiplyOp~ == supportedOp.? //
  operationId~ remainderOp~ == supportedOp.? //
  supported~ 0 == badCore.? // } coreOperator$
{ 0 kind# classify. kind~ literalTag~ == badCore.! //
  argument~ constantInput# coreToken. } coreConstant$
{ callInputs~ pos# callResult~ length#
  coreToken. width~ 1 == badCore.! //
  first~ zero~ - =~ callArity#
  callArity~ 1 << badCore.? //
  callArity~ 2 >> badCore.? //
  coreToken. escaped. last~ 40 == badCore.! //
  coreToken. } coreFrame$
{ callArity~ 1 == coreConstant.? //
  0 explicitLocal# intern. argument~ arithmeticSlot#
  coreToken. coreOperator.
  coreToken. last~ tilde~ == badCore.! //
  stem. argument~ arithmeticSlot~ == badCore.! //
  coreToken. escaped. last~ 41 == badCore.! //
  nextspan. start~ length~ == badCore.! // } arithmeticBody$
{ literalTag~ kind# constantInput~ argument# saveRecord. } addConstant$
{ 2 pairAt# emitPair. } emitFirst$
{An arithmetic body writes just its declared destination. Preserve
 earlier reads of that slot. Other operands remain available as-is.} //
{ pairAt~ 1 + =~ priorAt# fileBytes priorAt~ priorSlot [l]
  priorSlot~ arithmeticSlot~ == snapshot.? // } checkAlias$
{ pairAt~ inputCells~ == <-? //
  pairAt~ 2 - =~ pairAt# fileBytes pairAt~ priorKind [l]
  priorKind~ loadTag~ == checkAlias.? //
  protectAliases.. } protectAliases$
{ splitLine. protectAliases.
  callArity~ 2 == emitFirst.? //
  0 pairAt# emitPair. callArity~ 1 == addConstant.? //
  commandTag~ kind# coreCommand~ argument# saveRecord.
  resultTag~ kind# 0 argument# saveRecord.
  storeTag~ kind# arithmeticSlot~ argument# saveRecord.
  restoreLine. loadTag~ kind# arithmeticSlot~ argument# } emitArithmetic$
{ arithmeticBody. emitArithmetic. } coreArithmetic$
{A pop takes just the top value. Evaluate the earlier operands
 before overwriting the destination, then restore them in order.} //
{ argument~ popSlot# 1 callArity# takeInputs.
  0 pairAt# emitPair. memoryTag~ kind# popSlot~ argument# saveRecord.
  restoreLine. } popTop$
{ coreEnabled~ 0 == badFrame.? //
  storeTag~ kind# stem. applyBindings. popTop.
  1 handled# cursor; } popLocal$
{ first~ openBrace~ == badCore.! //
  width~ 5 << badCore.? //
  left; right~ 1 - =~ right# bounds.
  first~ tilde~ == badCore.! //
  last~ tilde~ == badCore.! //
  left; right~ 1 - =~ right# intern.
  loadTag~ kind# } bindingValue$
{ bindingValue. saveRecord. } pushBinding$
{ 0 explicitLocal# stem. popTop. } popBinding$
{ nextspan. start~ length~ == <-? //
  start~ left# pos~ right# bounds.
  last~ stackSuffix#
  stackSuffix~ atSign~ == popBinding.? //
  stackSuffix~ atSign~ == pushBinding.! //
  stackBody.. } stackBody$
{ callInputs~ pos# stackBody. 0 kind# } coreStack$
{ callInputs~ pos# callResult~ length# coreToken.
  last~ atSign~ == coreStack.? //
  kind~ 0 == <-? //
  coreFrame. } startCore$

{Compile a dependency from its own declaration. The leaf forms
 cannot call back into a conditional definition. Reject cycles and
 unknown words even when the condition is statically false.} //
{ pos~ resumeAt# length~ resumeEnd#
  completedScript~ 0 == badCore.! //
  nameTag~ kind# startCore.
  kind~ 0 >> coreArithmetic.? //
  kind~ 0 >> saveRecord.? //
  resumeAt~ pos# resumeEnd~ length# } leafBody$
{ stem. findWord. boundWord~ 0 == badCore.? // leafBody. } dependency$
{ framePops~ 0 == <-? //
  last~ atSign~ == badCore.! //
  popBinding. coreToken.
  framePops~ 1 - =~ framePops# frameBindings.. } frameBindings$
{ first~ operandLead# operandLead~ openBrace~ == pushBinding.? //
  operandLead~ openBrace~ == <-? //
  0 kind# classify. kind~ literalTag~ == badCore.! //
  saveRecord. } coreOperand$
{ 0 supported#
  operationId~ lessOp~ == supportedOp.? //
  operationId~ greaterOp~ == supportedOp.? //
  operationId~ equalOp~ == supportedOp.? //
  operationId~ atMostOp~ == supportedOp.? //
  operationId~ atLeastOp~ == supportedOp.? //
  supported~ 0 == badCore.? //
  commandTag~ kind# coreCommand~ argument# saveRecord. } predicate$
{ first~ openBrace~ == <-! //
  pushBinding. coreToken. armInputs.. } armInputs$
{ readLine. lineCells~ 2 == badFrame.! //
  0 pairAt# emitPair. storeTag~ kind# mergedSlot~ argument# saveRecord. } armResult$
{ prefixSlot~ prefixEnd~ == <-? //
  loadTag~ kind# prefixSlot~ argument# saveRecord.
  prefixSlot; restoreSlots.. } restoreSlots$
{ suspendedEnd~ prefixEnd# } restoreEnd$
{ prefixEnd~ suspendedEnd# 0 stableGuard# } nestedBody$
{ pendingArms~ 0 >> nestedBody.? //
  callArity~ framePops# frameBindings.
  {Spill the caller's remaining values once, before either arm
   can overwrite their bindings. Both arms start with an empty line.} //
  0 callArity# nextSlot~ prefixSlot# takeInputs. nextSlot~ prefixEnd#
  coreOperand. coreToken. coreOperand. coreToken. readOperator. predicate.
  fresh. assigned~ mergedSlot#
  branchTag~ kind# mergedSlot~ argument# saveRecord.
  pos~ armStart# coreToken. armInputs.
  last~ question~ == badCore.! //
  dependency. armResult.
  alternativeTag~ kind# mergedSlot~ argument# saveRecord.
  armStart~ pos# coreToken. armInputs. coreToken.
  last~ armSuffix# armSuffix~ bang~ == dependency.? //
  armSuffix~ bang~ == coreToken.? //
  escaped. last~ 41 == badCore.! //
  nextspan. start~ length~ == badCore.! //
  armResult. joinTag~ kind# mergedSlot~ argument# saveRecord.
  restoreSlots. loadTag~ kind# mergedSlot~ argument#
  pendingArms~ 0 >> restoreEnd.? // } conditionalBody$
{An expansion saves only the token cursor, lookup boundary and
 private binding range. The caller's pending operands stay on the
 same record chain. Nested calls see strictly earlier declarations.} //
{ nesting~ expansionDepth~ + =~ combinedDepth#
  combinedDepth~ 64 >>= badFrame.? //
  cursor~ 1 + =~ wordResume#
  wordResume~ frames frameAt~ l= frameAt;
  count~ frames frameAt~ l= frameAt;
  wordCutoff~ frames frameAt~ l= frameAt;
  bindingBase~ frames frameAt~ l= frameAt;
  bindingEnd~ bindingBase# expansionDepth;
  starts cursor #l scan. starts count #l
  cursor~ 1 - =~ cursor# 0 kind# } expandRange$
{ callInputs~ pos# callResult~ length# expandRange.
  declared~ wordCutoff# } expandWord$
{ bindingBase~ bindingEnd#
  frameAt~ 1 - =~ frameAt# frames frameAt~ oldBase [l] oldBase~ bindingBase#
  frameAt~ 1 - =~ frameAt# frames frameAt~ oldCutoff [l] oldCutoff~ wordCutoff#
  frameAt~ 1 - =~ frameAt# frames frameAt~ oldEnd [l] oldEnd~ count#
  frameAt~ 1 - =~ frameAt# frames frameAt~ oldNext [l] oldNext~ cursor#
  expansionDepth~ 1 - =~ expansionDepth# } resumeWord$
{An ordinary source comparison consumes the top two numbers.
 Both continuations start with the same lower values, followed by
 the literals and lookups between the test and the guarded word.
 Match the complete return line before exposing any result.} //
{ 0 stableGuard# } changesGuard$
{Match the entire frame backwards. The saved input line occupies
 the front of fileBytes. Append each operation after it and read
 them in reverse so each intermediate write and check stays in
 source order. On a mismatch pass the original saved arguments.} //
{ 0 candidateKind# candidateRecord~ 0 lt <-? //
  kinds candidateRecord~ candidateKind [l]
  arguments candidateRecord~ candidateValue [l]
  bodies candidateRecord~ :prior [l] :prior~ candidateRecord# } previousOperand$
{ inlineAt~ dec inlineAt# fileBytes inlineAt~ :cell [l]
  :cell~ inlineCell# } readInline$
{ inlineInput~ kind# inlineValue~ argument# saveRecord. } emitInput$
{ literalTag~ kind# inlineCell~ argument# saveRecord. } emitInlineLiteral$
{ inlineAt~ lineCells~ eq <-? //
  emitInput. readInline. inlineCell~ :right# readInline.
  :right~ loadTag~ eq emitInput.? //
  :right~ literalTag~ eq emitInlineLiteral.? //
  readInline. commandTag~ kind# inlineCell~ argument# saveRecord.
  resultTag~ kind# 0 argument# saveRecord.
  readInline. storeTag~ kind# inlineCell~ argument# saveRecord.
  loadTag~ inlineInput# inlineCell~ inlineValue# emitOperations.. } emitOperations$
{ fileBytes inlineAt #l inlineAt~ lineCells~ eq <-? //
  fileBytes 0 :tag [l] fileBytes 1 :value [l]
  :tag~ inlineInput# :value~ inlineValue#
  emitOperations. restoreLine. emitInput.
  0 kind# 1 inlined# } emitInlineFrame$
{ candidateValue~ callInputs~ eq <-! //
  candidateRecord~ 0 ge <-? //
  {Only a fresh parameter slot can lose its assignment.} //
  inlineDestination~ callInputs~ gt emitInlineFrame.? // } matchParameter$
{ 1 acceptedRight# } acceptRight$
{ candidateValue~ inlineLiteral~ eq acceptRight.? // } repeatedInput$
{ candidateValue~ inlineDestination#
  previousOperand. candidateKind~ storeTag~ eq <-! //
  candidateValue~ inlineDestination~ eq <-! //
  previousOperand. candidateKind~ popTag~ eq matchParameter.? //
  candidateKind~ resultTag~ eq <-! //
  previousOperand. candidateKind~ commandTag~ eq <-! //
  candidateValue~ inlineCommand#
  previousOperand. candidateKind~ inlineRight# candidateValue~ inlineLiteral#
  previousOperand. candidateKind~ loadTag~ eq <-! //
  0 acceptedRight# inlineRight~ literalTag~ eq acceptRight.? //
  inlineRight~ loadTag~ eq repeatedInput.? //
  acceptedRight~ 1 eq <-! //
  inlineDestination~ fileBytes l inlineCommand~ fileBytes l
  inlineLiteral~ fileBytes l inlineRight~ fileBytes l
  matchOperation.. } matchOperation$
{ spilling~ 1 eq <-! //
  iterating~ mapping~ eq <-! //
  callArity~ 1 eq <-! //
  callCount~ 1 eq <-! //
  keepsCondition~ 1 eq <-! //
  declared~ dec :body# limits :body~ :tail [l] :tail~ candidateRecord#
  previousOperand. candidateKind~ storeTag~ eq <-! //
  candidateValue~ callResult~ eq <-! //
  previousOperand. candidateKind~ loadTag~ eq <-! //
  matchOperation. } inspectInlineFrame$
{ keepsCondition~ 0 eq changesGuard.? //
  completedScript~ invoked# tailTag~ invocationKind# takeInputs.
  0 inlined# inspectInlineFrame.
  inlined~ 0 eq passArguments.? // } invokeWord$

{ pairAt~ 0 == <-? //
  pairAt~ 2 - =~ pairAt# fresh. returnSlots.. } returnSlots$
{ cursor; 1 inputRead# } nextInput$
{Recognize the quoted selectors from their literal core definitions.
 The two wrappers supply an empty quotation and optionally swap it.
 Check the installed selector before trusting either wrapper.} //
{ 1 doubleQuote# } pairOfQuotes$
{ singleFrom~ trueFrom# singleTo~ trueTo# } useTrue$
{ singleFrom~ falseFrom# singleTo~ falseTo# } useFalse$
{ first~ openBrace~ == badFrame.! //
  left~ 1 + =~ singleFrom# right~ 1 - =~ singleTo# } quoteRange$
{ cursor; cursor~ count~ == badFrame.? // fetch. } nextSelector$
{ 0 explicitLocal# intern. findWord. boundWord~ 0 == badCore.? //
  completedScript~ 0 == badCore.! // } selectorWord$
{The selector consumes one quotation on success, or discards the
 lower of two on failure. Verify the actual pop and lookup shapes.
 Only numbers have native slots, so do not expose a saved quotation
 as a numeric value through the library's scratch bindings.} //
{ coreToken. last~ atSign~ == badCore.! // stem. } selectorPop$
{ coreToken. bindingValue. argument~ topName~ == badCore.! // } pushTop$
{ selectorPop. argument~ lowerName# lowerName~ topName~ == badCore.? //
  lowerName~ indexes l pushTop. } keepTop$
{ coreToken. bindingValue. argument~ lowerName~ == badCore.! // } pushLower$
{ pos~ afterSelector# length~ selectorEnd# selectorWord.
  callInputs~ pos# callResult~ length#
  selectorPop. argument~ topName# topName~ indexes l
  pops~ 2 == keepTop.? //
  pushes~ 2 == pushLower.? //
  nextspan. start~ length~ == badCore.! //
  afterSelector~ pos# selectorEnd~ length# } selectorStack$
{ callInputs~ pos# callResult~ length#
  coreToken. last~ question~ == badCore.! //
  shorten. 1 pops# 0 pushes# selectorStack.
  coreToken. last~ bang~ == badCore.! //
  shorten. 2 pops# 1 pushes# selectorStack.
  coreToken. escaped. last~ tilde~ == badCore.! //
  nextspan. start~ length~ == badCore.! // } verifyChoice$
{ scratchIndex~ scratchCount~ == <-? //
  indexes scratchIndex~ scratchName [l]
  scratchName~ exposedName~ == badCore.? //
  scratchIndex; checkScratch.. } checkScratch$
{ exposedAt~ exposedCount~ == <-? //
  extras exposedAt~ exposedName [l]
  0 scratchIndex# checkScratch. exposedAt; checkExposure.. } checkExposure$
{ indexes scratchCount #l scratchCount~ 0 == <-? //
  extras exposedCount #l 0 exposedAt# checkExposure.
  indexes l- extras l- } checkSelectors$
{ quoteRange. useFalse. nextSelector. selectorWord. verifyChoice. } twoQuotes$
{ selectorWord. callResult~ length# callInputs~ pos#
  coreToken. first~ openBrace~ == badCore.! //
  width~ 2 == badCore.! //
  coreToken. pos~ wrapperAt# nextspan.
  start~ length~ == <-? //
  {The unless wrapper swaps the two quotations before selection.} //
  2 pops# 2 pushes# selectorStack.
  useFalse. 0 trueFrom# 0 trueTo#
  wrapperAt~ pos# coreToken. pos~ wrapperAt# nextspan.
  start~ length~ == badCore.! // } wrapper$
{ wrapper. selectorWord. verifyChoice. } oneQuote$
{ 1 quotedChoice# quoteRange. useTrue.
  0 falseFrom# 0 falseTo# nextSelector. 0 doubleQuote#
  first~ openBrace~ == pairOfQuotes.? //
  doubleQuote~ 1 == twoQuotes.? //
  doubleQuote~ 0 == oneQuote.? // } readQuotes$
{ width~ 5 << readQuotes.? //
  quotedChoice~ 1 == <-? //
  left~ 1 + =~ innerByte# chars innerByte~ firstInside [l]
  firstInside~ tilde~ == readQuotes.! // } inspectQuote$
{ cursor~ count~ == badFrame.? //
  fetch. last~ question~ == <-? //
  first~ openBrace~ == inspectQuote.? //
  quotedChoice~ 1 == <-? //
  last~ bang~ == <-? //
  0 explicitLocal# 0 kind# first~ argumentLead#
  argumentLead~ openBrace~ == bindingValue.? //
  argumentLead~ openBrace~ == classify.! //
  applyBindings.
  kind~ literalTag~ == saveRecord.? //
  kind~ loadTag~ == saveRecord.? //
  kind~ literalTag~ == nextInput.? //
  kind~ loadTag~ == nextInput.? //
  inputRead~ 0 == badFrame.? //
  0 inputRead# armArguments.. } armArguments$
{ nameTag~ kind# startCore. kind~ 0 == <-? //
  last~ guardedSuffix# guardedSuffix~ atSign~ == conditionalBody.? //
  guardedSuffix~ atSign~ == coreArithmetic.! //
  saveRecord. 0 kind# } guardedCore$
{ 0 explicitLocal# stem. findWord. boundWord~ 0 == unresolved.? //
  callArity~ compoundArity~ == expandWord.? //
  callArity~ compoundArity~ == <-? //
  completedScript~ 0 >> invokeWord.? //
  completedScript~ 0 >> <-? //
  guardedCore. } guardedWord$
{ pairAt~ 0 == <-? //
  pairAt~ 2 - =~ pairAt# emitPair.
  storeTag~ kind# outputSlot~ argument# saveRecord.
  outputSlot; storeArm.. } storeArm$
{Only the outer choice belongs to the law. Inner choices save
 and restore branchRecord as they enter and leave each arm.} //
{ recordCount~ hitEnd# lastRecord~ trueTail# } endProvenArm$
{ recordCount~ testEnd# lastRecord~ choiceJoin# } endProvenChoice$
{ readLine. lineCells~ 0 == badFrame.? //
  lineCells~ shape# nextSlot~ outputBase#
  outputBase~ arguments branchRecord~ l=
  lineCells~ pairAt# returnSlots.
  outputBase~ outputSlot# lineCells~ pairAt# storeArm.
  branchRecord~ lawBranch~ == endProvenArm.? //
  alternativeTag~ kind# outputBase~ argument# saveRecord. } trueResults$
{ outputAt~ outputSlot~ == <-? //
  loadTag~ kind# outputAt~ argument# saveRecord.
  outputAt; joinedValues.. } joinedValues$
{ readLine. lineCells~ shape~ == badFrame.! //
  outputBase~ outputSlot# lineCells~ pairAt# storeArm.
  joinTag~ kind# outputBase~ argument# saveRecord.
  branchRecord~ lawBranch~ == endProvenChoice.? //
  outputBase~ outputAt# joinedValues. 0 kind# } falseResults$
{ limits quoteLimit #l } outerWords$
{ wordCutoff~ quoteLimit# } wordCutoffForQuote$
{ expansionDepth~ 0 == outerWords.? //
  expansionDepth~ 0 >> wordCutoffForQuote.? //
  expandRange. quoteLimit~ wordCutoff# } expandQuote$
{ trueFrom~ pos# trueTo~ length# expandQuote. } trueQuote$
{ falseFrom~ pos# falseTo~ length# expandQuote. } falseQuote$
{ prefixStart~ prefixSlot# restoreSlots.
  armCursor~ cursor# 0 inputRead# 0 quotedChoice# armArguments. } beginArm$
{ 1 otherWord# } pairedGuard$
{ last~ bang~ == pairedGuard.? // } testPair$
{ 0 otherWord# cursor;
  cursor~ count~ << fetch.? //
  cursor~ count~ << testPair.? //
  otherWord~ 1 == <-? //
  cursor~ 1 - =~ cursor# } followingGuard$
{A guard can expand a chain of earlier definitions. Resume the
 branch only when the reader returns to its original word depth.
 Advance over each guard exactly once, including identity arms.} //
{Suspend a caller while an expanded word or quotation makes
 its own choice. Its comparison can change the next outer guard.
 Save record indices, never a copy of the caller's active line.} //
{ choiceTop~ frames l guardDepth~ frames l prefixStart~ frames l prefixEnd~ frames l
  armCursor~ frames l firstGuard~ frames l branchRecord~ frames l shape~ frames l
  outputBase~ frames l pendingArms~ frames l
  frames choiceTop #l } saveChoice$
{ choiceTop~ 1 - =~ choiceTop# frames choiceTop~ oldPendingArms [l] oldPendingArms~ pendingArms#
  choiceTop~ 1 - =~ choiceTop# frames choiceTop~ oldOutputBase [l] oldOutputBase~ outputBase#
  choiceTop~ 1 - =~ choiceTop# frames choiceTop~ oldShape [l] oldShape~ shape#
  choiceTop~ 1 - =~ choiceTop# frames choiceTop~ oldBranchRecord [l] oldBranchRecord~ branchRecord#
  choiceTop~ 1 - =~ choiceTop# frames choiceTop~ oldFirstGuard [l] oldFirstGuard~ firstGuard#
  choiceTop~ 1 - =~ choiceTop# frames choiceTop~ oldArmCursor [l] oldArmCursor~ armCursor#
  choiceTop~ 1 - =~ choiceTop# frames choiceTop~ oldPrefixEnd [l] oldPrefixEnd~ prefixEnd#
  choiceTop~ 1 - =~ choiceTop# frames choiceTop~ oldPrefixStart [l] oldPrefixStart~ prefixStart#
  choiceTop~ 1 - =~ choiceTop# frames choiceTop~ oldGuardDepth [l] oldGuardDepth~ guardDepth#
  choiceTop~ 1 - =~ choiceTop# frames choiceTop~ oldChoiceTop [l] oldChoiceTop~ choiceTop# } restoreChoice$
{ 0 pendingArms# 0 stableGuard#
  choiceTop~ 0 >> restoreChoice.? // } leaveChoice$
{ cursor; 2 pendingArms# } cursorAfterQuote$
{A call may set the condition again. Join its results against
 the skipped call first. The second guard now sees that entire
 line and tests the last comparison actually executed.} //
{ falseResults. 0 callArity# takeInputs.
  savedStart~ prefixStart# nextSlot~ prefixEnd#
  liveUnlessTag~ kind# 0 argument# saveRecord. recordIndex~ branchRecord#
  prefixStart~ prefixSlot# restoreSlots.
  guardedWord. cursor; 3 pendingArms# } startUnless$
{ trueResults. prefixStart~ prefixSlot# restoreSlots.
  falseResults. leaveChoice. } finishUnless$
{ stableGuard~ 0 == startUnless.? //
  pendingArms~ 3 == <-? //
  guardedWord. } secondGuard$
{ trueResults. beginArm.
  quotedChoice~ 1 == falseQuote.? //
  quotedChoice~ 1 == cursorAfterQuote.? //
  quotedChoice~ 1 == <-? //
  1 otherWord# firstGuard~ question~ == followingGuard.? //
  otherWord~ 1 == secondGuard.? //
  pendingArms~ 3 == <-? //
  cursor; 2 pendingArms# } startAlternative$
{ falseResults. leaveChoice. } finishChoice$
{ pendingArms~ 0 >> saveChoice.? //
  0 shape# 0 outputBase#
  2 callArity# takeInputs.
  savedStart~ prefixStart# nextSlot~ prefixEnd#
  emitFirst. 0 pairAt# emitPair. predicate.
  branchTag~ kind# 0 argument# saveRecord. recordIndex~ branchRecord#
  cursor; cursor~ armCursor# beginArm. last~ firstGuard#
  expansionDepth~ guardDepth# 1 pendingArms# 1 stableGuard#
  quotedChoice~ 1 == trueQuote.? //
  quotedChoice~ 1 == <-? //
  firstGuard~ question~ == guardedWord.? //
  0 kind# } guardedValues$
{ 1 simpleGuard# } directGuard$
{ width~ 3 << <-? //
  right~ 2 - =~ suffixAt# chars suffixAt~ guardSuffix [l]
  guardSuffix~ dot~ == directGuard.? //
  guardSuffix~ semicolon~ == directGuard.? //
  guardSuffix~ minus~ == directGuard.? // } testGuard$
{ cursor; cursor~ count~ == badFrame.? //
  fetch. 0 simpleGuard#
  last~ question~ == testGuard.? //
  last~ bang~ == testGuard.? //
  cursor~ 1 - =~ cursor# } inspectGuard$
{A filter keeps the original item. For sum and product, the
 discarded items become the respective identity. Count and
 printing use a separate Boolean result for each predicate.} //
{ literalTag~ kind# 1 argument# } keepOne$
{ itemAt~ lineBase~ - =~ itemOffset#
  flagBase~ itemOffset~ + =~ filterSlot# } printFlag$
{ loadTag~ kind# itemAt~ argument# saveRecord.
  nameTag~ kind# collected~ argument# saveRecord.
  commandTag~ kind# appendOp~ commandBase~ - =~ argument# saveRecord. } collectItem$
{An immediate reduction can share a straight-line pass. Limit
 the callback to numeric records, so every external lookup runs
 on the first item. A call, choice, print or nested traversal
 keeps its original boundary and finishes before reduction.} //
{ 1 numericRecord# } allowRecord$
{ stableMap~ 1 == allowRecord.? // } allowFrame$
{ inspectRecord~ passBoundary~ == <-? //
  inspectRecord~ 0 << <-? //
  kinds inspectRecord~ passKind [l] 0 numericRecord#
  passKind~ callTag~ == allowFrame.? //
  passKind~ literalTag~ == allowRecord.? //
  passKind~ loadTag~ == allowRecord.? //
  passKind~ storeTag~ == allowRecord.? //
  passKind~ resultTag~ == allowRecord.? //
  passKind~ memoryTag~ == allowRecord.? //
  passKind~ commandTag~ == allowRecord.? //
  numericRecord~ 0 == <-? //
  bodies inspectRecord~ precedingRecord [l]
  precedingRecord~ inspectRecord# checkPass.. } checkPass$
{ spillConsumer~ summing~ << <-? //
  spillConsumer~ counting~ >> <-? //
  lastRecord~ inspectRecord# checkPass.
  inspectRecord~ passBoundary~ == <-! //
  spillConsumer~ consumerMode# } tryReduction$
{ spilling~ 0 == <-? //
  iterationDepth~ 0 >> <-? //
  tryReduction. } filterReduction$
{ iterationDepth~ 0 >> <-? //
  consumerMode~ 0 == collectItem.? // } collectMatch$
{A direct read of the same slot on each visit can fail only
 on the first visit. Before moving it past the map, check the
 callback's writes against the resolved slot.} //
{ fileBytes 1 thresholdSlot [l] } rememberThreshold$
{ -1 thresholdSlot# } literalTest$
{ spilling~ 1 == <-! //
  iterationDepth~ 0 == <-! //
  {Retain a test for a possible map or a direct sum.} //
  spillConsumer~ 0 eq {summing~} {spillConsumer~} if :consumer#
  :consumer~ summing~ eq <-! //
  lineCells~ 4 == <-! //
  recordCount~ simpleTestSize~ == <-! //
  fileBytes 0 :rightKind [l] 0 thresholdSlot#
  :rightKind~ loadTag~ == rememberThreshold.? //
  :rightKind~ literalTag~ == literalTest.? //
  thresholdSlot~ 0 == <-? //
  fileBytes 2 :leftKind [l] :leftKind~ loadTag~ == <-! //
  fileBytes 3 :source [l] :source~ itemAt~ == <-! //
  lastRecord~ simpleTest# } rememberTest$
{ 2 callArity# takeInputs. emitFirst. 0 pairAt# emitPair. predicate.
  rememberTest.
  filterReduction.
  itemAt~ filterSlot# consumerMode~ printing~ == printFlag.? //
  branchTag~ kind# filterSlot~ argument# saveRecord.
  spilling~ 1 == collectMatch.? //
  loadTag~ kind# itemAt~ argument#
  consumerMode~ printing~ == keepOne.? //
  consumerMode~ counting~ == keepOne.? //
  saveRecord. storeTag~ kind# filterSlot~ argument# saveRecord.
  alternativeTag~ kind# filterSlot~ argument# saveRecord.
  literalTag~ kind# 0 argument# consumerMode~ multiplying~ == keepOne.? //
  saveRecord. storeTag~ kind# filterSlot~ argument# saveRecord.
  joinTag~ kind# filterSlot~ argument# saveRecord.
  1 filterReady# 0 kind# } filterChoice$
{A named predicate can end with a call to another declared
 word. Each suspended word must return at the end of its body.
 The four saved fields start with resume cursor and token count.} //
{ predicateDepth~ callbackDepth~ == filterChoice.? //
  predicateDepth~ callbackDepth~ == <-? //
  predicateFrame~ 4 - =~ predicateFrame#
  frames predicateFrame~ resumeToken [l]
  predicateFrame~ 1 + =~ endField# frames endField~ endToken [l]
  resumeToken~ endToken~ == <-! //
  predicateDepth~ 1 - =~ predicateDepth# predicateTail.. } predicateTail$
{ iterating~ 0 == <-? //
  iterating~ filtering~ == <-! //
  cursor~ 1 + =~ comparisonEnd# comparisonEnd~ count~ == <-! //
  iterationDepth~ 1 + =~ callbackDepth#
  expansionDepth~ predicateDepth# frameAt~ predicateFrame#
  predicateDepth~ callbackDepth~ >>= predicateTail.? // } finalPredicate$
{ finalPredicate. kind~ 0 eq <-? //
  inspectGuard. simpleGuard~ 0 eq guardedValues.? //
  simpleGuard~ 0 eq <-? //
  pendingArms~ 0 gt badFrame.? //
  predicate. 0 kind# } emitComparison$

{A cached operation holds the arity, command, destination and
 optional literal. A comparison has no destination. Keep operand
 snapshots, branch selection and checked emission at the call site.} //
{ declared~ 4 sub :field#
  callArity~ limits :field~ l= :field;
  coreCommand~ limits :field~ l= :field;
  arithmeticSlot~ limits :field~ l= :field;
  callArity~ 1 eq <-! //
  constantInput~ limits :field~ l= } rememberCore$
{ callArity~ 2 eq badCore.! //
  readOperator. coreToken. escaped. last~ 41 eq badCore.! //
  nextspan. start~ length~ eq badCore.! //
  0 arithmeticSlot# rememberCore. emitComparison. } comparisonWord$
{ arithmeticBody. rememberCore. emitArithmetic. } arithmeticWordBody$
{ startCore. kind~ 0 eq <-? //
  first~ coreLead# coreLead~ escape~ eq comparisonWord.? //
  coreLead~ escape~ eq <-? //
  last~ bodySuffix# bodySuffix~ atSign~ eq conditionalBody.? //
  bodySuffix~ atSign~ eq arithmeticWordBody.! // } decodeCore$
{ coreCommand~ commandBase~ add operationId# emitComparison. } reuseComparison$
{ declared~ 4 sub :field#
  limits :field~ :arity [l] :arity~ 0 eq decodeCore.? //
  :arity~ 0 eq <-? //
  :arity~ callArity# :field;
  limits :field~ :command [l] :command~ coreCommand# :field;
  limits :field~ :slot [l] :slot~ arithmeticSlot# :field;
  limits :field~ :constant [l] :constant~ constantInput#
  :slot~ 0 eq reuseComparison.? //
  :slot~ 0 eq <-? //
  emitArithmetic. } coreCall$

{A list reduction binds a literal list name, measures that list,
 then visits its elements by ordinal. Follow the frame's actual
 iterator and helper. Reject any extra work in either body.} //
{ coreToken. bindingValue. argument~ sourceName~ == badCore.! // } listSource$
{ coreToken. last~ tilde~ == badCore.! // stem.
  argument~ accumulatorName~ == badCore.! // } accumulatorRead$
{ coreToken. last~ pound~ == badCore.! // stem.
  argument~ accumulatorName~ == badCore.! // } accumulatorWrite$
{ coreToken. bindingValue. argument~ itemName~ == badCore.! // } itemRead$
{ coreToken. ordinalStart~ keyword# 2 wordSize# tokenIs.
  matchedWord~ 1 == badCore.! // } ordinalRead$
{ coreToken. readOperator. operationId~ expected~ == badCore.! // } listOperation$
{ coreToken. 0 kind# classify. kind~ literalTag~ == badCore.! //
  argument~ 0 == badCore.! // } requireZero$
{ itemRead. coreToken. last~ question~ == badCore.! //
  shorten. last~ pound~ == badCore.! // stem.
  argument~ accumulatorName~ == badCore.! //
  commentOp~ expected# listOperation. } guardedItem$
{ itemRead. accumulatorRead. coreToken. readOperator.
  0 supported# operationId~ lessOp~ == supportedOp.? //
  operationId~ greaterOp~ == supportedOp.? //
  supported~ 0 == badCore.? //
  coreCommand~ reductionCommand# guardedItem.
  ordinalRead. requireZero. equalOp~ expected# listOperation. guardedItem. } extremumStep$
{ accumulatorRead. itemRead. coreToken. coreOperator. coreCommand~ reductionCommand#
  coreToken. 0 kind# classify. kind~ resultTag~ == badCore.! //
  accumulatorWrite. } arithmeticStep$
{ helperFrom~ pos# helperTo~ length# listSource. ordinalRead.
  coreToken. intern. argument~ itemName# itemName~ indexes l
  itemName~ sourceName~ == badCore.? //
  itemName~ accumulatorName~ == badCore.? //
  itemName~ lengthName~ == badCore.? //
  readOp~ expected# listOperation.
  pos~ updateStart# coreToken. first~ updateLead# updateStart~ pos#
  updateLead~ openBrace~ == extremumStep.? //
  updateLead~ openBrace~ == arithmeticStep.! //
  nextspan. start~ length~ == badCore.! // } reductionStep$
{ coreFrame. callArity~ 1 == badCore.! //
  last~ atSign~ == badCore.! // stem.
  argument~ sourceName# sourceName~ indexes l
  coreToken. 0 kind# classify. kind~ literalTag~ == badCore.! //
  argument~ identityValue#
  coreToken. last~ pound~ == badCore.! // stem.
  argument~ accumulatorName# accumulatorName~ indexes l
  accumulatorName~ sourceName~ == badCore.? //
  listSource. coreToken. intern. argument~ lengthName# lengthName~ indexes l
  lengthName~ sourceName~ == badCore.? //
  lengthName~ accumulatorName~ == badCore.? //
  lengthOp~ expected# listOperation.
  coreToken. last~ tilde~ == badCore.! // stem. argument~ lengthName~ == badCore.! //
  coreToken. intern. findWord. boundWord~ 0 == badCore.? //
  callArity~ listHelper~ == badCore.! //
  callInputs~ helperFrom# callResult~ helperTo#
  coreToken. iteratorStart~ keyword# 4 wordSize# tokenIs.
  matchedWord~ 1 == badCore.! //
  accumulatorRead. coreToken. escaped. last~ 41 == badCore.! //
  nextspan. start~ length~ == badCore.! //
  reductionStep. } reductionFrame$

{Lower the checked iterator to ordinary loop records. The same
 array reader, overflow checks and linker serve handwritten loops.
 The first element wins either extremum regardless of its sign.} //
{ commandTag~ tape l op~ commandBase~ - =~ rawOp# rawOp~ tape l } loopCommand$
{ storeTag~ tape l foldTotal~ tape l } storeTotal$
{ minimumTag~ tape l } selectMinimum$
{ maximumTag~ tape l } selectMaximum$
{ loadTag~ tape l foldItem~ tape l loadTag~ tape l foldTotal~ tape l
  reductionCommand~ commandBase~ + =~ comparisonOp#
  comparisonOp~ lessOp~ == selectMinimum.? //
  comparisonOp~ greaterOp~ == selectMaximum.? //
  foldIndex~ tape l storeTotal. } chooseExtremum$

{ loadTag~ tape l foldTotal~ tape l loadTag~ tape l foldItem~ tape l
  commandTag~ tape l reductionCommand~ tape l
  resultTag~ tape l 0 tape l storeTotal. } combineItem$
{The accumulator and item form the two inputs of a fold in
 that order. Only a filter needs a separate copy of the item
 to retain its original value while testing the predicate.} //
{ fresh. assigned~ foldLoop# fresh. assigned~ foldIndex#
  fresh. assigned~ foldLength# fresh. assigned~ foldTotal# fresh. assigned~ foldItem# } iteratorSlots$
{ beginTag~ tape l foldLoop~ tape l
  loadTag~ tape l foldIndex~ tape l loadTag~ tape l foldLength~ tape l
  equalOp~ op# loopCommand. iteratorExitTag~ tape l foldList~ tape l commentOp~ op# loopCommand.
  nameTag~ tape l foldList~ tape l loadTag~ tape l foldIndex~ tape l
  nameTag~ tape l foldItem~ tape l readOp~ op# loopCommand.
  tape iteratorBody #l } iteratorHead$
{Before a proof group, remember the exact body between the
 generated item read and increment. The emitter takes bounds
 back after replay. Cache the linked body and the version at entry.} //
{ tape :end #l
  foldLoop~ bounds l foldList~ bounds l
  foldIndex~ bounds l foldItem~ bounds l
  iteratorBody~ bounds l :end~ bounds l 0 0 bounds l } indexIterator$
{ lawStart~ 0 ge indexIterator.? //
  incrementTag~ tape l foldIndex~ tape l tailTag~ tape l foldLoop~ tape l
  endTag~ tape l 0 tape l } iteratorTail$
{ iteratorSlots. iteratorHead.
  updateLead~ openBrace~ == chooseExtremum.? //
  updateLead~ openBrace~ == combineItem.! //
  iteratorTail. } reductionLoop$
{ pendingArms~ 0 >> badFrame.? //
  lastRecord~ 0 << badFrame.? //
  kinds lastRecord~ listArgument [l] listArgument~ nameTag~ == badFrame.! //
  arguments lastRecord~ listNumber [l] listNumber~ foldList# unlinkValue. } takeList$
{ literalTag~ kind# 0 argument# saveRecord.
  storeTag~ kind# foldIndex~ argument# saveRecord. } resetIterator$
{ nameTag~ kind# foldList~ argument# saveRecord.
  nameTag~ kind# foldLength~ argument# saveRecord.
  commandTag~ kind# lengthOp~ commandBase~ - =~ argument# saveRecord. } measureList$
{ resetIterator. measureList.
  callTag~ kind# foldLoop~ argument# saveRecord. } runIterator$
{ literalTag~ kind# identityValue~ argument# saveRecord.
  storeTag~ kind# foldTotal~ argument# saveRecord. runIterator. } runReduction$
{ takeList. reductionFrame. reductionLoop.
  0 callArity# takeInputs. runReduction.
  finalOrdinalTag~ kind# foldLength~ argument# saveRecord.
  restoreLine. loadTag~ kind# foldTotal~ argument# } reduceList$


{A literal map or fold snapshots the active numeric line once.
 A callback sees just its item, or the running result and the next
 item. Each invocation gets a new quotation scope. The iterator
 stack shares the reader's frame buffer with nested choices.} //
{ chars gatherName #l 103 97 116 104 101 114 chars l
  chars spillName #l 115 112 105 108 108 chars l
  chars mapName #l 109 97 112 chars l
  chars foldName #l 102 111 108 100 chars l
  chars filterName #l 102 105 108 116 101 114 chars l
  chars sumName #l 115 117 109 chars l
  chars productName #l 112 114 111 100 117 99 116 chars l
  chars countName #l 99 111 117 110 116 chars l
  1 mapping# 2 folding# 3 filtering#
  1 printing# 2 summing# 3 multiplying# 4 counting#
  0 iterationTop# 0 iterating# 0 protectedLine# 0 protectedSpill# } lineNames$
{ chars right #l intern. argument~ indexes l } hideScratch$
{The library drains the line into a queue. Its temporary names
 must never appear to retain earlier values after that pass.} //
{ 1 protectedLine#
  chars left #l 95 108 118 chars l hideScratch.   {_lv} //
  chars left #l 95 113 chars l hideScratch.       {_q} //
  chars left #l 95 100 chars l hideScratch.       {_d} //
  chars left #l 95 118 chars l hideScratch.       {_v} //
  chars left #l 95 78 chars l hideScratch.        {_N} //
  chars left #l 95 99 chars l hideScratch.        {_c} //
  chars left #l 95 82 chars l hideScratch.        {_R} //
  chars left #l 95 97 chars l hideScratch.        {_a} //
  chars left #l 95 98 chars l hideScratch. } protectLine$  {_b} //
{ iterationTop~ frames l iterating~ frames l iterationDepth~ frames l
  callbackFrom~ frames l callbackTo~ frames l lineBase~ frames l
  lineLimit~ frames l itemAt~ frames l consumerMode~ frames l flagBase~ frames l
  frames iterationTop #l } saveIteration$
{ iterationTop~ 1 - =~ iterationTop# frames iterationTop~ oldFlagBase [l] oldFlagBase~ flagBase#
  iterationTop~ 1 - =~ iterationTop# frames iterationTop~ oldConsumer [l] oldConsumer~ consumerMode#
  iterationTop~ 1 - =~ iterationTop# frames iterationTop~ oldItemAt [l] oldItemAt~ itemAt#
  iterationTop~ 1 - =~ iterationTop# frames iterationTop~ oldLineLimit [l] oldLineLimit~ lineLimit#
  iterationTop~ 1 - =~ iterationTop# frames iterationTop~ oldLineBase [l] oldLineBase~ lineBase#
  iterationTop~ 1 - =~ iterationTop# frames iterationTop~ oldCallbackTo [l] oldCallbackTo~ callbackTo#
  iterationTop~ 1 - =~ iterationTop# frames iterationTop~ oldCallbackFrom [l] oldCallbackFrom~ callbackFrom#
  iterationTop~ 1 - =~ iterationTop# frames iterationTop~ oldIterationDepth [l] oldIterationDepth~ iterationDepth#
  iterationTop~ 1 - =~ iterationTop# frames iterationTop~ oldIteration [l] oldIteration~ iterating#
  iterationTop~ 1 - =~ iterationTop# frames iterationTop~ oldIterationTop [l] oldIterationTop~ iterationTop# } restoreIteration$
{ mapping~ iteratorKind# } mapBody$
{ folding~ iteratorKind# } foldBody$
{ filtering~ iteratorKind# } filterBody$
{ mapName~ keyword# 3 wordSize# lineWord. matchedWord~ 1 == mapBody.? //
  filterName~ keyword# 6 wordSize# lineWord. matchedWord~ 1 == filterBody.? //
  foldName~ keyword# 4 wordSize# lineWord. matchedWord~ 1 == foldBody.? // } iteratorWord$
{ printing~ lineConsumer# } printResult$
{ summing~ lineConsumer# } sumResult$
{ multiplying~ lineConsumer# } productResult$
{ counting~ lineConsumer# } countResult$
{ width~ 1 == printResult.? // } matchPrint$
{ 0 lineConsumer# cursor~ count~ == <-? //
  fetch. greaterByte~ first~ == matchPrint.? //
  sumName~ keyword# 3 wordSize# lineWord. matchedWord~ 1 == sumResult.? //
  productName~ keyword# 7 wordSize# lineWord. matchedWord~ 1 == productResult.? //
  countName~ keyword# 5 wordSize# lineWord. matchedWord~ 1 == countResult.? // } inspectConsumer$
{ loadTag~ kind# lineBase~ argument# saveRecord. } runningValue$
{ outputItem~ lineBase~ - =~ itemOffset#
  flagBase~ itemOffset~ + =~ argument# } itemFlag$
{ outputItem~ lineLimit~ == <-? //
  printItemTag~ kind# 0 argument# iterating~ filtering~ == itemFlag.? // saveRecord.
  loadTag~ kind# outputItem~ argument# saveRecord.
  outputItem; printItems.. } printItems$
{ startLineTag~ kind# 0 argument# saveRecord.
  lineBase~ outputItem# printItems. } printLine$
{ outputItem~ lineLimit~ == <-? //
  runningValue. loadTag~ kind# outputItem~ argument# saveRecord.
  commandTag~ kind# lineCommand~ argument# saveRecord.
  resultTag~ kind# 0 argument# saveRecord.
  storeTag~ kind# lineBase~ argument# saveRecord.
  outputItem; accumulateLine.. } accumulateLine$
{ multiplyOp~ commandBase~ - =~ lineCommand# 1 identityValue# } productLine$
{ literalTag~ kind# identityValue~ argument# saveRecord. } emptyValue$
{ addOp~ commandBase~ - =~ lineCommand# 0 identityValue#
  lineConsumer~ multiplying~ == productLine.? //
  lineBase~ lineLimit~ == emptyValue.? //
  lineBase~ lineLimit~ == <-? //
  lineBase~ 1 + =~ outputItem# accumulateLine. runningValue. } reduceLine$
{ literalTag~ kind# lineLimit~ lineBase~ - =~ argument# saveRecord. } countLine$
{ lineLimit~ lineBase~ == <-? //
  lineBase~ 1 + =~ lineLimit# } foldedLine$
{ prefixEnd~ savedPrefix# lineBase~ prefixSlot# lineLimit~ prefixEnd# restoreSlots.
  savedPrefix~ prefixEnd# } restoreItems$
{ pendingArms~ 0 >> restoreItems.? //
  pendingArms~ 0 >> <-? //
  lineBase~ prefixSlot# lineLimit~ prefixEnd# restoreSlots. } returnLine$
{ cursor; } skipConsumer$
{ 0 argument# } clearedCondition$
{ lineConsumer~ counting~ == sumResult.? // } countMatches$
{ lineBase~ lineLimit~ == keepOne.? // } emptyFold$
{ iterating~ folding~ == foldedLine.? //
  inspectConsumer. iterating~ filtering~ == countMatches.? //
  {Printing leaves a load at the end of the tape. Close it with
   the condition record before another word collects its inputs.} //
  lineConsumer~ printing~ == printLine.? //
  {The traversal ends on an empty queue. An empty fold exits
   on the initial depth test before entering the queue.} //
  0 argument# iterating~ folding~ == emptyFold.? //
  lineConsumer~ summing~ == clearedCondition.? //
  lineConsumer~ multiplying~ == clearedCondition.? //
  lineConditionTag~ kind# saveRecord. changesGuard.
  lineConsumer~ 0 == returnLine.? //
  lineConsumer~ summing~ == reduceLine.? //
  lineConsumer~ multiplying~ == reduceLine.? //
  lineConsumer~ counting~ == countLine.? //
  lineConsumer~ 0 >> skipConsumer.? //
  0 iterating# iterationTop~ 0 >> restoreIteration.? // } finishIteration$
{ 0 filterReady# iterating~ folding~ == runningValue.? //
  loadTag~ kind# itemAt~ argument# saveRecord.
  cursor~ 1 - =~ cursor# callbackFrom~ pos# callbackTo~ length# expandQuote. cursor; } callItem$
{ itemAt~ lineLimit~ << callItem.? //
  itemAt~ lineLimit~ << <-? //
  finishIteration. } nextItem$
{ lineBase~ argument# } storeRunning$
{ readLine. lineCells~ 2 == badFrame.! //
  0 pairAt# emitPair.
  storeTag~ kind# itemAt~ argument# iterating~ folding~ == storeRunning.? //
  saveRecord. } saveItem$
{Even an empty map or a singleton fold must resolve its callback.
 Compile one unreachable iteration with a fresh scratch item.
 The false edge preserves the caller's real result slots.} //
{ literalTag~ kind# 0 argument# saveRecord.
  storeTag~ kind# itemAt~ argument# saveRecord. } dummyItem$
{ fresh. assigned~ itemAt~ == badFrame.! //
  literalTag~ kind# 0 argument# saveRecord. 1 argument# saveRecord.
  commandTag~ kind# equalOp~ commandBase~ - =~ argument# saveRecord.
  branchTag~ kind# itemAt~ argument# saveRecord.
  dummyItem. callItem. } checkSkipped$
{ dummyItem. alternativeTag~ kind# itemAt~ argument# saveRecord.
  dummyItem. joinTag~ kind# itemAt~ argument# saveRecord.
  finishIteration. } finishSkipped$
{ filterReady~ 1 == badFrame.! // } requirePredicate$
{ itemAt; nextItem. } continueIteration$
{ 1 skippedItem# } skipItemResult$
{ 0 skippedItem# itemAt~ lineLimit~ == skipItemResult.? //
  iterating~ filtering~ == requirePredicate.? //
  iterating~ filtering~ == saveItem.! //
  itemAt~ lineLimit~ == finishSkipped.? //
  skippedItem~ 1 == <-? //
  continueIteration. } resumeIteration$
{ itemAt; } advanceItem$
{ itemAt~ lineLimit~ << advanceItem.? // } initialValue$
{ flagCursor~ lineLimit~ == <-? //
  fresh. flagCursor; reserveFlags.. } reserveFlags$
{ inspectConsumer. lineConsumer~ consumerMode# consumerMode~ 0 == badFrame.? //
  nextSlot~ flagBase# lineBase~ flagCursor#
  consumerMode~ printing~ == reserveFlags.? // } filterOutput$
{ protectedLine~ 0 == protectLine.? //
  iterating~ 0 >> saveIteration.? //
  iteratorKind~ iterating# expansionDepth~ iterationDepth#
  singleFrom~ callbackFrom# singleTo~ callbackTo#
  0 callArity# takeInputs.
  savedStart~ lineBase# nextSlot~ lineLimit# lineBase~ itemAt#
  iterating~ folding~ == initialValue.? //
  0 consumerMode# 0 flagBase# cursor;
  iterating~ filtering~ == filterOutput.? //
  itemAt~ lineLimit~ == checkSkipped.? //
  itemAt~ lineLimit~ << callItem.? // } beginIteration$
{ 0 iteratorKind# installedLine~ 0 == <-? //
  first~ openBrace~ == <-! //
  cursor~ 1 + =~ operatorAt# operatorAt~ count~ >>= <-? //
  quoteRange. cursor; fetch. iteratorWord.
  iteratorKind~ 0 >> beginIteration.? //
  iteratorKind~ 0 >> <-? //
  cursor~ 1 - =~ cursor# fetch. } tryIteration$
{A spill supplies a runtime-sized line. Capture its length once.
 A framed callback may change the original list. In that case
 copy all input cells before invoking any callback. The output
 of each pass is complete before the next pass can observe it.} //
{ 1 protectedSpill#
  chars left #l 95 103 107 chars l hideScratch.   {_gk} //
  chars left #l 95 107 chars l hideScratch.       {_k} //
  chars left #l 95 105 chars l hideScratch.       {_i} //
  chars left #l 95 120 chars l hideScratch.       {_x} //
  chars left #l 95 115 110 chars l hideScratch.   {_sn} //
  chars left #l 95 115 105 chars l hideScratch. } protectSpill$  {_si} //
{ nameTag~ kind# clearTarget~ argument# saveRecord.
  commandTag~ kind# clearOp~ commandBase~ - =~ argument# saveRecord. } emptyList$
{ scanRecord~ 0 << <-? //
  kinds scanRecord~ inspectedKind [l]
  inspectedKind~ callTag~ == <-? //
  bodies scanRecord~ earlierRecord [l] earlierRecord~ scanRecord# scanCalls.. } scanCalls$
{ iteratorSlots. iteratorHead.
  loadTag~ tape l foldItem~ tape l nameTag~ tape l copyList~ tape l
  appendOp~ op# loopCommand. iteratorTail.
  runIterator. copyList~ foldList# } appendSpill$
{ copyList~ clearTarget# emptyList. } clearCopy$
{ fresh. assigned~ copyList# clearCopy. appendSpill. } copySpill$
{ 0 argument# lineConditionTag~ kind# saveRecord. changesGuard. } finishSpill$
{ printItemTag~ tape l 0 tape l } ordinaryItem$
{ scaledItemTag~ tape l laneScale~ tape l } fractionalItem$
{ iteratorSlots. iteratorHead.
  laneScale~ 0 lt ordinaryItem.? //
  laneScale~ 0 ge fractionalItem.? //
  loadTag~ tape l foldItem~ tape l
  iteratorTail. startLineTag~ kind# joinedList~ argument# saveRecord.
  runIterator. } printListItems$
{ 0 joinedList# printListItems. finishSpill. } printSpill$
{Gather replaces a list only after reading the whole line. A spill
 gathered into its own source already has the desired contents.} //
{ pairAt~ 0 == <-? //
  pairAt~ 2 - =~ pairAt# emitPair.
  nameTag~ kind# copyList~ argument# saveRecord.
  commandTag~ kind# appendOp~ commandBase~ - =~ argument# saveRecord.
  appendPrefix.. } appendPrefix$
{ clearCopy. lineCells~ pairAt# appendPrefix. } gatherPrefix$
{ fresh. assigned~ copyList# gatherPrefix. appendSpill. } prependLine$
{ takeList. foldList~ copyList# readLine. gatherPrefix.
  finishSpill. cursor; } gatherLine$
{ cursor~ count~ == badFrame.? //
  fetch. 0 explicitLocal# 0 kind# classify.
  kind~ nameTag~ == badFrame.! //
  explicitLocal~ 0 == badFrame.! //
  findWord. boundWord~ 0 == badFrame.! //
  argument~ copyList# cursor; cursor~ count~ == badFrame.? //
  fetch. gatherName~ keyword# 6 wordSize# lineWord.
  matchedWord~ 1 == badFrame.! // } gatherTarget$
{ gatherTarget. copyList~ foldList~ == clearCopy.! //
  copyList~ foldList~ == appendSpill.! //
  finishSpill. cursor; } gatherSpill$
{ fresh. assigned~ foldLength# measureList. finishSpill.
  loadTag~ kind# foldLength~ argument# saveRecord. } countSpill$
{ 1 identityValue# multiplyOp~ commandBase~ - =~ reductionCommand# } productSpill$
{ 0 identityValue# addOp~ commandBase~ - =~ reductionCommand#
  lineConsumer~ multiplying~ == productSpill.? // } selectReduction$
{ selectReduction. 0 updateLead# reductionLoop. runReduction. finishSpill.
  loadTag~ kind# foldTotal~ argument# saveRecord. } sumSpill$
{A fold takes its first value from the list. Only the other
 items enter the quotation. No value is printed on an empty list.} //
{ loadTag~ kind# foldIndex~ argument# saveRecord.
  literalTag~ kind# 0 argument# saveRecord.
  commandTag~ kind# equalOp~ commandBase~ - =~ argument# saveRecord.
  branchTag~ kind# foldTotal~ argument# saveRecord.
  loadTag~ kind# itemAt~ argument# saveRecord.
  storeTag~ kind# foldTotal~ argument# saveRecord.
  alternativeTag~ kind# foldTotal~ argument# saveRecord. } firstSpill$
{ fresh. assigned~ itemAt#
  loadTag~ kind# foldItem~ argument# saveRecord.
  storeTag~ kind# itemAt~ argument# saveRecord. } copyItem$
{ cursor~ count~ == badFrame.? //
  fetch. quoteRange. cursor; cursor~ count~ == badFrame.? //
  fetch. 0 iteratorKind# iteratorWord. iteratorKind~ 0 == badFrame.? //
  cursor; singleFrom~ callbackFrom# singleTo~ callbackTo#
  inspectConsumer. lineConsumer~ spillConsumer#
  1 spilling# iteratorKind~ iterating# 0 iterationDepth#
  recordCount~ callerCount# lastRecord~ callerRecord#
  0 recordCount# -1 lastRecord#
  iteratorSlots. foldItem~ itemAt#
  iterating~ filtering~ == copyItem.? //
  -1 simpleTest# -1 passBoundary# 0 deferredFilter# 0 stableMap#
  recordCount~ 3 + =~ simpleTestSize#
  fresh. assigned~ collected# itemAt~ lineBase# 0 consumerMode# 0 flagBase#
  itemAt~ 1 + =~ lineLimit#
  iterating~ folding~ == <-! //
  seedSlot~ 0 == firstSpill.? //
  foldTotal~ lineBase# } spillBody$
{A frame can lend its current list to its caller. The caller
 consumes it immediately. A callback that can enter a second
 frame still takes the usual snapshot before visiting any item.} //
{ arity~ 0 == badFrame.? //
  resultCount~ 0 == badFrame.! // } requireLineExit$
{ nonemptyLine~ resultCount# } guaranteedLine$
{ requireLineExit. foldList~ resultSlot# variableLine~ resultCount#
  prefixCells~ 0 >> guaranteedLine.? //
  finishSpill. } returnSpill$
{ cursor~ count~ == returnSpill.? //
  cursor~ count~ == <-? //
  first~ followingLead#
  followingLead~ openBrace~ == gatherSpill.! //
  followingLead~ openBrace~ == <-! //
  spillBody. callItem. } continueSpill$
{ inspectConsumer. lineConsumer~ spillAction#
  spillAction~ 0 == continueSpill.? //
  spillAction~ 0 == <-? //
  lineConsumer~ printing~ == printSpill.? //
  lineConsumer~ summing~ == sumSpill.? //
  lineConsumer~ multiplying~ == sumSpill.? //
  lineConsumer~ counting~ == countSpill.? //
  cursor; } consumeSpill$
{An immediate fold can start from one saved numeric argument.
 Earlier maps and filters still see a prefix as part of their input.} //
{ cursor~ 1 + =~ :operatorAt# :operatorAt~ count~ >>= <-? //
  fetch. first~ openBrace~ == <-! //
  cursor; fetch. cursor~ 1 - =~ cursor#
  foldName~ keyword# 4 wordSize# lineWord. matchedWord~ 0 == <-? //
  0 pairAt# emitPair. fresh. assigned~ seedSlot#
  storeTag~ kind# seedSlot~ argument# saveRecord. } saveSeed$
{ readLine. lineCells~ prefixCells# 0 seedSlot#
  prefixCells~ 0 == <-? //
  prefixCells~ 2 == saveSeed.? //
  seedSlot~ 0 == prependLine.? // } includePrefix$
{ takeList. cursor; includePrefix. consumeSpill. } beginSpill$
{ 0 foundSpill# installedLine~ 0 == <-? //
  spillName~ keyword# 5 wordSize# lineWord. matchedWord~ foundSpill#
  gatherName~ keyword# 6 wordSize# lineWord. matchedWord~ foundGather#
  foundSpill~ foundGather~ + =~ foundSpill#
  foundSpill~ 0 == <-? //
  protectedLine~ 0 == protectLine.? //
  protectedSpill~ 0 == protectSpill.? //
  foundGather~ 1 == gatherLine.? //
  foundGather~ 0 == beginSpill.? // } trySpill$
{ joinTag~ kind# foldTotal~ argument# saveRecord. } joinFold$
{A numeric assignment on an empty line stores zero. A product
 starts at one. For any nonempty fold the first item replaces
 this initial value before the callback can read it.} //
{ 1 identityValue# } emptyProduct$
{ loadTag~ kind# seedSlot~ argument# saveRecord.
  storeTag~ kind# foldTotal~ argument# saveRecord. runIterator.
  {The seed contributes one value even when the list was empty.
   Consumers only need the presence flag after the loop.} //
  fresh. assigned~ seedPresence# keepOne. saveRecord.
  storeTag~ kind# seedPresence~ argument# saveRecord. } seededFold$
{ seedSlot~ 0 >> seededFold.? //
  seedSlot~ 0 >> <-? //
  inspectConsumer. 0 identityValue#
  lineConsumer~ multiplying~ == emptyProduct.? //
  runReduction. } runFold$
{ printItemTag~ kind# foldLength~ argument# saveRecord.
  loadTag~ kind# foldTotal~ argument# saveRecord. } printOptional$
{ startLineTag~ kind# 0 argument# saveRecord. printOptional. } printFold$
{ literalTag~ kind# 0 argument#
  lineConsumer~ multiplying~ == keepOne.? //
  saveRecord. storeTag~ kind# foldTotal~ argument# saveRecord. } absentFold$
{ loadTag~ kind# foldTotal~ argument#
  lineConsumer~ counting~ == keepOne.? //
  saveRecord. storeTag~ kind# foldTotal~ argument# saveRecord. } presentFold$
{ loadTag~ kind# foldLength~ argument# saveRecord.
  literalTag~ kind# 0 argument# saveRecord.
  commandTag~ kind# equalOp~ commandBase~ - =~ argument# saveRecord.
  branchTag~ kind# selectedSlot~ argument# saveRecord. } testAbsence$
{ foldTotal~ selectedSlot# testAbsence.
  absentFold. alternativeTag~ kind# foldTotal~ argument# saveRecord.
  presentFold. joinFold. } selectFold$
{Keep the length and total together in the signature. A zero
 total alone cannot distinguish an empty line from a sum of zero.} //
{A scalar early return already owns its value slot. On fallthrough
 copy the optional result into it. The length must be private to
 this frame even when forwarding another frame's result.} //
{ loadTag~ kind# foldLength~ argument# saveRecord.
  fresh. assigned~ foldLength#
  storeTag~ kind# foldLength~ argument# saveRecord.
  0 resultCount# } copyPresence$
{ resultCount~ 1 eq badFrame.! //
  loadTag~ kind# foldTotal~ argument# saveRecord.
  storeTag~ kind# resultSlot~ argument# saveRecord.
  resultSlot~ foldTotal# copyPresence. } mergeScalarExit$
{ resultCount~ 0 >> mergeScalarExit.? //
  requireLineExit. limits resultSlot #l
  foldLength~ limits l foldTotal~ limits l optionalValue~ resultCount# } returnOptional$
{ prefixCells~ 0 == returnOptional.? // } finalFold$
{ prefixCells~ 0 >> <-? //
  cursor~ count~ == badFrame.? //
  last~ pound~ == badFrame.! // } requireFoldValue$
{ cursor~ count~ == finalFold.? //
  resultCount~ optionalValue~ == <-? //
  inspectConsumer.
  lineConsumer~ 0 == requireFoldValue.? //
  lineConsumer~ printing~ == printFold.? //
  lineConsumer~ counting~ == selectFold.? //
  foldLength~ argument#
  lineConsumer~ summing~ == clearedCondition.? //
  lineConsumer~ multiplying~ == clearedCondition.? //
  lineConditionTag~ kind# saveRecord. changesGuard.
  lineConsumer~ 0 >> skipConsumer.? //
  lineConsumer~ printing~ == <-? //
  loadTag~ kind# foldTotal~ argument# saveRecord. } returnFold$
{ 1 prefixCells# } rememberPrefix$
{ callResult~ foldList# includePrefix.
  callCount~ nonemptyLine~ == rememberPrefix.? //
  consumeSpill. } resumeList$
{The caller's prefix is already a contiguous run of snapshots
 made by takeInputs. Reduce it in source order before combining
 the optional last item. An absent item contributes the identity.} //
{ 0 flagBase# 0 iterating# printLine. printOptional.
  foldLength~ argument# lineConditionTag~ kind# saveRecord. changesGuard. } printWithPrefix$
{ selectFold. finishSpill.
  lineConsumer~ counting~ == countLine.? //
  lineConsumer~ counting~ == reduceLine.! //
  loadTag~ kind# foldTotal~ argument# saveRecord.
  lineConsumer~ counting~ == sumResult.? //
  selectReduction. commandTag~ kind# reductionCommand~ argument# saveRecord.
  resultTag~ kind# 0 argument# saveRecord.
  storeTag~ kind# lineBase~ argument# saveRecord. runningValue. } reduceWithPrefix$
{ loadTag~ kind# sourceSlot~ argument# saveRecord.
  storeTag~ kind# selectedSlot~ argument# saveRecord. } assignSelected$
{ testAbsence. whenAbsent~ sourceSlot# assignSelected.
  alternativeTag~ kind# selectedSlot~ argument# saveRecord.
  whenPresent~ sourceSlot# assignSelected.
  joinTag~ kind# selectedSlot~ argument# saveRecord. } selectByPresence$
{The caller's values are already saved. Clear even an aliased
 destination now, then append only the values actually present.} //
{ itemAt~ lineLimit~ == <-? //
  collectItem. itemAt; gatherSaved.. } gatherSaved$
{ gatherTarget. clearCopy. copyList~ collected#
  lineBase~ itemAt# gatherSaved.
  foldLength~ selectedSlot# testAbsence.
  alternativeTag~ kind# selectedSlot~ argument# saveRecord.
  foldTotal~ itemAt# collectItem.
  joinTag~ kind# selectedSlot~ argument# saveRecord.
  finishSpill. cursor; } gatherOptional$
{ 0 gathersResult# lineConsumer~ 0 >> <-? //
  cursor~ 1 + =~ :next# :next~ count~ >>= <-? //
  cursor; fetch. gatherName~ keyword# 6 wordSize# lineWord.
  matchedWord~ gathersResult# cursor~ 1 - =~ cursor# fetch. } inspectGather$

{An absent fold takes every argument from the prefix. A present
 fold is the rightmost argument and shifts the others one slot.
 Both paths call the frame once. The shortest line must suffice.} //
{ inputsLeft~ 0 == <-? //
  prefixInput~ 1 - =~ prefixInput#
  prefixInput~ whenAbsent# selectByPresence.
  prefixInput~ whenPresent# selectedSlot;
  inputsLeft~ 1 - =~ inputsLeft# selectInputs.. } selectInputs$
{The two possible lines differ by one value. For results a b c,
 absence yields a b c and presence yields the last saved prefix
 value followed by a b c. Keep the final c as the optional tail.
 Reuse consumed slots before growing the contiguous prefix.} //
{ whenAbsent~ resultsEnd~ == <-? //
  selectedSlot~ nextSlot~ == fresh.? //
  selectByPresence. whenAbsent~ whenPresent#
  selectedSlot; whenAbsent; selectResults.. } selectResults$
{ callResult~ callCount~ + =~ resultsEnd#
  callResult~ whenAbsent# prefixInput~ whenPresent#
  prefixInput~ selectedSlot# selectResults.
  selectedSlot~ lineLimit# whenPresent~ foldTotal# } receiveResults$
{The prefix is a fixed interval of saved values. Its length
 is known even when the last value is absent. Record that
 interval beside the optional result for the enclosing caller.} //
{On fallthrough copy the snapshots into the contiguous slots
 already reserved by the early exits. Never write the callee's
 presence flag when taking a short exit.} //
{ sourceSlot~ lineLimit~ eq <-? //
  assignSelected. sourceSlot; selectedSlot; copyPrefix.. } copyPrefix$
{ foldTotal~ sourceSlot# assignSelected.
  selectedSlot~ foldTotal# } copyTail$
{ lineLimit~ lineBase~ sub :width#
  resultCount~ :width~ sub earlyTail#
  earlyTail~ 0 lt badFrame.? //
  earlyTail~ 1 gt badFrame.? //
  lineBase~ sourceSlot# resultSlot~ selectedSlot# copyPrefix.
  resultSlot~ lineBase# selectedSlot~ lineLimit#
  earlyTail~ 1 eq copyTail.? //
  copyPresence. } mergeComposedExit$
{The fallthrough must agree with both observed widths. Copy
 the callee's snapshots before its next invocation can reuse them.} //
{ readExits. lineLimit~ lineBase~ sub exitWidth~ eq badFrame.! //
  lineBase~ sourceSlot# exitBase~ selectedSlot# copyPrefix.
  foldTotal~ sourceSlot# exitTail~ selectedSlot# assignSelected.
  foldLength~ sourceSlot# exitPresence~ selectedSlot# assignSelected.
  composedLine~ resultCount# } joinMixedExits$
{ resultCount~ mixedExits~ eq joinMixedExits.? //
  resultCount~ composedLine~ eq <-? //
  -1 earlyTail# resultCount~ 0 gt mergeComposedExit.? //
  requireLineExit. limits resultSlot #l
  foldLength~ limits l foldTotal~ limits l
  lineBase~ limits l lineLimit~ limits l earlyTail~ limits l
  composedLine~ resultCount# } returnComposed$
{ lineConsumer~ 0 >> <-? //
  cursor~ count~ == returnComposed.? //
  cursor~ count~ == <-? //
  inspectGather. gathersResult~ 1 == <-? //
  0 explicitLocal# 0 kind# classify.
  kind~ nameTag~ == badFrame.! //
  explicitLocal~ 0 == badFrame.! //
  findWord. boundWord~ 0 == badFrame.? //
  completedScript~ 0 == badFrame.? //
  callArity~ 1 << badFrame.? //
  lineLimit~ lineBase~ - =~ :available#
  callArity~ :available~ >> badFrame.? //
  callCount~ 1 << badFrame.? //
  keepsCondition~ 1 == badFrame.! //
  lineLimit~ prefixInput# foldTotal~ whenPresent#
  callInputs~ selectedSlot# callArity~ inputsLeft# selectInputs.
  callTag~ kind# completedScript~ argument# saveRecord.
  receiveResults. cursor; inspectConsumer. consumeTop.. } consumeTop$
{ consumeTop.
  resultCount~ composedLine~ == <-? //
  gathersResult~ 1 == gatherOptional.? //
  gathersResult~ 1 == <-? //
  lineConsumer~ printing~ == printWithPrefix.? //
  lineConsumer~ printing~ == reduceWithPrefix.! //
  cursor; } consumeWithPrefix$

{Snapshot the returned prefix alongside the caller's own saved
 values before any later call can reuse the callee's slots.} //
{ returnedAt~ returnedEnd~ == <-? //
  loadTag~ kind# returnedAt~ argument# saveRecord.
  fresh. storeTag~ kind# assigned~ argument# saveRecord.
  returnedAt; copyReturned.. } copyReturned$
{ callResult~ 2 + =~ :field# limits :field~ :from [l]
  :field; limits :field~ :to [l]
  :from~ returnedAt# :to~ returnedEnd# copyReturned.
  nextSlot~ lineLimit# } includeReturned$
{ readLine.
  limits callResult~ :lengthSlot [l]
  callResult~ 1 + =~ :totalAt# limits :totalAt~ :totalSlot [l]
  :lengthSlot~ foldLength# :totalSlot~ foldTotal# 0 prefixCells#
  savedStart~ lineBase# nextSlot~ lineLimit#
  receivedShape~ composedLine~ == includeReturned.? //
  inspectConsumer. inspectGather.
  gathersResult~ 1 == gatherOptional.? //
  gathersResult~ 1 == <-? //
  lineLimit~ lineBase~ >> consumeWithPrefix.? //
  lineLimit~ lineBase~ >> <-? //
  lineConsumer~ multiplying~ == selectFold.? //
  returnFold. } resumeOptional$
{ 1 receivingLine# cursor;
  callCount~ receivedShape#
  receivedShape~ optionalValue~ <<= resumeOptional.? //
  receivedShape~ optionalValue~ >> resumeList.? // } resumeLine$
{ collected~ clearTarget# emptyList. } clearCollected$
{ 0 prefixCells# } uncertainLength$
{ completedPass~ filtering~ == uncertainLength.? //
  collected~ foldList# consumeSpill. } nextSpill$
{A combined sum or product consumes a lookup directly. Keeping
 the item and the result in their original slots leaves room
 for both the duplicate and the product in a square calculation.} //
{ fileBytes 1 mappedSlot [l] mappedSlot~ itemAt# } useMappedSlot$
{ fresh. assigned~ itemAt# 0 pairAt# emitPair.
  storeTag~ kind# itemAt~ argument# saveRecord. } storeMapped$
{ literalTag~ resultForm# } forceStore$
{ readLine. lineCells~ 2 == badFrame.! //
  tryReduction.
  fileBytes 0 mappedKind [l] mappedKind~ resultForm#
  consumerMode~ counting~ == forceStore.? //
  resultForm~ loadTag~ == useMappedSlot.? //
  resultForm~ loadTag~ == storeMapped.! //
  consumerMode~ 0 == collectItem.? // } finishMap$
{ clearCollected. runIterator. } runCollected$
{ consumerMode~ lineConsumer# selectReduction. runReduction. } runCombined$
{ consumerMode~ 0 == runCollected.? //
  consumerMode~ 0 >> runCombined.? // } runTransform$
{ loadTag~ kind# foldTotal~ argument# saveRecord.
  loadTag~ kind# itemAt~ argument#
  iterating~ mapping~ == keepOne.? //
  saveRecord. commandTag~ kind# addOp~ commandBase~ - =~ argument# saveRecord.
  resultTag~ kind# 0 argument# saveRecord.
  storeTag~ kind# foldTotal~ argument# saveRecord. } countOutput$
{ itemAt~ foldItem# combineItem. } reduceOutput$
{ finishSpill. loadTag~ kind# foldTotal~ argument# saveRecord. cursor; } returnCombined$
{ seedSlot~ 0 == joinFold.? // } finishFoldBody$
{ seedPresence~ foldLength# } includeSeed$
{ seedSlot~ 0 >> includeSeed.? //
  returnFold. } completeFold$
{A direct numeric frame has a complete record chain. Its
 condition summary excludes branching, outputs and nested calls.
 Inspect its destinations too, including memory bindings.} //
{ 0 stableMap# } separatePasses$
{ savedValue~ thresholdSlot~ == separatePasses.? // } checkDestination$
{ savedKind~ storeTag~ == checkDestination.? //
  savedKind~ memoryTag~ == checkDestination.? // } checkWrite$
{ frameRecord~ 0 << <-? //
  kinds frameRecord~ savedKind [l] arguments frameRecord~ savedValue [l]
  checkWrite. stableMap~ 0 == <-? //
  bodies frameRecord~ :prior [l] :prior~ frameRecord# frameWrites.. } frameWrites$
{ savedValue~ argument# findScript.
  scriptFound~ 0 == separatePasses.? //
  stableMap~ 0 == <-? //
  callArity~ 1 << separatePasses.? //
  keepsCondition~ 0 == separatePasses.? //
  stableMap~ 0 == <-? //
  declared~ 1 - =~ :body# limits :body~ :record [l]
  :record~ frameRecord# frameWrites. } checkMapCall$
{ checkEffect. conditionStable~ 0 == separatePasses.? //
  checkWrite. } checkMapStep$
{ mapRecord~ 0 << <-? //
  mapRecord~ firstMapRecord#
  kinds mapRecord~ savedKind [l] arguments mapRecord~ savedValue [l]
  savedKind~ :step# :step~ callTag~ == checkMapCall.? //
  :step~ callTag~ == checkMapStep.! //
  stableMap~ 0 == <-? //
  bodies mapRecord~ :prior [l] :prior~ mapRecord# mapWrites.. } mapWrites$

{The predicate reads the saved item, its threshold and nothing
 else. Read the iterator slot directly and unlink the initial
 copy. This leaves a register for a nonliteral threshold.} //
{ bodies simpleTest~ :rightOperand [l]
  bodies :rightOperand~ :leftOperand [l]
  -1 bodies :leftOperand~ l= foldItem~ arguments :leftOperand~ l=
  simpleTest~ lastRecord# 3 recordCount# foldItem~ itemAt# } reuseItem$
{A literal comparison is independent of any callback. For a
 binding, keep the original filter intact and lower the map
 once on a separate chain before deciding where to run it.} //
{ reuseItem. skipItemTag~ kind# foldIndex~ argument# saveRecord.
  lastRecord~ passBoundary# } guardMap$
{ 1 deferredFilter# lastRecord~ filterRecord# recordCount~ filterCount#
  collected~ filterList# fresh. assigned~ collected#
  -1 lastRecord# 0 recordCount# foldItem~ itemAt# } deferFilter$
{ passBoundary~ bodies firstMapRecord~ l=
  mapTail~ lastRecord# } connectMap$
{ lastRecord~ mapTail# recordCount~ :size# guardMap.
  mapTail~ 0 >>= connectMap.? //
  recordCount~ :size~ + =~ recordCount# } combinePasses$
{Emit the saved filter before the independent map. Only the
 loop label must change. Each pass resets the index and reads
 its own length. No callback is parsed a second time.} //
{ ⟨mapEnd mapSize mapList⟩private
  lastRecord~ mapEnd# recordCount~ mapSize# collected~ mapList#
  callerRecord~ lastRecord# callerCount~ recordCount#
  filterList~ collected# runCollected.
  lastRecord~ callerRecord# recordCount~ callerCount#
  iteratorHead. filterRecord~ lastRecord# filterCount~ recordCount#
  printOp~ commandBase~ - =~ printCommand#
  makeRoom. tape endCell #l copyRecords. iteratorTail.
  filterList~ foldList# fresh. assigned~ foldLoop#
  mapList~ collected# mapEnd~ lastRecord# mapSize~ recordCount# } materializeFilter$
{ 0 deferredFilter# 1 stableMap# 1 conditionStable#
  lastRecord~ mapRecord# mapWrites.
  stableMap~ 1 == combinePasses.? //
  stableMap~ 0 == materializeFilter.? // } placeFilter$

{A direct sum can skip every rejected item, including the
 initial run of misses. Its fresh total cannot alias the cutoff.} //
{ simpleTest~ 0 << <-? //
  consumerMode~ summing~ eq guardMap.? //
  consumerMode~ summing~ eq <-? //
  cursor~ 1 + =~ :next# :next~ count~ >>= <-? //
  fetch. first~ openBrace~ == <-! //
  quoteRange. cursor; fetch. mapName~ keyword# 3 wordSize# lineWord.
  cursor~ 1 - =~ cursor# matchedWord~ 0 == <-? //
  cursor~ 2 + =~ cursor#
  singleFrom~ callbackFrom# singleTo~ callbackTo#
  inspectConsumer. lineConsumer~ spillConsumer#
  thresholdSlot~ 0 >> deferFilter.? //
  thresholdSlot~ 0 << guardMap.? //
  0 prefixCells#
  mapping~ iterating# callItem. } mapMatches$
{ lastRecord~ scanRecord# scanCalls. } requireSnapshot$
{ iterating~ filtering~ == requirePredicate.? //
  iterating~ filtering~ == mapMatches.? //
  expansionDepth~ 0 >> <-? //
  iterating~ folding~ == saveItem.? //
  deferredFilter~ 1 == placeFilter.? //
  iterating~ mapping~ == finishMap.? //
  consumerMode~ counting~ == countOutput.? //
  iterating~ folding~ == finishFoldBody.? //
  -1 scanRecord# stableMap~ 0 == requireSnapshot.? //
  lastRecord~ callbackRecord# recordCount~ callbackCount#
  callerRecord~ lastRecord# callerCount~ recordCount#
  {The callback refers to these slots. A snapshot loop has its
   own index, item, length and entry point.} //
  foldLoop~ callbackLoop# foldLength~ callbackLength#
  foldItem~ incomingItem# foldIndex~ incomingIndex# foldTotal~ incomingTotal#
  scanRecord~ 0 >>= copySpill.? //
  callbackLoop~ foldLoop# callbackLength~ foldLength#
  incomingItem~ foldItem# incomingIndex~ foldIndex# incomingTotal~ foldTotal#
  iterating~ folding~ == runFold.? //
  iterating~ folding~ == runTransform.! //
  iteratorHead.
  {Write the callback between the standard list read and back
   edge. Keep the call itself on the surrounding record chain.} //
  lastRecord~ callerRecord# recordCount~ callerCount#
  callbackRecord~ lastRecord# callbackCount~ recordCount#
  printOp~ commandBase~ - =~ printCommand#
  makeRoom. tape endCell #l copyRecords.
  consumerMode~ summing~ == reduceOutput.? //
  consumerMode~ multiplying~ == reduceOutput.? //
  iteratorTail.
  callerRecord~ lastRecord# callerCount~ recordCount#
  iterating~ completedPass# 0 iterating# 0 spilling#
  consumerMode~ 0 >> returnCombined.? //
  consumerMode~ 0 >> <-? //
  completedPass~ folding~ == completeFold.? //
  completedPass~ folding~ == nextSpill.! // } resumeSpill$
{ spilling~ activeSpill#
  activeSpill~ 1 == resumeSpill.? //
  activeSpill~ 0 == resumeIteration.? // } outerItem$
{ iterationDepth~ itemDepth#
  itemDepth~ 0 >> resumeIteration.? //
  itemDepth~ 0 == outerItem.? // } resumeItem$
{ 1 itemReady# } readyItem$
{ 0 itemReady# iterating~ 0 == <-? //
  expansionDepth~ iterationDepth~ == readyItem.? // } checkIteration$

{ hasWords~ 0 == <-? //
  findWord. boundWord~ 0 == <-? //
  callArity~ compoundArity~ == expandWord.? //
  kind~ 0 == <-? //
  callArity~ listHelper~ == badCore.? //
  callArity~ listFrame~ == reduceList.? //
  kind~ loadTag~ == <-? //
  completedScript~ wordTarget# wordTarget~ 0 == coreCall.? //
  wordTarget~ 0 >> invokeWord.? // } callWord$
{ kind~ actionKind#
  actionKind~ nameTag~ == callWord.? //
  actionKind~ tailTag~ == directCall.? //
  actionKind~ passYesTag~ eq passGuard.? //
  actionKind~ passNoTag~ eq passGuard.? //
  actionKind~ callTag~ == directCall.? //
  actionKind~ yesTag~ == guardedScript.? //
  actionKind~ noTag~ == guardedScript.? // } checkAction$
