{ last~ dot~ == badImport.! // } requireLibrary$
{ kind~ nameTag~ eq <-! //
  argument~ walkName# distinctName. walkName~ walkInput~ eq badWalk.? // } protectTables$
{ last~ atSign~ eq <-! //
  storeTag~ kind# stem. applyBindings. memoryTag~ kind# saveRecord.
  1 handled# cursor; } memoryBinding$
{ first~ escape~ eq <-! //
  left; bounds. 1 wantCommand# find. code~ -1 lt badWalk.! //
  -2 code~ sub commandBase~ add readOp~ eq badWalk.! // } walkPrimitive$
{Only resolved procedure names may follow the count. Dotted
 repeats do not publish an ordinal. The counted form does.} //
{ fresh. assigned~ argumentCountSlot# } reserveCount$
{ argumentCountSlot~ 0 eq reserveCount.? // } needCount$
{ needCount. argumentCountSlot~ argument# loadTag~ kind# } argumentCount$
{ fresh. assigned~ ordinalSlot# } reserveOrdinal$
{ ordinalSlot~ 0 eq reserveOrdinal.? //
  ordinalSlot~ argument# loadTag~ kind# } ordinalReadValue$
{ takeList. foldList~ argument# requireScript.
  callArity~ 0 eq badFrame.! //
  readLine. lineCells~ 2 eq badFrame.! //
  0 pairAt# emitPair. countedTag~ kind# foldList~ argument# } countedCall$
{ argcMarker~ keyword# 5 wordSize# tokenIs.
  matchedWord~ 1 eq argumentCount.? //
  matchedWord~ 1 eq <-? //
  ordinalMarker~ keyword# 2 wordSize# tokenIs.
  matchedWord~ 1 eq ordinalReadValue.? // } builtinRead$
{ countMarker~ keyword# 3 wordSize# tokenIs.
  matchedWord~ 1 eq countedCall.? // } countCommand$
{ kind~ literalTag~ eq continueResult.? //
  kind~ loadTag~ eq continueResult.? //
  saveRecord. } expressionRecord$
{ last~ tilde~ eq builtinRead.? //
  first~ ampersand~ eq countCommand.? //
  kind~ 0 eq <-? //
  expressionRecord. cursor; 1 handled# } tryCount$
{A list fork maps each item through a chain of checked integer
 operations. Keep the intermediate in the iterator accumulator.
 The joined column replaces the destination only after its last
 read, including when both names refer to the same list.} //
{ {unsupported list fork} > 2 <-- } badFork$
{ chars forkOpen #l 226 159 170 chars l       {⟪} //
  chars forkClose #l 226 128 166 226 159 171 chars l  {…⟫} //
  chars forkJoin #l 226 168 157 chars l       {⨝} //
  chars copyMarker #l 108 99 111 112 121 chars l    {lcopy} //
  chars clearMarker #l 108 45 chars l               {l-} //
  chars joinMarker #l 108 47 chars l                {l/} //
  chars intoWord #l 105 110 116 111 chars l } forkWords$
{ classify. kind~ nameTag~ eq badFork.! //
  explicitLocal~ 0 eq badFork.! //
  findWord. boundWord~ 0 eq badFork.! // } forkList$
{ width~ 10 lt badFork.? //
  right~ 6 sub wordFrom# right~ wordTo# forkClose~ keyword# 6 wordSize# keywordMatch.
  matchedWord~ 1 eq badFork.! //
  left~ 3 add left# right~ 6 sub right# bounds. forkList.
  argument~ foldList# readLine. lineCells~ 0 eq badFork.! // } forkSource$
{ loadTag~ tape l laneValue~ tape l } loadLane$
{ last~ tilde~ eq builtinRead.? //
  kind~ 0 eq classify.? //
  kind~ literalTag~ eq <-? //
  kind~ loadTag~ eq badFork.! //
  explicitLocal~ 0 eq badFork.! //
  applyBindings. } laneOperand$

{A lane owns its captured numbers and replacements. Capture the
 current result before evaluating a later guard. Reusing a name
 creates a fresh slot so earlier references retain their value.} //
{ laneValue~ 0 gt badChoice.! //
  stem. explicitLocal~ 0 eq badChoice.! //
  argument~ extras l bindingEnd~ :inside# laneBase~ bindingEnd# resolve.
  :inside~ bindingEnd#
  assigned~ 0 gt {assigned~} {argument~} if :outer#
  newLocal. assigned~ choiceTarget#
  captureTag~ tape l :outer~ tape l
  laneValue~ choiceSource# choiceLoad. choiceStore. 0 laneValue# } captureLane$
{ templateInput~ argument# resolve. assigned~ 0 gt badChoice.! //
  laneValue~ 0 eq badChoice.! //
  assigned~ formulaInput# } capturedInput$
{ laneValue~ 0 gt badChoice.! //
  laneValue~ formulaInput# } stackedInput$
{ templateInput~ 0 lt badChoice.? //
  templateInput~ 0 eq stackedInput.? //
  templateInput~ 0 gt capturedInput.? //
  formula. } laneFormula$
{ entryAt~ 0 lt badChoice.? //
  readTemplate. fresh. assigned~ choiceTarget# laneFormula.
  choiceTarget~ laneValue# } laneCall$
{ choiceClass. kind~ callTag~ eq {1} {0} if :call#
  kind~ tailTag~ eq {1} {0} if :tail#
  :call~ :tail~ add 1 eq badChoice.! //
  laneValue~ 0 gt singleInput.? //
  argument~ lookupName# findTemplate. laneCall. } namedLaneCall$
{ -1 chosenBody~ sub entryAt# entryAt~ 0 lt badChoice.? //
  readTemplate. laneFormula. } runChosenBody$
{ decisionSlot~ 0 eq <-? //
  originalOp~ :older# testChoice. guardedOp~ chosenBody# runChosenBody. otherChoice.
  scriptDepth; :older~ entryAt# readValue. pickedArms.. } pickedArms$
{ singleFrom~ left# singleTo~ right# bounds. readKey.
  templateKey~ lookupName# requireValue. readValue.
  fresh. assigned~ choiceTarget# 0 scriptDepth# pickedArms.
  originalOp~ chosenBody# runChosenBody.
  scriptDepth~ closeChoice. choiceTarget~ laneValue# } pickedCall$

{ quoteRange. forkToken.
  last~ grave~ eq installLiteral.? //
  handled~ 1 eq <-? //
  width~ 1 eq badChoice.! //
  first~ tilde~ eq badChoice.! //
  pickedCall. } laneQuote$
{A quotient consumed by a comparison needs no runtime decimal.
 With at most six digits on either side and divisor 1..1000,
 distinct operands differ by at least 1e-9. Near the boundary
 the binary64 spacing is at most 2^-33. Equal rationals round
 alike. Scale the threshold once, leaving the dividend intact.} //
{ digitPos~ beginDigits~ sub cutPlaces#
  cutPlaces~ 1 lt badFrame.? // cutPlaces~ 6 gt badFrame.? //
  right~ :end# digitPos~ right# beginDigits~ digitPos#
  0 number# decimal. :end~ right# 0 number~ sub cutMagnitude# } readMagnitude$
{ cutPlaces~ 6 eq <-? //
  cutMagnitude~ 10 mul cutMagnitude# cutPlaces; padMillionths.. } padMillionths$
{ digitPos; digitPos~ beginDigits# digits.
  digitPos~ right~ eq badFrame.! //
  readMagnitude. padMillionths.
  cutMagnitude~ denominator~ mul :product#
  :product~ 1000000 mod cutResidue#
  {After removing the residue the multiplier is one modulo
   999999 and the quotient is strictly less than 1000.} //
  :product~ cutResidue~ sub 999999 mod :carry#
  cutBoundary~ :carry~ add cutBoundary# } fractionalPart$
{ chars digitPos~ :separator [l] :separator~ dot~ eq badFrame.! // fractionalPart. } decimalPoint$
{ 0 cutBoundary~ sub cutBoundary#
  cutResidue~ 0 eq <-? //
  cutBoundary~ dec cutBoundary# } negativeBoundary$
{ left~ digitPos# first~ minus~ eq skipSign.? //
  digitPos~ beginDigits# digits. readMagnitude.
  cutMagnitude~ denominator~ mul cutBoundary# 0 cutResidue#
  digitPos~ right~ lt decimalPoint.? //
  first~ minus~ eq negativeBoundary.? // } readBoundary$
{Nonintegral cuts lie strictly above their floor. Equality
 still evaluates the dividend, even for a guaranteed miss.} //
{ greatestInteger~ cutBoundary# greaterOp~ cutRelation# } impossibleMatch$
{ cutRelation~ equalOp~ eq impossibleMatch.? //
  cutRelation~ lessOp~ eq {atMostOp~} {cutRelation~} if cutRelation#
  cutRelation~ atLeastOp~ eq {greaterOp~} {cutRelation~} if cutRelation# } betweenIntegers$
{ choiceClass. kind~ commandTag~ eq badFrame.! //
  argument~ commandBase~ add cutRelation# cutRelation~ kind#
  selectComparison. inverse~ 0 eq badFrame.? // } readRelation$
{ forkToken. choiceClass. kind~ resultTag~ eq badFrame.! //
  forkToken. } quotientConsumer$
{ denominator~ 1 lt badFrame.? //
  denominator~ 1000 gt badFrame.? //
  readBoundary. forkToken. readRelation.
  cutResidue~ 0 gt betweenIntegers.? // } scaledRelation$
{Exact values share the integer carrier. A descriptor records
 (dividend * factor + bias) / denominator. Keep the denominator
 at most 32 and the absolute bias at most 32 million. Then
 each intermediate is exactly representable and the decimal
 output needs at most ten whole and five fractional digits.} //
{ candidateUnit~ denominator~ eq <-? //
  candidateUnit~ denominator~ gt badFrame.? //
  candidateUnit~ 2 mul candidateUnit# checkUnit.. } checkUnit$
{ denominator~ 32 gt badFrame.? //
  1 candidateUnit# checkUnit.
  scaleBias~ -32000000 lt badFrame.? //
  scaleBias~ 32000000 gt badFrame.? // } exactScale$
{ exactScale. limits scaleEntry #l
  denominator~ limits l scaleMultiple~ limits l scaleBias~ limits l } recordScale$
{ entryAt~ 2 add :at# limits :at~ :unit [l] :at;
  limits :at~ :multiple [l] :at; limits :at~ :bias [l]
  :unit~ denominator# :multiple~ scaleMultiple# :bias~ scaleBias# } restoreScale$
{ classify. kind~ storeTag~ eq badFrame.! // applyBindings.
  argument~ lookupName# scaleHead~ entryAt# findChoice.
  entryAt~ 0 ge badFrame.? //
  limits :head #l scaleHead~ limits l lookupName~ limits l
  :head~ scaleHead# recordScale.
  scaledStoreTag~ kind# lookupName~ argument# saveRecord. } bindScale$
{ realLists~ entryAt# findChoice. } findRealList$
{ argument~ lookupName# findRealList. entryAt~ 0 ge <-? //
  limits :head #l realLists~ limits l argument~ limits l :head~ realLists# } registerColumn$
{ forkToken. laneOperand. saveRecord.
  forkToken. choiceClass. kind~ commandTag~ eq badFrame.! //
  argument~ commandBase~ add writeOp~ eq badFrame.! //
  saveRecord. } columnIndex$
{ applyBindings. argument~ :list# registerColumn.
  forkToken. choiceClass.
  kind~ commandTag~ eq {1} {0} if :command#
  argument~ commandBase~ add appendOp~ eq {1} {0} if :append#
  :command~ :append~ mul :append#
  :append~ 0 eq {realWriteTag~} {realAppendTag~} if kind#
  :list~ argument# saveRecord.
  :append~ 1 eq <-? //
  cursor~ dec cursor# columnIndex. } writeColumn$
{ argument~ :column# recordScale. promoteTag~ kind# scaleEntry~ argument# saveRecord.
  :column~ argument# writeColumn. } promoteColumn$
{ choiceClass. kind~ nameTag~ eq {1} {0} if :list#
  :list~ 1 eq promoteColumn.? //
  :list~ 1 eq <-? //
  kind~ commandTag~ eq badFrame.! //
  argument~ commandBase~ add printOp~ eq badFrame.! //
  recordScale. scaledPrintTag~ kind# scaleEntry~ argument# saveRecord. } outputScale$
{ last~ pound~ eq {1} {0} if :store#
  :store~ 1 eq bindScale.? //
  :store~ 0 eq outputScale.? // } finishScale$
{Divide a signed boundary by a power of two, rounding down.
 Split it into signed high and unsigned low halves. After
 removing the low remainder, multiplying by 65536 / factor
 gives the low quotient modulo 65535. The product fits in a
 signed word because this path only handles factors of 2 or more.} //
{ unitProduct~ 65536 eq <-? //
  unitProduct~ 2 mul unitProduct# halfWeight~ 2 mul halfWeight#
  weighHalf.. } weighHalf$
{ upperHalf~ 65536 sub upperHalf# } signHalf$
{ scaleMultiple~ unitProduct# 1 halfWeight# weighHalf.
  cutBoundary~ value# splitWord. cutBoundary~ 0 lt signHalf.? //
  lowerHalf~ scaleMultiple~ mod :rest#
  :rest~ cutResidue~ add cutResidue#
  lowerHalf~ :rest~ sub halfWeight~ mul 65535 mod :low#
  upperHalf~ halfWeight~ mul :low~ add cutBoundary# } reduceCut$
{ cutBoundary~ scaleBias~ sub cutBoundary#
  scaleMultiple~ 1 gt reduceCut.? //
  cutResidue~ 0 gt betweenIntegers.? //
  literalTag~ kind# cutBoundary~ argument# saveRecord.
  commandTag~ kind# cutRelation~ commandBase~ sub argument# saveRecord. } testScale$
{ denominator~ 2 mul denominator# exactScale. } doubleUnit$
{ readBoundary. cutResidue~ 0 eq <-? //
  doubleUnit. scaleMultiple~ 2 mul scaleMultiple#
  scaleBias~ 2 mul scaleBias# alignFraction.. } alignFraction$
{ scaleBias~ cutBoundary~ add scaleBias# } addFraction$
{ scaleBias~ cutBoundary~ sub scaleBias# } subtractFraction$
{ alignFraction. cutRelation~ addOp~ eq addFraction.? //
  cutRelation~ subtractOp~ eq subtractFraction.? // } shiftFraction$
{ denominator~ :unit# 2 denominator# readBoundary.
  cutBoundary~ 1 eq badFrame.! // cutResidue~ 0 eq badFrame.! //
  :unit~ denominator# doubleUnit. } halveFraction$
{ exactScale. cursor~ dec cursor# fetch.
  cutRelation~ addOp~ eq {1} {0} if :plus#
  cutRelation~ subtractOp~ eq {1} {0} if :minus#
  cutRelation~ multiplyOp~ eq {1} {0} if :half#
  :plus~ :minus~ add :half~ add 1 eq badFrame.! //
  :half~ 1 eq halveFraction.? //
  :half~ 0 eq shiftFraction.? //
  exactScale. cursor; quotientConsumer. } adjustFraction$
{ first~ nine~ gt <-? //
  denominator~ 1 lt badFrame.? // denominator~ 1000 gt badFrame.? //
  readBoundary. forkToken. choiceClass. kind~ commandTag~ eq badFrame.! //
  argument~ commandBase~ add cutRelation# cutRelation~ kind#
  selectComparison. inverse~ 0 gt {1} {0} if scaleTest#
  scaleTest~ 1 eq <-? //
  adjustFraction. fractionTerms.. } fractionTerms$
{ 0 scaleTest# fractionTerms.
  scaleTest~ 1 eq testScale.? //
  scaleTest~ 0 eq finishScale.? //
  cursor; 1 handled# } scalarScale$
{ scaleHead~ 0 lt <-? //
  kind~ loadTag~ eq <-! //
  argument~ lookupName# scaleHead~ entryAt# findChoice. entryAt~ 0 lt <-? //
  restoreScale. scaledReadTag~ kind# saveRecord.
  forkToken. scalarScale. } useScale$
{Rounded expressions use the same operand chain as integer
 statements. A local is identified by its resolved slot, so a
 private binding can shadow a real without changing its type.} //
{ argument~ lookupName# realHead~ entryAt# findChoice. } findReal$
{ limits :head #l realHead~ limits l argument~ limits l :head~ realHead# } registerReal$
{ classify. kind~ storeTag~ eq badFrame.! // applyBindings.
  findReal. entryAt~ 0 lt registerReal.? //
  realStoreTag~ kind# saveRecord. } bindReal$
{ choiceClass. kind~ nameTag~ eq {1} {0} if :list#
  :list~ 1 eq writeColumn.? //
  :list~ 1 eq <-? //
  kind~ commandTag~ eq badFrame.! //
  argument~ commandBase~ add printOp~ eq badFrame.! //
  realPrintTag~ kind# 0 argument# saveRecord. } outputReal$

{ 1000000 cutResidue~ sub cutResidue# } complementFraction$
{ first~ minus~ eq complementFraction.? // } signedFraction$
{ 1 denominator# readBoundary.
  cutResidue~ 0 gt signedFraction.? //
  limits :at #l cutBoundary~ limits l cutResidue~ limits l
  realLiteralTag~ kind# :at~ argument# choiceRecord. } decimalRight$
{ classify. kind~ loadTag~ eq badFrame.! //
  applyBindings. findReal. entryAt~ 0 lt badFrame.? //
  realRightTag~ kind# choiceRecord. } namedRight$
{ width~ 1 eq badFrame.! //
  realOperand~ literalTag~ eq badFrame.! //
  cutBoundary~ 0 eq {1} {0} if :zero#
  cutResidue~ 0 eq {1} {0} if :zero~ add 2 eq badFrame.? //
  slash~ realOperator# } realDivision$
{ choiceClass. kind~ commandTag~ eq badFrame.! //
  argument~ commandBase~ add realOperator# realOperator~ kind# selectComparison. } realCommand$
{ realOperator~ addOp~ eq <-? //
  realOperator~ subtractOp~ eq <-? //
  realOperator~ multiplyOp~ eq <-? //
  realOperator~ slash~ eq badFrame.! // } realOperatorCheck$
{ last~ tilde~ eq {loadTag~} {literalTag~} if realOperand#
  realOperand~ literalTag~ eq decimalRight.? //
  realOperand~ loadTag~ eq namedRight.? //
  forkToken. 0 inverse# first~ slash~ eq {1} {0} if :division#
  :division~ 1 eq realDivision.? //
  :division~ 0 eq realCommand.? //
  inverse~ 0 gt <-? //
  realOperatorCheck. realMathTag~ kind# realOperator~ argument# choiceRecord.
  quotientConsumer. } realTerm$
{ inLane~ 1 eq badFork.? //
  realTestTag~ kind# realOperator~ argument# saveRecord. } testReal$
{ last~ pound~ eq {1} {0} if :store#
  :store~ 1 eq bindReal.? //
  :store~ 0 eq outputReal.? // } finishReal$
{ first~ nine~ le {1} {0} if :number#
  last~ tilde~ eq {1} {0} if :name#
  :number~ :name~ add 0 eq finishReal.? //
  :number~ :name~ add 0 eq <-? //
  realTerm. inverse~ 0 gt testReal.? //
  inverse~ 0 gt <-? //
  realTerms.. } realTerms$
{ realTerms. cursor; 1 handled# } realResult$
{ realHead~ 0 lt <-? //
  kind~ loadTag~ eq <-! //
  findReal. entryAt~ 0 lt <-? //
  realReadTag~ kind# saveRecord. forkToken. realResult. } useReal$
{A read writes memory only on a hit. Record the destination
 type here and leave the bounds check to the normal index path.} //
{ realLists~ 0 lt <-? //
  kind~ commandTag~ eq <-! //
  argument~ commandBase~ add readOp~ eq <-! //
  lastRecord~ 0 lt badFrame.? //
  bodies lastRecord~ :index [l] :index~ 0 lt badFrame.? //
  bodies :index~ :source [l] :source~ 0 lt badFrame.? //
  kinds :source~ :tag [l] :tag~ nameTag~ eq <-! //
  arguments :source~ :column [l] :column~ lookupName# findRealList.
  entryAt~ 0 lt <-? //
  argument~ :saved# arguments lastRecord~ :target [l]
  :target~ argument# findReal. entryAt~ 0 lt registerReal.? //
  :saved~ argument# } checkColumnRead$
{Only use a native sum for a verified addition frame with zero
 identity. Resolve the actual definition, including private names.} //
{ realLists~ 0 lt <-? //
  kind~ nameTag~ eq <-! //
  lastRecord~ 0 lt <-? //
  kinds lastRecord~ :prior [l] :prior~ nameTag~ eq <-! //
  arguments lastRecord~ :source [l] :source~ lookupName# findRealList.
  entryAt~ 0 lt <-? //
  findWord. boundWord~ 0 eq <-? //
  callArity~ listFrame~ eq <-! //
  takeList. reductionFrame. identityValue~ 0 eq badCore.! //
  updateLead~ openBrace~ eq badCore.? //
  reductionCommand~ commandBase~ add addOp~ eq badCore.! //
  readLine. lineCells~ 0 eq badFrame.! //
  realSumTag~ kind# foldList~ argument# saveRecord. forkToken. realResult. } useRealSum$
{ denominator~ 1 lt badFrame.? //
  realStartTag~ kind# denominator~ argument# choiceRecord. 0 kind# } realDividend$
{ realDividend. realResult. } roundedQuotient$
{ unitProbe~ denominator~ eq <-? //
  unitProbe~ denominator~ gt {1} {needsReal~} if needsReal#
  unitProbe~ 256 ge {1} {needsReal~} if needsReal#
  needsReal~ 1 eq <-? //
  unitProbe~ 2 mul unitProbe# inspectUnit.. } inspectUnit$
{ inverse~ 0 gt {0} {needsReal~} if needsReal# } clearForComparison$
{Keep the direct comparison proof and the exact grid. A
 non-dyadic term selects SSE2 before the first division.} //
{ denominator~ :saved# cursor~ :position#
  32 denominator# readBoundary. cutResidue~ 0 gt {1} {needsReal~} if needsReal#
  :saved~ denominator# forkToken.
  first~ slash~ eq {1} {0} if :divide#
  :divide~ 0 eq realCommand.? //
  :divide~ 1 eq {1} {needsReal~} if needsReal#
  :divide~ 0 eq clearForComparison.? //
  :position~ cursor# fetch. 0 kind# 0 explicitLocal# } inspectTerm$
{ 0 needsReal# 1 unitProbe# inspectUnit.
  first~ nine~ le inspectTerm.? // } choosePrecision$
{ choiceClass. kind~ nameTag~ eq roundedQuotient.? //
  handled~ 1 eq <-? //
  kind~ commandTag~ eq badFrame.! //
  argument~ commandBase~ add printOp~ eq badFrame.! //
  quotientTag~ kind# denominator~ argument# saveRecord.
  cursor; 1 handled# } printedQuotient$
{ 1 scaleMultiple# 0 scaleBias# quotientConsumer. } beginScale$
{ width~ 1 eq <-! //
  readLine. lineCells~ 4 eq badFrame.! //
  fileBytes 0 :tag [l] :tag~ literalTag~ eq badFrame.! //
  fileBytes 1 :base [l] :base~ denominator# 2 pairAt# emitPair.
  beginScale. choosePrecision.
  needsReal~ 1 eq roundedQuotient.? //
  handled~ 1 eq <-? //
  first~ nine~ gt {1} {0} if :lead#
  last~ pound~ eq {0} {1} if :plain# :plain~ :lead~ mul :print#
  :print~ 1 eq printedQuotient.? //
  :print~ 0 eq scalarScale.? // } quotientUse$

{ width~ 1 eq badFork.! //
  testRight~ literalTag~ eq badFork.! //
  thresholdValue~ denominator# quotientConsumer. scaledRelation.
  cutBoundary~ thresholdValue# } laneQuotient$
{A capture has already checked memory precedence. Its fresh
 slot stays fixed until the iterator advances, even when a
 later capture reuses the spelling. Only move a comparison
 against a literal. Other reads must still fail in source order.} //
{ captureAt~ laneBase~ eq <-? //
  captureAt~ dec :at# bindings :at~ :slot [l]
  :slot~ testedSlot~ eq <-? //
  captureAt~ 2 sub captureAt# findCapture.. } findCapture$
{ testLeft~ loadTag~ eq <-! //
  testRight~ literalTag~ eq <-! //
  bindingEnd~ captureAt# findCapture.
  captureAt~ laneBase~ eq <-? //
  limits :at #l testedSlot~ limits l thresholdValue~ limits l
  laneComparison~ limits l -1 :at~ sub directTest# } useCapture$
{ testLeft~ tape l testedSlot~ tape l
  testRight~ tape l thresholdValue~ tape l
  laneComparison~ op# loopCommand. } immediateTest$
{ laneOperand. kind~ testLeft# argument~ testedSlot#
  forkToken. laneOperand. kind~ testRight# argument~ thresholdValue#
  forkToken. first~ slash~ eq {1} {0} if :divided#
  :divided~ 1 eq laneQuotient.? //
  :divided~ 0 eq readRelation.? //
  cutRelation~ laneComparison#
  forkToken. choiceClass.
  kind~ yesTag~ eq {1} {0} if guardValue#
  kind~ noTag~ eq {1} {0} if :unless#
  guardValue~ :unless~ add 1 eq badChoice.! //
  argument~ lookupName# findTemplate. entryAt~ 0 lt badChoice.? //
  readTemplate. guardValue~ 1 eq useCapture.? //
  directTest~ 0 eq immediateTest.? //
  guardOption. 0 directTest# } laneGuard$

{ forkJoin~ keyword# 3 wordSize# tokenIs. matchedWord~ 1 eq <-? //
  realTerm. inverse~ 0 gt badFork.? //
  roundedTerms.. } roundedTerms$
{ loadLane. realDividend. roundedTerms.
  1 roundedLane# cursor~ dec cursor# } roundedColumn$
{Keep the exact grid for final prints. A reusable column stores
 the rounded result of each operation, in program order.} //
{ forkJoin~ keyword# 3 wordSize# tokenIs.
  matchedWord~ 1 eq <-? //
  cursor~ 3 add cursor# cursor~ count~ ge badFork.? //
  fetch. findLaneEnd.. } findLaneEnd$
{ 1 needsReal# owner~ 0 gt <-? //
  cursor~ :saved# findLaneEnd. cursor~ :join#
  :saved~ cursor# fetch. :join~ 8 add count~ eq <-! //
  choosePrecision. } columnPrecision$

{ width~ 1 eq badFork.! //
  laneRight~ literalTag~ eq badFork.! //
  laneConstant~ denominator# beginScale.
  columnPrecision. needsReal~ 1 eq roundedColumn.? //
  roundedLane~ 1 eq <-? //
  0 scaleTest# fractionTerms. scaleTest~ 0 eq badFork.! //
  forkJoin~ keyword# 3 wordSize# tokenIs. matchedWord~ 1 eq badFork.! //
  recordScale. scaleEntry~ laneScale# cursor~ dec cursor# } divideLane$
{ laneOperand. kind~ laneRight# argument~ laneConstant#
  forkToken. first~ slash~ eq {1} {0} if :quotient#
  :quotient~ 1 eq divideLane.? //
  :quotient~ 1 eq <-? //
  loadLane. laneRight~ tape l laneConstant~ tape l
  classify. kind~ commandTag~ eq badFork.! //
  argument~ commandBase~ add lawOp# arithmeticOperator.
  arithmeticOp~ 1 eq badFork.! //
  lawOp~ op# loopCommand.
  forkToken. classify. kind~ resultTag~ eq badFork.! //
  resultTag~ tape l 0 tape l storeTotal. foldTotal~ laneValue# } laneArithmetic$
{ first~ openBrace~ eq {1} {0} if :quoted#
  :quoted~ 1 eq laneQuote.? //
  :quoted~ 1 eq <-? //
  last~ :suffix#
  :suffix~ pound~ eq captureLane.? //
  :suffix~ pound~ eq <-? //
  :suffix~ dot~ eq namedLaneCall.? //
  :suffix~ dot~ eq <-? //
  laneValue~ 0 eq laneGuard.? //
  laneValue~ 0 gt laneArithmetic.? // } laneStep$
{ forkToken. 0 handled# forkJoin~ keyword# 3 wordSize# tokenIs.
  matchedWord~ 1 eq <-? //
  laneStep. laneSteps.. } laneSteps$
{ fresh. assigned~ copyList# } stageJoin$
{ copyList~ foldList# joinTarget~ copyList# clearCopy. appendSpill. } replaceSource$
{Only a final join can read a column of unscaled dividends.
 Every cell is written before the printing iterator starts.} //
{ owner~ 0 eq badFork.! //
  cursor~ 6 add count~ eq badFork.! //
  joinTarget~ scaledColumn# } terminalScale$
{ joinTarget~ foldList~ eq badFork.? //
  joinTarget~ argument# registerColumn.
  realAppendTag~ tape l joinTarget~ tape l } appendRealLane$
{ loadLane. nameTag~ tape l copyList~ tape l appendOp~ op# loopCommand. } appendIntegerLane$
{ forkToken. forkList. argument~ joinTarget#
  forkToken. intoWord~ keyword# 4 wordSize# tokenIs.
  matchedWord~ 1 eq badFork.! //
  laneScale~ 0 ge terminalScale.? //
  joinTarget~ copyList# joinTarget~ foldList~ eq stageJoin.? //
  roundedLane~ 1 eq appendRealLane.? //
  roundedLane~ 0 eq appendIntegerLane.? //
  iteratorTail. clearCopy. runIterator.
  joinTarget~ foldList~ eq replaceSource.? //
  cursor; 1 handled# } joinColumn$
{ width~ 3 lt <-? //
  left~ wordFrom# left~ 3 add wordTo# forkOpen~ keyword# 3 wordSize# keywordMatch.
  matchedWord~ 1 eq <-! //
  laneScale~ 0 ge badFork.? //
  forkSource. iteratorSlots. iteratorHead. foldItem~ laneValue#
  bindingEnd~ laneBase# valueHead~ :outerValues#
  0 roundedLane# 1 inLane# -1 valueHead# laneSteps.
  laneValue~ 0 gt badFork.! //
  0 inLane# laneBase~ bindingEnd# :outerValues~ valueHead#
  joinColumn. } tryFork$
{Copy lists through the same checked iterator as gather. A copy
 into the same list preserves all its cells without a temporary.} //
{ copyList~ argument# registerColumn.
  realCopyTag~ kind# saveRecord.
  nameTag~ kind# foldList~ argument# saveRecord. } copyReals$
{ copyList~ foldList~ eq <-? // clearCopy. appendSpill. } copyWordsList$
{ takeList. foldList~ copyList# takeList.
  foldList~ lookupName# findRealList.
  entryAt~ 0 ge {1} {0} if :real#
  :real~ 1 eq copyReals.? //
  :real~ 0 eq copyWordsList.? //
  cursor; 1 handled# } snapshotList$
{ takeList. foldList~ clearTarget# emptyList.
  cursor; 1 handled# } clearNamedList$
{A saved join owns a new string. Keep the source list and
 destination together so the writer scan can check both.} //
{ takeList. foldList~ :destination# takeList.
  rowJoinTag~ kind# foldList~ argument# saveRecord.
  memoryTag~ kind# :destination~ argument# saveRecord.
  cursor; 1 handled# } saveJoin$
{ foldList~ scaledColumn~ eq badFork.! // } checkColumn$
{ startLineTag~ kind# foldList~ argument# saveRecord.
  realJoinTag~ kind# saveRecord. } printColumn$
{A terminal join can stream directly into the output buffer.
 Require an exact read of the destination and no later use.} //
{ cursor~ 3 add count~ eq {1} {0} if :terminal#
  owner~ 0 gt saveJoin.? //
  handled~ 1 eq <-? //
  :terminal~ 0 eq saveJoin.? //
  handled~ 1 eq <-? //
  takeList. foldList~ :destination# takeList.
  readLine. lineCells~ 0 eq badFrame.! //
  forkToken. first~ openBrace~ eq badFrame.! //
  left; right~ dec right# bounds.
  first~ tilde~ eq badFrame.! //
  interpolation. argument~ :destination~ eq badFrame.! //
  explicitLocal~ 0 eq badFrame.! //
  forkToken. classify. kind~ commandTag~ eq badFrame.! //
  argument~ commandBase~ add printOp~ eq badFrame.! //
  laneScale~ 0 ge checkColumn.? //
  foldList~ joinedList# foldList~ lookupName# findRealList.
  entryAt~ 0 ge printColumn.? //
  entryAt~ 0 lt printListItems.? //
  -1 laneScale# cursor; 1 handled# } outputJoin$
{ first~ escape~ eq {left~ inc} {left~} if wordFrom# right~ wordTo#
  copyMarker~ keyword# 5 wordSize# keywordMatch.
  matchedWord~ 1 eq snapshotList.? //
  handled~ 1 eq <-? //
  joinMarker~ keyword# 2 wordSize# keywordMatch.
  matchedWord~ 1 eq outputJoin.? //
  handled~ 1 eq <-? //
  first~ escape~ eq <-! //
  clearMarker~ keyword# 2 wordSize# keywordMatch.
  matchedWord~ 1 eq clearNamedList.? // } listPrimitive$
{ tokenLead~ openBrace~ eq choiceQuote.? // } inspectChoiceQuote$
{Keep the source after the guard so an inactive write never
 reads an uninitialized binding. Resolve the destination in
 exactly the same scope as an unconditional store.} //
{ width~ 3 lt <-? //
  right~ 2 sub :penultimate# chars :penultimate~ :suffix [l]
  :suffix~ pound~ eq {1} {0} if :number#
  :suffix~ atSign~ eq {1} {0} if :memory#
  :number~ :memory~ add 1 eq <-! //
  last~ question~ eq {assignIfTag~} {assignUnlessTag~} if :sense#
  last~ question~ eq {memoryIfTag~} {memoryUnlessTag~} if :memorySense#
  :number~ :sense~ mul :memory~ :memorySense~ mul add :sense#
  lastRecord~ 0 lt badFrame.? //
  kinds lastRecord~ :valueKind [l]
  :valueKind~ literalTag~ eq {1} {0} if :literal#
  :valueKind~ loadTag~ eq {1} {0} if :load#
  :valueKind~ interpolateTag~ eq {1} {0} if :quoted#
  :load~ :quoted~ add :memory~ mul :literal~ add 1 eq badFrame.! //
  arguments lastRecord~ :value [l] unlinkValue.
  shorten. stem. storeTag~ kind# applyBindings.
  :sense~ kind# saveRecord. :valueKind~ kind# :value~ argument# saveRecord.
  cursor; 1 handled# } guardedAssignment$
{ fetch. 0 kind# 0 explicitLocal# 0 comment#
  0 handled# walkMode~ 1 eq tryWalk.? //
  handled~ 1 eq <-? //
  selectAction. handled~ 1 == <-? //
  tryImport. importing~ 1 == <-? //
  libraryContext. 0 foundSpill# libraryTop~ 0 == trySpill.? //
  foundSpill~ 1 == <-? //
  0 iteratorKind# libraryTop~ 0 == tryIteration.? //
  iteratorKind~ 0 >> <-? //
  first~ tokenLead#
  hasReplacements~ 1 eq inspectChoiceQuote.? //
  handled~ 1 eq <-? //
  tokenLead~ openBrace~ == quoteOperand.? //
  tokenLead~ openBrace~ == <-? //
  tokenLead~ apostrophe~ == quoteOperand.? //
  tokenLead~ apostrophe~ == <-? //
  libraryTop~ 1 == requireLibrary.? //
  coreEnabled~ 0 eq memoryBinding.? //
  handled~ 1 eq <-? //
  last~ atSign~ == popLocal.? //
  handled~ 1 == <-? //
  tokenLead~ 108 eq listPrimitive.? //
  tokenLead~ escape~ eq listPrimitive.? //
  handled~ 1 eq <-? //
  first~ 226 eq tryFork.? //
  handled~ 1 eq <-? //
  first~ slash~ eq quotientUse.? //
  handled~ 1 eq <-? //
  last~ question~ eq guardedAssignment.? //
  handled~ 1 eq <-? //
  last~ bang~ eq guardedAssignment.? //
  handled~ 1 eq <-? //
  tryCount. handled~ 1 eq <-? //
  walkMode~ 1 eq walkPrimitive.? //
  classify. kind~ callTag~ == tryLibrary.? //
  importing~ 1 == <-? //
  libraryTop~ 1 == badImport.? //
  walkMode~ 1 eq protectTables.? //
  0 receivingLine# applyBindings. tryChoice.
  handled~ 1 eq <-? //
  useReal. handled~ 1 eq <-? //
  checkColumnRead. useRealSum. handled~ 1 eq <-? //
  useScale. handled~ 1 eq <-? //
  checkAction.
  kind~ returnedLine~ == resumeLine.? //
  receivingLine~ 1 == <-? //
  kind~ 0 >> expressionRecord.? //
  cursor; } readStatement$
{Only numeric data, pops and declared words can enter an unframed
 body. Do not turn unrecognized text into a deferred operation.} //
{ 0 explicitLocal# stem. storeTag~ kind# applyBindings. popTop. } componentPop$
{ classify. applyBindings.
  kind~ nameTag~ == callWord.? //
  kind~ nameTag~ == unresolved.? //
  kind~ 0 == <-? //
  kind~ literalTag~ == saveRecord.? //
  kind~ literalTag~ == <-? //
  kind~ loadTag~ == badFrame.! //
  saveRecord. } componentValue$
{ bindingValue. applyBindings. saveRecord. } componentBinding$
{ fetch. 0 kind# 0 explicitLocal#
  first~ componentLead# last~ componentEnd#
  componentLead~ openBrace~ == componentBinding.? //
  componentLead~ openBrace~ == <-? //
  componentEnd~ atSign~ == componentPop.? //
  componentEnd~ atSign~ == componentValue.! // } componentToken$
{ cursor~ currentToken# count~ scopeLimit#
  currentToken~ scopeLimit~ == resumeWord.? //
  currentToken~ scopeLimit~ == <-? //
  fetch. tryIteration. iteratorKind~ 0 >> <-? //
  componentToken. cursor; } expandStep$
{ 1 pendingExport# compileExport. } exportStep$
{ 0 atEnd# cursor~ count~ == endScope.? //
  atEnd~ 1 == leave.? //
  atEnd~ 0 == readStatement.? // } normalStep$
{ 0 pendingExport# nextExport~ exportEnd~ << exportStep.? //
  pendingExport~ 0 == normalStep.? // } scopeStep$
{ pendingArms~ nextArm# nextArm~ 1 == startAlternative.? //
  nextArm~ 2 == finishChoice.? //
  nextArm~ 3 == finishUnless.? // } resumeChoice$
{ checkIteration. itemReady~ 1 == resumeItem.? //
  itemReady~ 1 == <-? //
  expansionDepth~ stepDepth# stepDepth~ 0 >> expandStep.? //
  stepDepth~ 0 == scopeStep.? // } readStep$
{ 0 readyArm# } deferChoice$
{ pendingArms~ readyArm#
  expansionDepth~ guardDepth~ == deferChoice.! //
  readyArm~ 0 >> resumeChoice.? //
  readyArm~ 0 == readStep.? // } advanceScope$
{ finished~ 1 == <-? //
  cursor~ lawStart~ == <-? //
  advanceScope. walkScopes.. } walkScopes$
{ frameCount~ frameLimit~ == <-? //
  0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 frames l frameCount; reserveFrames.. } reserveFrames$
{Each frame saves six reader fields, the active path and eight
 module fields followed by five call fields. The active
 path is at index six.} //
{ beginTraversal. 20 frameWidth# 0 hasWords# 6 pathField# 0 frameCount# reserveFrames. clearModule. 0 inPath#
  0 choiceTop# 0 pendingArms# 0 guardDepth# -1 compoundArity# 0 expansionDepth# 0 wordCutoff#
  0 openPasses# 0 indexedSlots# 0 owner# 0 bindingBase# 0 bindingEnd# 0 nesting# 0 finished#
  sourceLength~ programEnd# 0 nested#
  {ASCII words used by literal action dispatch and private declarations.} //
  62 greaterByte#
  chars sameStart #l 115 97 109 101 chars l
  chars dropStart #l 100 114 111 112 chars l
  chars privateStart #l 112 114 105 118 97 116 101 chars l
  0 checkingLine# coreEnabled~ 1 == readCore.? //
  0 installedLine# lineEnabled~ 1 == lineNames.? //
  lineEnabled~ 1 == readLineLibrary.? //
  extras l- 0 spilling# 0 iterating#
  mathEnabled~ 1 == readMath.? //
  programStart~ pos# programEnd~ length#
  openScope. } beginScopes$
{ 1 coreEnabled# 1 scoped# pos~ programStart# } enableCore$
{ 1 lineEnabled# keyword~ linePath# enableCore. } enableLine$
{ 1 mathEnabled# keyword~ mathPath# enableCore. } enableMath$
{ 1 modulesEnabled# enableCore. } enableModules$
{ nextspan. pos~ start~ - =~ markerWidth#
  markerWidth~ 2 == <-! //
  chars start~ commentFirst [l] commentFirst~ slash~ == <-! //
  start~ 1 + =~ commentAt# chars commentAt~ commentLast [l]
  commentLast~ slash~ == <-! //
  1 leadingComment# } preludeComment$
{ preludeFrom~ start# preludeTo~ pos# } restorePrelude$
{ nextspan. start~ length~ == <-? //
  chars start~ preludeFirst [l] 0 leadingComment#
  start~ preludeFrom# pos~ preludeTo#
  preludeFirst~ openBrace~ == preludeComment.? //
  leadingComment~ 0 == restorePrelude.? //
  leadingComment~ 0 == <-? //
  preludeToken.. } preludeToken$
{Entry laws use the same scanner, operand tags and arithmetic as
 ordinary code. Keep normalized numeric records in frames until
 both the declaration and the call site have been checked.} //
{ {unsupported law clause} > 2 <-- } badLaw$
{ {law counterexample} > 2 <-- } counterexample$
{ {law excludes every case} > 2 <-- } emptyLaw$
{ {law proof budget exceeded} > 2 <-- } lawBudget$
{ {undefined law input} > 2 <-- } missingInput$
{ chars lawMarker #l 108 97 119 chars l
  chars requiresMarker #l 114 101 113 117 105 114 101 115 chars l
  chars countMarker #l 38 38 38 chars l
  chars ordinalMarker #l 110 126 chars l
  chars argcMarker #l 97 114 103 99 126 chars l
  -1 scratchTag# -2 frameBodyTag# -3 frameCallTag# -4 unknownEffectTag#
  -5 iteratorPointTag# -6 advancePointTag# -7 appendPointTag# -8 listLengthTag#
  -9 replacePointTag# -10 clearPointTag# 8 iteratorFields# 65536 caseLimit# 8000000 proofFuel# 16 axisLimit#
  0 proofEpoch# 0 proofSlots# 1 cycleLength# 15 returnLimit#
  -1 newestPromise# } lawNames$
{ lawMarker~ keyword# 3 wordSize# tokenIs. } lawWord$
{ cursor~ count~ == <-? //
  fetch. detectWalk.
  lawWord. matchedWord~ 1 == <-? //
  cursor; detectLaw.. } detectLaw$
{ preludeToken. start~ length~ == badLaw.? //
  start~ left# pos~ right# bounds. } lawToken$
{ lawToken. first~ openBrace~ == badLaw.! //
  left~ 1 + =~ clauseFrom# right~ 1 - =~ clauseTo# } lawQuote$
{ 0 explicitLocal# 0 kind# classify. explicitLocal~ 0 == badLaw.! // } lawClass$
{ coreToken. lawClass. kind~ literalTag~ == badLaw.! // } lawInteger$
{ lawClass. kind~ commandTag~ == badLaw.! //
  argument~ commandBase~ + =~ lawOp# } lawCommand$
{ 1 comparisonOp# } proofComparison$
{ arithmeticOperator.
  lawOp~ lessOp~ == proofComparison.? //
  lawOp~ greaterOp~ == proofComparison.? //
  lawOp~ equalOp~ == proofComparison.? //
  lawOp~ atMostOp~ == proofComparison.? //
  lawOp~ atLeastOp~ == proofComparison.? // } classifyOperator$
{ classifyOperator. arithmeticOp~ comparisonOp~ add :recognized#
  :recognized~ 0 == badLaw.? // } numericOperator$

{Only an immediate positive modulus turns argc into a periodic
 input. Never truncate a period to fit the checking budget.} //
{ cycleCandidate~ caseLimit~ >> lawBudget.? //
  cycleCandidate~ modulus~ % =~ :rest#
  :rest~ 0 == <-? //
  cycleCandidate~ cycleLength~ + =~ cycleCandidate# extendCycle.. } extendCycle$
{ argument~ 1 << badLaw.? //
  argument~ caseLimit~ >> lawBudget.? //
  argument~ modulus# cycleLength~ cycleCandidate# extendCycle.
  cycleCandidate~ cycleLength# } includePeriod$
{ kind~ frames l argument~ frames l } lawRecord$
{ haveAnswer~ 0 == missingInput.? //
  loadTag~ kind# answerSlot~ argument# } readAnswer$
{ storeTag~ kind# answerSlot~ argument# lawRecord. 1 haveAnswer# } saveAnswer$
{ resultTag~ kind# 0 argument# lawRecord. saveAnswer. } arithmeticAnswer$
{The three cells immediately before a numeric script signature
 locate its proof records and its result. A helper that only
 writes bindings leaves the caller's last arithmetic result alone.} //
{ requireScript. declared~ firstSignature~ << badLaw.? //
  declared~ 3 - =~ :at#
  limits :at~ calleeFrom [l] :at;
  limits :at~ calleeEnd [l] :at;
  limits :at~ calleeAnswer [l] } numericScript$
{ loadTag~ kind# calleeAnswer~ argument# lawRecord. saveAnswer. } receiveAnswer$
{ readingScript~ 1 == badLaw.! //
  depthInClause~ 0 == badLaw.! //
  numericScript. callTag~ kind# completedScript~ argument# lawRecord.
  calleeAnswer~ 0 >> receiveAnswer.? // } nestedCall$
{ readingEntry~ 0 == badLaw.? //
  depthInClause~ 0 == badLaw.! //
  loadTag~ kind# argumentCountSlot~ argument# 1 argcPending# } readCount$
{ explicitLocal~ 0 == badLaw.! // } badLocalTerm$
{ 0 explicitLocal# 0 kind# classify.
  readingEntry~ 1 == applyBindings.? //
  readingEntry~ 0 == badLocalTerm.? //
  kind~ resultTag~ == readAnswer.? // } ordinaryTerm$
{ depthInClause~ 2 >>= badLaw.? //
  lawRecord. depthInClause; } numberTerm$
{ depthInClause~ 1 == badLaw.! //
  argcPending~ 1 == badLaw.? //
  lawRecord. 0 depthInClause# } assignTerm$
{ lawOp~ remainderOp~ == badLaw.! //
  0 argcPending# } checkModulus$
{ depthInClause~ 2 == badLaw.! //
  argument~ commandBase~ + =~ lawOp# numericOperator.
  argcPending~ 1 == checkModulus.? //
  comparisonOp~ comparisonSeen#
  lawRecord. arithmeticOp~ 1 == arithmeticAnswer.? //
  0 depthInClause# } applyTerm$
{ kind~ literalTag~ == badLaw.! //
  includePeriod. } literalPeriod$
{ argcPending~ 1 == literalPeriod.? // } pendingPeriod$
{ argcMarker~ keyword# 5 wordSize# tokenIs.
  matchedWord~ 1 == readCount.? //
  matchedWord~ 1 == <-? //
  ordinaryTerm.
  depthInClause~ 1 == pendingPeriod.? // } readTerm$
{A core arithmetic word consumes the complete active line here.
 Decode the installed frame, including its actual write slot. A
 later use of that slot must see the same value in both runs.} //
{ literalTag~ kind# constantInput~ argument# numberTerm. } implicitConstant$
{ ⟨resume outerEnd⟩private
  readingEntry~ 0 == badLaw.? //
  coreEnabled~ 0 == badLaw.? //
  findWord. boundWord~ 0 == badLaw.? //
  completedScript~ 0 == badLaw.! //
  callInputs~ coreStart~ << badLaw.? //
  callResult~ coreEnd~ >> badLaw.? //
  pos~ resume# length~ outerEnd# coreFrame.
  callArity~ depthInClause~ == badLaw.! //
  arithmeticBody. resume~ pos# outerEnd~ length#
  callArity~ 1 == implicitConstant.? //
  commandTag~ kind# coreCommand~ argument# applyTerm.
  readAnswer. numberTerm. storeTag~ kind# arithmeticSlot~ argument# assignTerm.
  loadTag~ kind# arithmeticSlot~ argument# numberTerm. } entryArithmetic$
{ comparisonSeen~ 1 == badLaw.? //
  readTerm. kind~ termKind#
  termKind~ nameTag~ == entryArithmetic.? //
  termKind~ nameTag~ == <-? //
  termKind~ literalTag~ == numberTerm.? //
  termKind~ literalTag~ == <-? //
  termKind~ loadTag~ == numberTerm.? //
  termKind~ loadTag~ == <-? //
  termKind~ storeTag~ == assignTerm.? //
  termKind~ storeTag~ == <-? //
  termKind~ callTag~ == nestedCall.? //
  termKind~ callTag~ == <-? //
  termKind~ commandTag~ == badLaw.! //
  applyTerm. } numericTerm$
{ 0 haveAnswer# 0 comparisonSeen# 0 depthInClause# 0 argcPending# } startClause$
{ nextspan. start~ length~ == <-? //
  start~ left# pos~ right# bounds. numericTerm. readClause.. } readClause$
{ ⟨resume outerEnd⟩private
  pos~ resume# length~ outerEnd#
  clauseFrom~ pos# clauseTo~ length# startClause. readClause.
  depthInClause~ 0 == badLaw.! //
  resume~ pos# outerEnd~ length# } parseClause$

{Use a separate binding epoch for every precondition, predicate
 and entry. Temporaries from an earlier tuple are never inputs.} //
{ proofSlots~ nextSlot~ >>= <-? //
  0 0 fileBytes l proofSlots; reserveProof.. } reserveProof$
{ proofSlot~ 2 * =~ valueAt# valueAt~ 1 + =~ epochAt# } proofAddress$
{ proofAddress. proofValue~ fileBytes valueAt~ l=
  proofEpoch~ fileBytes epochAt~ l= } bindProof$
{Only a replayed frame has an active call with a body in the
 entry segment. Its caller may depend on state before the law.
 Leave that comparison live and abandon this tuple, while
 keeping missing inputs and invalid arithmetic in a law fatal.} //
{ 0 replayingFrame# readingEntry~ 0 eq <-? //
  returnDepth~ 0 eq <-? //
  recordEnd~ entryFrom~ le <-? //
  1 replayingFrame# } checkReplay$
{ 0 completeCoverage# 0 returnTop# 0 returnDepth#
  recordEnd~ recordAt# } abandonReplay$
{ checkReplay. replayingFrame~ 0 eq missingInput.? //
  0 proofValue# abandonReplay. } unknownPoint$
{ checkReplay. replayingFrame~ 0 eq badLaw.? //
  abandonReplay. } invalidPoint$
{ proofAddress. fileBytes epochAt~ :written [l]
  fileBytes valueAt~ :value [l] :value~ proofValue#
  :written~ proofEpoch~ eq unknownPoint.! // } readProof$
{ 1 admitted# } admit$
{ lhs~ rhs~ << admit.? // } compareLess$
{ lhs~ rhs~ >> admit.? // } compareGreater$
{ lhs~ rhs~ == admit.? // } compareEqual$
{ lhs~ rhs~ <<= admit.? // } compareAtMost$
{ lhs~ rhs~ >>= admit.? // } compareAtLeast$
{ 0 admitted#
  lawOp~ lessOp~ == compareLess.? //
  lawOp~ greaterOp~ == compareGreater.? //
  lawOp~ equalOp~ == compareEqual.? //
  lawOp~ atMostOp~ == compareAtMost.? //
  lawOp~ atLeastOp~ == compareAtLeast.? // } testPoint$
{ 0 clipped#
  lawOp~ addOp~ == sumEndpoint.? //
  lawOp~ subtractOp~ == differenceEndpoint.? //
  lawOp~ multiplyOp~ == productPoint.? //
  lawOp~ remainderOp~ == remainderPoint.? //
  clipped~ 1 eq invalidPoint.? //
  clipped~ 1 eq <-? //
  endpoint~ proofValue# } computePoint$
{ proofValue~ lhs# } setLeft$
{ proofValue~ rhs# } setRight$
{ proofDepth~ 0 == setLeft.? //
  proofDepth~ 1 == setRight.? //
  proofDepth; } pushPoint$
{ recordValue~ proofSlot# readProof. pushPoint. } lookupPoint$
{ recordValue~ proofValue# pushPoint. } literalPoint$
{ lhs~ proofValue# recordValue~ proofSlot# bindProof. 0 proofDepth# } storePoint$
{ recordValue~ commandBase~ add lawOp#
  lawOp~ commentOp~ eq <-? //
  numericOperator.
  arithmeticOp~ 1 == computePoint.? //
  comparisonOp~ 1 == testPoint.? //
  0 proofDepth# } operatePoint$
{ frames recordAt~ recordKind [l] recordAt;
  frames recordAt~ recordValue [l] recordAt; } proofRecord$
{ proofFuel~ 0 == lawBudget.? //
  proofFuel~ 1 - =~ proofFuel# } chargeProof$
{Each active proof call holds a return cursor and a limit. The
 root counts as one of the sixteen calls. All calls share fuel
 and the tuple's visible bindings. At the top level the scope
 stack is idle. The proof records follow its reserved cells.} //
{ returnDepth~ returnLimit~ == lawBudget.? //
  recordAt~ frames returnTop~ l= returnTop;
  recordEnd~ frames returnTop~ l= returnTop; returnDepth; } saveReturn$
{ saveReturn. recordValue~ argument# numericScript.
  calleeFrom~ recordAt# calleeEnd~ recordEnd# } enterProof$
{ saveReturn. linkedBody~ inc :limitAt#
  frames :limitAt~ :end [l] :end~ recordEnd#
  :limitAt~ inc recordAt# } enterBody$
{ recordValue~ linkedBody# enterBody. } enterFrame$
{ recordValue~ proofSlot# proofAddress.
  0 fileBytes epochAt~ l= } resetPoint$
{Each tuple owns a short log above its scalar proof slots in
 fileBytes. The prefix stays immutable. Each reached write links
 back to the previous write to that list. Clearing starts a new
 chain. A new epoch reuses the space without touching other tuples.} //
{ stores listHeadAt~ :head [l] :head~ changeHead#
  changeHead~ 3 add :size# fileBytes :size~ :length [l] :length~ liveLength# } changedLength$
{ stores literalEnd~ :length [l] :length~ liveLength# } prefixLength$
{ wantedList~ prefixSlots~ add changedAt#
  changedAt~ prefixSlots~ add listHeadAt#
  stores wantedList~ literalEnd [l] -1 changeHead# -1 liveLength#
  literalEnd~ 0 gt prefixLength.? //
  stores changedAt~ :epoch [l]
  :epoch~ proofEpoch~ eq changedLength.? // } listSnapshot$
{ changeCell~ fileBytes l } appendChange$
{ changeCell~ fileBytes changeCursor~ l= } replaceChange$
{ fileBytes :size #l
  changeCursor~ :size~ gt badLaw.? //
  changeCursor~ :size~ eq appendChange.? //
  changeCursor~ :size~ lt replaceChange.? //
  changeCursor; } writeChange$
{ -1 liveLength# } forgetLength$
{ proofDepth~ 1 eq forgetLength.! //
  liveLength~ changeIndex# liveLength~ 0 lt <-? //
  liveLength; } appendPoint$
{ changeIndex~ liveLength~ add changeIndex# } wrapIndex$
{ liveLength~ 0 lt <-? //
  changeIndex~ 0 lt wrapIndex.? //
  changeIndex~ 0 lt forgetLength.? //
  changeIndex~ liveLength~ ge forgetLength.? // } replacementIndex$
{ proofDepth~ 2 eq forgetLength.! //
  rhs~ changeIndex# replacementIndex. } replacePoint$
{ -1 changeHead# -1 changeIndex# 0 lhs# 0 liveLength# } clearPoint$
{ recordValue~ wantedList# listSnapshot.
  literalEnd~ 0 eq <-? //
  changeCursor~ changeLimit~ ge abandonReplay.? //
  completeCoverage~ 0 eq <-? //
  -1 changeIndex#
  recordKind~ clearPointTag~ eq clearPoint.? //
  recordKind~ replacePointTag~ eq replacePoint.? //
  recordKind~ appendPointTag~ eq appendPoint.? //
  proofEpoch~ stores changedAt~ l= changeCursor~ stores listHeadAt~ l=
  changeHead~ changeCell# writeChange.
  changeIndex~ changeCell# writeChange.
  lhs~ changeCell# writeChange.
  liveLength~ changeCell# writeChange. } logWrite$
{A multi-value append ends in the normalized list name and
 command. Read the contiguous literal records in source order.
 The arithmetic replay stack only retains its first two inputs.} //
{ appendAt~ appendEnd~ eq <-? //
  chargeProof. frames appendAt~ :tag [l] appendAt;
  :tag~ literalTag~ eq abandonReplay.! //
  completeCoverage~ 0 eq <-? //
  frames appendAt~ :value [l] appendAt; :value~ lhs# logWrite.
  completeCoverage~ 0 eq <-? //
  appendRun.. } appendRun$
{ recordAt~ 4 sub appendEnd#
  appendEnd~ proofDepth~ 2 mul sub appendAt#
  appendAt~ 0 lt abandonReplay.? //
  completeCoverage~ 0 eq <-? //
  1 proofDepth# appendRun. } replayRun$
{ recordKind~ appendPointTag~ eq {1} {0} if :appending#
  proofDepth~ 1 gt {1} {0} if :many#
  :appending~ :many~ mul :batch#
  :batch~ 1 eq replayRun.? //
  :batch~ 0 eq logWrite.? //
  0 proofDepth# } changeList$
{ listSnapshot. liveLength~ 0 lt abandonReplay.? // } requireListVersion$
{ recordValue~ wantedList# requireListVersion. completeCoverage~ 0 eq <-? //
  liveLength~ proofValue# pushPoint. } lengthPoint$
{ recordValue~ proofSlot# readProof. completeCoverage~ 0 eq <-? //
  proofValue; bindProof. } advanceKnownItem$
{ literalEnd~ 0 le badLaw.? //
  literalEnd~ proofValue~ sub dec :offset#
  stores :offset~ :value [l] :value~ proofValue# } originalItem$
{ changeHead~ 2 add :at# fileBytes :at~ :value [l] :value~ proofValue# } changedItem$
{ changeHead~ 0 lt originalItem.? //
  changeHead~ 0 lt <-? //
  chargeProof. changeHead~ inc :at# fileBytes :at~ :index [l]
  :index~ proofValue~ eq {1} {0} if :hit#
  :hit~ 1 eq changedItem.? //
  :hit~ 1 eq <-? //
  fileBytes changeHead~ :prior [l] :prior~ changeHead# resolveItem.. } resolveItem$
{Do not change the snapshot under a running iterator. A new
 traversal starts at zero and can observe the later version.} //
{ changeHead~ bounds versionAt~ l= } pinListVersion$
{ bounds recordValue~ :index [l] :index~ proofSlot# readProof.
  completeCoverage~ 0 eq <-? //
  recordValue~ dec :source# bounds :source~ :list [l]
  :list~ wantedList# requireListVersion. completeCoverage~ 0 eq <-? //
  recordValue~ 5 add versionAt# proofValue~ 0 eq pinListVersion.? //
  bounds versionAt~ :version [l] :version~ changeHead~ eq abandonReplay.! //
  completeCoverage~ 0 eq <-? //
  proofValue~ liveLength~ eq admit.? //
  proofValue~ liveLength~ eq <-? //
  proofValue~ 0 lt badLaw.? //
  proofValue~ liveLength~ gt badLaw.? //
  resolveItem. recordValue~ inc :at# bounds :at~ :item [l]
  :item~ proofSlot# bindProof.
  :at~ 3 add :cache# bounds :cache~ :entry [l]
  0 admitted# recordAt~ 2 sub recordAt# :entry~ linkedBody# enterBody. } visitItem$

{ returnTop~ 2 - =~ returnTop# returnDepth~ 1 - =~ returnDepth#
  frames returnTop~ :resume [l] :resume~ recordAt#
  returnTop~ 1 + =~ :at# frames :at~ :limit [l] :limit~ recordEnd# } resumeProof$
{ recordAt~ recordEnd~ == <-! //
  returnDepth~ 0 == <-? //
  resumeProof. unwindProof.. } unwindProof$
{Each choice owns a fresh result slot. Skip to the matching
 boundary, including across inner choices. Charge skipped records
 to the same budget as executed instructions.} //
{ 1 foundBoundary# } markBoundary$
{ recordValue~ branchSlot~ eq markBoundary.? // } matchingBoundary$
{ recordAt~ recordEnd~ eq badLaw.? //
  chargeProof. proofRecord.
  recordKind~ boundaryTag~ eq matchingBoundary.? //
  foundBoundary~ 1 eq <-? //
  seekBoundary.. } seekBoundary$
{ recordValue~ branchSlot# 0 foundBoundary# seekBoundary. } skipArm$
{ admitted~ 1 eq <-? //
  alternativeTag~ boundaryTag# skipArm. } choosePoint$
{ joinTag~ boundaryTag# skipArm. } finishPoint$
{The frame has already stored its result line. Stop just this
 body on a taken return. The ordinary unwind resumes the caller.} //
{ recordEnd~ recordAt# } finishFrame$
{ admitted~ 1 eq finishFrame.? // } returnIf$
{ admitted~ 0 eq finishFrame.? // } returnUnless$
{ recordValue~ proofSlot# readProof.
  proofValue~ 0 eq {1} {0} if admitted# } emptyLinePoint$
{ recordValue~ admitted#
  recordValue~ 1 gt emptyLinePoint.? // } lineConditionPoint$
{ recordValue~ recordAt# } skipSegment$
{ unwindProof. recordAt~ recordEnd~ == <-? //
  chargeProof. proofRecord.
  recordKind~ literalTag~ == literalPoint.? //
  recordKind~ loadTag~ == lookupPoint.? //
  recordKind~ storeTag~ == storePoint.? //
  recordKind~ commandTag~ == operatePoint.? //
  recordKind~ resultTag~ == pushPoint.? //
  recordKind~ callTag~ == enterProof.? //
  recordKind~ scratchTag~ eq skipSegment.? //
  recordKind~ frameBodyTag~ eq skipSegment.? //
  recordKind~ frameCallTag~ eq enterFrame.? //
  recordKind~ appendPointTag~ eq changeList.? //
  recordKind~ clearPointTag~ eq changeList.? //
  recordKind~ replacePointTag~ eq changeList.? //
  recordKind~ listLengthTag~ eq lengthPoint.? //
  recordKind~ iteratorPointTag~ eq visitItem.? //
  recordKind~ advancePointTag~ eq advanceKnownItem.? //
  recordKind~ freshTag~ eq resetPoint.? //
  recordKind~ lineConditionTag~ eq lineConditionPoint.? //
  recordKind~ unknownEffectTag~ eq abandonReplay.? //
  recordKind~ :action#
  :action~ yesTag~ eq returnIf.? //
  :action~ noTag~ eq returnUnless.? //
  :action~ branchTag~ eq choosePoint.? //
  :action~ alternativeTag~ eq finishPoint.? //
  evaluateClause.. } evaluateClause$

{Each region has ordered axes in frames. Each axis stores its
 slot, lower bound, upper bound and current coordinate. The last
 axis advances fastest, the same ordering used at the call site.} //
{ frames axisAt~ axisSlot [l] axisAt;
  frames axisAt~ axisLow [l] axisAt;
  frames axisAt~ axisHigh [l] axisAt;
  frames axisAt~ coordinate [l] axisAt; } readAxis$
{ axisAt~ axesEnd~ == <-? //
  readAxis. axisSlot~ proofSlot# coordinate~ proofValue# bindProof.
  bindAxes.. } bindAxes$
{ proofEpoch; axesFrom~ axisAt# bindAxes. 0 proofDepth# } newTuple$
{ newTuple. promiseFrom~ recordAt# promiseEnd~ recordEnd# evaluateClause.
  scriptAnswer~ proofSlot# readProof. proofValue~ lhs#
  declaredLimit~ rhs# declaredTest~ lawOp# testPoint.
  admitted~ 0 == counterexample.? // 1 hasWitness# } checkPromise$
{ newTuple. guardFrom~ recordAt# guardEnd~ recordEnd# evaluateClause. } checkRequirement$
{ coordinate~ 1 + =~ :next# axisAt~ 1 - =~ :at#
  :next~ frames :at~ l= } advancePoint$
{ axisAt~ axesFrom~ == <-? //
  axisAt~ 4 - =~ axisAt# readAxis.
  axisAt~ 1 - =~ :pointAt#
  coordinate~ axisHigh~ << advancePoint.? //
  coordinate~ axisHigh~ << <-? //
  axisLow~ frames :pointAt~ l=
  axisAt~ 4 - =~ axisAt# advanceAxes.. } advanceAxes$
{ casesLeft~ 0 == <-? //
  1 admitted# guardFrom~ guardEnd~ << checkRequirement.? //
  admitted~ 1 == checkPromise.? //
  admitted~ limits l axesEnd~ axisAt# advanceAxes.
  casesLeft~ 1 - =~ casesLeft# enumerateRegion.. } enumerateRegion$
{ nextspan. start~ length~ == <-? //
  axisCount~ axisLimit~ == lawBudget.? //
  start~ left# pos~ right# bounds. lawClass.
  kind~ nameTag~ == badLaw.! //
  argument~ proofSlot# reserveProof.
  proofAddress. fileBytes epochAt~ :seen [l] :seen~ proofEpoch~ == badLaw.? //
  proofEpoch~ fileBytes epochAt~ l=
  lawInteger. argument~ :low# lawInteger. argument~ :high#
  :high~ :low~ << badLaw.? //
  :high~ lhs# :low~ rhs# differenceEndpoint.
  clipped~ 1 == lawBudget.? //
  endpoint~ caseLimit~ >>= lawBudget.? //
  endpoint; caseCount~ endpoint~ * =~ caseCount#
  caseCount~ caseLimit~ >> lawBudget.? //
  proofSlot~ frames l :low~ frames l :high~ frames l :low~ frames l
  axisCount; readAxes.. } readAxes$
{ ⟨outerEnd resume⟩private
  pos~ resume# length~ outerEnd#
  clauseFrom~ pos# clauseTo~ length#
  frames regionBase #l regionBase~ axesFrom#
  proofEpoch; 0 axisCount# 1 caseCount# readAxes.
  axisCount~ 0 == badLaw.? //
  frames regionLimit #l regionLimit~ axesEnd#
  resume~ pos# outerEnd~ length# } parseAxes$
{Each promise owns a chain of admitted regions. The key is the
 resolved script, comparison and literal bound. Only regions for
 that exact key participate in a site's coverage check.} //
{ numericScript. declared~ firstRegion~ ge badLaw.? //
  calleeAnswer~ 0 eq badLaw.? //
  completedScript~ scriptId# calleeAnswer~ scriptAnswer#
  calleeFrom~ promiseFrom# calleeEnd~ promiseEnd# } promiseScript$
{ coreToken. lawClass. kind~ resultTag~ eq badLaw.! //
  lawInteger. argument~ declaredLimit#
  coreToken. lawCommand. classifyOperator. comparisonOp~ 1 eq badLaw.! //
  lawOp~ declaredTest# } comparisonKey$
{ promiseAt~ inc :field#
  limits :field~ :script [l] :script~ scriptId~ eq <-! //
  :field; limits :field~ :test [l] :test~ declaredTest~ eq <-! //
  :field; limits :field~ :bound [l] :bound~ declaredLimit~ eq <-! //
  :field~ inc regionHead# } matchPromise$
{ promiseAt~ 0 lt <-? //
  chargeProof. matchPromise. regionHead~ 0 ge <-? //
  limits promiseAt~ :previous [l] :previous~ promiseAt# searchPromises.. } searchPromises$
{ -1 regionHead# newestPromise~ promiseAt# searchPromises. } findPromise$
{ limits :start #l newestPromise~ limits l :start~ newestPromise#
  scriptId~ limits l declaredTest~ limits l declaredLimit~ limits l
  limits regionHead #l -1 limits l } addPromise$
{ coreToken. lawClass. kind~ callTag~ eq badLaw.! //
  promiseScript. comparisonKey. findPromise.
  regionHead~ 0 lt addPromise.? //
  nextspan. start~ length~ eq badLaw.! // } promise$

{ ⟨outerEnd resume⟩private
  pos~ resume# length~ outerEnd#
  clauseFrom~ pos# clauseTo~ length# promise.
  resume~ pos# outerEnd~ length# } parsePromise$
{ parseClause. comparisonSeen~ 1 == badLaw.! //
  lawQuote. lawToken. } guardedLaw$
{ lawQuote. parseAxes.
  frames guardFrom #l lawQuote. lawToken.
  requiresMarker~ keyword# 8 wordSize# tokenIs.
  matchedWord~ 1 == guardedLaw.? //
  lawWord. matchedWord~ 1 == badLaw.! //
  frames guardEnd #l parsePromise. reserveProof.
  limits :start #l limits regionHead~ :previous [l]
  :start~ limits regionHead~ l=
  :previous~ limits l axesFrom~ limits l axesEnd~ limits l
  0 hasWitness# caseCount~ casesLeft# enumerateRegion.
  hasWitness~ 0 == emptyLaw.? // } region$
{ lawToken. first~ openBrace~ == <-! //
  left~ 1 + =~ inner# right~ 1 - =~ limit#
  inner~ index# limit~ right# checkText.
  region. regions.. } regions$

{An admission index is built from one whole tuple in one region.
 A region can use a different axis order. A miss tries the next
 complete region, never individual axes from different regions.} //
{ 0 inRegion# } outsideRegion$
{ axisAt~ axesEnd~ == <-? //
  readAxis. axisSlot~ proofSlot# readProof.
  proofValue~ axisLow~ << outsideRegion.? //
  proofValue~ axisHigh~ >> outsideRegion.? //
  inRegion~ 0 == <-? //
  axisHigh~ axisLow~ - =~ :span# :span;
  proofValue~ axisLow~ - =~ :digit#
  admissionIndex~ :span~ * =~ admissionIndex#
  admissionIndex~ :digit~ + =~ admissionIndex#
  projectAxes.. } projectAxes$
{ regionAt~ admissionIndex~ + =~ :at#
  limits :at~ :hit [l] :hit~ admitted# } readAdmission$
{ regionAt~ 0 lt <-? //
  chargeProof. limits regionAt~ :previous [l] regionAt;
  limits regionAt~ :from [l] regionAt;
  limits regionAt~ :to [l] regionAt;
  :from~ axisAt# :to~ axesEnd# 0 admissionIndex# 1 inRegion#
  projectAxes. inRegion~ 1 eq readAdmission.? //
  admitted~ 1 eq <-? //
  :previous~ regionAt# coveredPoint.. } coveredPoint$

{ 0 completeCoverage# } missTuple$
{ sampleCount~ cycleLength~ == <-? //
  proofSlots~ 2 mul changeCursor#
  changeCursor~ caseLimit~ 4 mul add changeLimit#
  proofEpoch; argumentCountSlot~ proofSlot# sampleCount~ proofValue# bindProof.
  entryFrom~ recordAt# entryEnd~ recordEnd# 0 proofDepth# evaluateClause.
  completeCoverage~ 0 eq <-? //
  limits regionHead~ :head [l] :head~ regionAt# 0 admitted# coveredPoint.
  admitted~ 0 == missTuple.? //
  sampleCount; checkCycle.. } checkCycle$

{Publish the same normalized operations that were checked.
 Preserve the call and all its assignments. Only the comparison
 and discarded output arm may disappear after full coverage.} //
{ recordAt~ recordEnd~ == <-? //
  proofRecord. recordKind~ tape l recordValue~ tape l
  emitClause.. } emitClause$
{ answerSlot~ scriptAnswer# } numericAnswer$
{ 0 explicitLocal# stem. badLocalTerm. resolve. assigned~ 0 >> badLaw.? //
  argument~ scriptId#
  findScript. scriptFound~ 1 == badLaw.? //
  fresh. assigned~ answerSlot# frames scriptFrom #l
  parseClause. comparisonSeen~ 1 == badLaw.? //
  frames scriptEnd #l scriptEnd~ scriptFrom~ == badLaw.? //
  0 scriptAnswer# haveAnswer~ 1 == numericAnswer.? //
  scriptId~ owner# startScript.
  scriptFrom~ recordAt# scriptEnd~ recordEnd# emitClause.
  scriptFrom~ limits l scriptEnd~ limits l scriptAnswer~ limits l
  0 conditionStable# stopScript. } lawScript$
{ lawQuote. lawToken.
  last~ dollar~ == <-! //
  lawScript. lawScripts.. } lawScripts$

{If the first guard misses without a comment marker, its text
 stays on the line. The second print consumes both literals.} //
{ armSense~ question~ eq badLaw.! //
  1 sharedPrint# armResume~ pos# } restoreArm$
{ width~ 2 == badLaw.! //
  first~ greaterByte~ == badLaw.! //
  last~ armSense~ == badLaw.! //
  {A compact pair can share the final comment marker.} //
  pos~ armResume# lawToken.
  first~ openBrace~ eq restoreArm.? //
  first~ openBrace~ eq <-? //
  width~ 2 eq badLaw.! // 0 comment# commentCheck.
  comment~ 1 == badLaw.! // } armPrint$
{ lawQuote. clauseFrom~ :textFrom# clauseTo~ :textTo#
  :textTo~ :textFrom~ - =~ :size#
  :size~ 1 << badLaw.? //
  :size~ literalLimit~ >> badLaw.? //
  :textFrom~ index# :textTo~ right# checkText.
  lawToken. armPrint.
  :size~ textTag~ + =~ armTag# :textFrom~ armText# } readArm$
{The definition bodies go directly on the tape. The entry and
 both arms belong to the enclosing scope's pending records.} //
{ recordAt~ recordEnd~ == <-? //
  proofRecord. recordKind~ kind# recordValue~ argument# saveRecord.
  appendEntry.. } appendEntry$
{ commandTag~ kind# op~ commandBase~ - =~ argument# saveRecord. } entryCommand$
{ armTag~ kind# armText~ argument# saveRecord. printOp~ op# entryCommand. } emitArm$
{ literalTag~ kind# 0 argument# saveRecord.
  storeTag~ kind# choiceSlot~ argument# saveRecord. } closeArm$
{ readAnswer. saveRecord. literalTag~ kind# declaredLimit~ argument# saveRecord.
  declaredTest~ op# entryCommand.
  branchTag~ kind# choiceSlot~ argument# saveRecord. } liveLawTest$
{ firstArmTag~ kind# firstArmText~ argument# saveRecord. } retainText$
{ closeArm. alternativeTag~ kind# choiceSlot~ argument# saveRecord.
  sharedPrint~ 1 eq retainText.? //
  emitArm. closeArm. joinTag~ kind# choiceSlot~ argument# saveRecord. } falseArm$
{ lineConditionTag~ kind# 1 argument# saveRecord. } provenCondition$

{ fresh. assigned~ choiceSlot#
  recordCount~ testAt# liveLawTest.
  0 sharedPrint# recordCount~ hitAt# question~ armSense# readArm.
  armTag~ firstArmTag# armText~ firstArmText# emitArm. provenCondition.
  recordCount~ hitEnd# bang~ armSense# readArm. falseArm.
  recordCount~ testEnd# } lawOutput$
{ last~ dot~ == <-! //
  lawClass. kind~ callTag~ == badLaw.! //
  promiseScript. 1 foundCall# } entryCall$
{ firstTerm~ 0 == lawToken.? //
  0 firstTerm# 0 foundCall# entryCall. foundCall~ 1 == <-? //
  numericTerm. entryTerms.. } entryTerms$
{ 0 sampleCount# checkCycle.
  {A later entry can introduce more scalar slots. Retire the log
   before those cells can become binding epochs.} //
  fileBytes l- 0 proofSlots# } verifyEntry$
{ frames newTerms #l 1 firstTerm# entryTerms.
  depthInClause~ 0 == badLaw.! //
  comparisonSeen~ 1 == badLaw.? //
  comparisonKey. findPromise. regionHead~ 0 lt badLaw.? //
  frames entryEnd #l reserveProof.
  completeCoverage~ 1 == verifyEntry.? //
  newTerms~ recordAt# entryEnd~ recordEnd# appendEntry.
  callTag~ kind# scriptId~ argument# saveRecord.
  scriptAnswer~ answerSlot# 1 haveAnswer# } lawEntry$
{ cursor~ count~ == <-? //
  fetch. left~ pos~ >>= <-? //
  cursor; skipLaw.. } skipLaw$
{ cursor~ count~ == <-? //
  fetch. width~ 2 == <-! //
  0 kind# resultCheck. kind~ resultTag~ == <-! //
  readAnswer. saveRecord. cursor; } exposeAnswer$
{ coreEnabled~ 0 == <-? //
  cursor~ 1 + =~ :next# :next~ count~ >>= <-? //
  fetch. first~ openBrace~ == <-! //
  cursor; fetch. cursor~ 1 - =~ cursor#
  first~ openBrace~ == <-! //
  1 selectsValue# } inspectLawChoice$
{ fileBytes l- recordCount~ testAt#
  readAnswer. saveRecord.
  literalTag~ kind# declaredLimit~ argument# saveRecord.
  declaredTest~ operationId# declaredTest~ commandBase~ - =~ coreCommand#
  cursor~ 1 - =~ cursor# guardedValues. cursor;
  quotedChoice~ 1 == badLaw.! //
  branchRecord~ lawBranch# recordCount~ hitAt# provenCondition.
  lastRecord~ trueStart# } selectLawValue$
{Look ahead without declaring names or consuming the surrounding
 scope. Only another comparison in this group can extend the
 chain. An ordinary dotted call remains with the scope reader.} //
{ width~ 2 << <-? //
  shorten. 0 wantCommand# find. code~ 0 le <-? //
  code~ argument# findScript. scriptFound~ 0 eq <-? //
  declared~ firstSignature~ lt <-? //
  declared~ firstRegion~ ge <-? //
  cursor~ nextCall# cursor; fetch. width~ 2 == <-! //
  first~ equals~ == <-! //
  last~ tilde~ == <-! //
  cursor~ 3 + =~ cursor# fetch.
  first~ openBrace~ == <-! //
  1 nextSite# } groupCallee$
{ cursor~ 4 + =~ :arm# :arm~ count~ >>= <-? //
  fetch. last~ :suffix# :suffix~ dot~ == groupCallee.? //
  :suffix~ dot~ == <-? //
  nextSite~ 1 == <-? //
  first~ openBrace~ == <-? //
  first~ apostrophe~ == <-? //
  first~ greaterByte~ == <-? //
  last~ atSign~ == <-? //
  cursor; findSite.. } findSite$
{Keep each proved print's record boundaries until the final
 writer scan. A previous call belongs in the proof trace only.
 Its executable record is already in the enclosing scope.} //
{ testAt~ limits l hitAt~ limits l hitEnd~ limits l testEnd~ limits l
  entryEnd~ limits l limits sitesEnd #l } saveSite$
{ completeCoverage~ 1 == saveSite.? //
  callTag~ kind# scriptId~ argument# lawRecord.
  fetch. left~ pos# sourceLength~ length# lawToken.
  startClause. 1 haveAnswer# } anotherSite$
{Use the emitted body of each reachable frame once. Its header
 points past the body for ordinary fallthrough. A call enters
 just after that header. The writer scan still sees every load.} //
{ 0 completeCoverage# } unprovedStep$
{ frameRead~ frameStop~ eq <-? //
  tape frameRead~ :cell [l] :cell~ frames l frameRead; copyFrame.. } copyFrame$
{ frames frameEntry #l
  frameStop~ frameRead~ sub :width# frameEntry~ 2 add :width~ add :after#
  frameBodyTag~ frames l :after~ frames l copyFrame. } appendBody$
{ frameCache~ 2 sub :field#
  limits :field~ :start [l] :field;
  limits :field~ :end [l]
  :start~ frameRead# :end~ frameStop#
  appendBody. frameEntry~ limits frameCache~ l= } queueFrame$

{Borrow the emitter's stores until law replay finishes. The first
 cells are indexed by resolved list name. Zero means unseen, minus
 one means unknown. A positive address points to the length, with
 items immediately before it in reverse order. The second block
 holds write epochs and the third holds log positions. A miss scans
 the root prefix once for that name, under the shared proof budget.} //
{ prefixSlot~ prefixSlots~ ge <-? //
  0 0 0 stores l prefixSlot; reserveLists.. } reserveLists$
{ bounds iteratorEnd #l lastRecord~ prefixHead# 0 prefixSlots#
  prefixHead~ 0 lt <-? //
  iteratorEnd~ 0 eq <-? //
  nextSlot~ prefixSlots# 0 prefixSlot# reserveLists. } initialLists$
{ chargeProof. kinds prefixAt~ :tag [l] :tag~ prefixTag#
  arguments prefixAt~ :value [l] :value~ prefixValue#
  bodies prefixAt~ :prior [l] :prior~ prefixAt# } prefixRecord$
{ -1 prefixState# } loseList$
{ 1 prefixState# } finishList$
{ prefixAt~ 0 lt loseList.? //
  prefixAt~ 0 lt <-? //
  prefixRecord. prefixTag~ nameTag~ eq loseList.! // } prefixName$
{ prefixAt~ 0 lt <-? //
  kinds prefixAt~ :tag [l]
  :tag~ loadTag~ eq loseList.? //
  :tag~ literalTag~ eq <-! //
  prefixRecord. prefixValue~ stores l appendEvidence.. } appendEvidence$
{ prefixName. prefixState~ 0 eq <-! //
  prefixValue~ wantedList~ eq <-! //
  prefixAt~ 0 lt loseList.? //
  prefixAt~ 0 lt <-? //
  kinds prefixAt~ :tag [l]
  :tag~ literalTag~ eq loseList.! //
  :tag~ literalTag~ eq appendEvidence.? // } literalAppend$
{ prefixName. prefixState~ 0 eq <-! //
  prefixValue~ wantedList~ eq finishList.? // } clearEvidence$
{ prefixName. prefixValue~ wantedList~ eq loseList.? // } overwriteList$
{ prefixTag~ loadTag~ eq loseList.! // } requireIndexLoad$
{ prefixAt~ 0 lt loseList.? //
  prefixAt~ 0 lt <-? //
  prefixRecord. prefixTag~ literalTag~ eq requireIndexLoad.! //
  prefixState~ 0 eq <-! //
  prefixValue~ :index# prefixTag~ :kind#
  prefixName. prefixState~ 0 eq <-! //
  prefixValue~ wantedList~ eq <-! //
  :kind~ literalTag~ eq loseList.! //
  prefixAt~ 0 lt loseList.? //
  prefixState~ 0 eq <-! //
  prefixRecord. prefixTag~ literalTag~ eq loseList.! //
  prefixState~ 0 eq <-! //
  {The scan runs backward. Remember where the later appends end.
   The remaining cells will give the length at this write.} //
  stores :later #l :index~ fileBytes l prefixValue~ fileBytes l :later~ fileBytes l } indexedWrite$

{ prefixValue~ commandBase~ add :op#
  :op~ appendOp~ eq literalAppend.? //
  :op~ appendOp~ eq <-? //
  :op~ clearOp~ eq clearEvidence.? //
  :op~ clearOp~ eq <-? //
  :op~ writeOp~ eq indexedWrite.? //
  :op~ writeOp~ eq <-? //
  :op~ byteInputOp~ eq overwriteList.? //
  :op~ byteInputOp~ eq <-? //
  :op~ inputOp~ eq prefixName.? //
  :op~ inputOp~ eq <-? //
  :op~ commentOp~ eq loseList.! // } prefixCommand$
{Only step over records with known effects. Calls, branches and
 unknown commands freeze the search. A later clear cuts off all
 earlier writers, including calls through aliases.} //
{ prefixTag~ literalTag~ eq <-? //
  prefixTag~ loadTag~ eq <-? //
  prefixTag~ storeTag~ eq <-? //
  prefixTag~ incrementTag~ eq <-? //
  prefixTag~ memoryTag~ eq <-? //
  prefixTag~ commandTag~ eq loseList.! //
  prefixTag~ commandTag~ eq prefixCommand.? // } prefixEffect$
{ prefixState~ 0 eq <-! //
  prefixAt~ 0 lt <-? //
  prefixRecord. prefixEffect. scanPrefix.. } scanPrefix$
{Read the saved replacements in source order. The original items
 sit immediately before the length in reverse order, so later
 appends change the live length but never move the first item.} //
{ editCursor~ dec editCursor# fileBytes editCursor~ editField [l] } previousField$
{ editCursor~ 0 eq <-? //
  chargeProof. previousField. prefixLimit~ editField~ sub liveLength#
  previousField. editField~ :value# previousField. editField~ changeIndex#
  replacementIndex. liveLength~ 0 lt loseList.? //
  liveLength~ 0 lt <-? //
  prefixLimit~ changeIndex~ sub dec :offset# :value~ stores :offset~ l=
  applyReplacements.. } applyReplacements$
{ stores :start #l prefixHead~ prefixAt# 0 prefixState# scanPrefix.
  {The trace has moved into frames. Release its scratch list for
   the scalar proof slots before evaluating any input tuple.} //
  stores prefixLimit #l fileBytes editCursor #l
  prefixState~ 0 ge applyReplacements.? //
  fileBytes l-
  -1 stores wantedList~ l= prefixState~ 0 lt <-? //
  prefixLimit~ :end# :end~ :start~ sub :length#
  {An empty list needs an explicit clear.} //
  :length~ prefixState~ add 0 eq <-? //
  :end~ stores wantedList~ l= :length~ stores l } cacheList$
{An unknown prefix can still be cleared on the selected path.
 Link the read now and require an exact length when replay reaches it.} //
{ stores wantedList~ :address [l] :address~ 0 eq cacheList.? // } listEvidence$

{ iteratorAt~ 2 add :at# bounds :at~ :start [l] :at;
  bounds :at~ :stop [l] :at;
  :start~ frameRead# :stop~ frameStop#
  {Include the increment in the linked body and its skip distance.} //
  appendBody. frameEntry~ bounds :at~ l=
  bounds iteratorAt~ :index [l]
  advancePointTag~ frames l :index~ frames l
  frameEntry~ inc :limit# frames :end #l :end~ frames :limit~ l= } queueIterator$

{ iteratorAt; bounds iteratorAt~ :list [l]
  :list~ prefixSlots~ ge <-? //
  :list~ wantedList# listEvidence.
  iteratorAt; iteratorAt~ 4 add :cache#
  bounds :cache~ :entry [l] :entry~ 0 eq queueIterator.? //
  iteratorPointTag~ frames traceAt~ l= iteratorAt~ frames traceValueAt~ l=
  1 linkedIterator# } linkIterator$
{ iteratorAt~ iteratorEnd~ eq <-? //
  chargeProof. bounds iteratorAt~ :owner [l]
  :owner~ savedValue~ eq linkIterator.? //
  :owner~ savedValue~ eq <-? //
  iteratorAt~ iteratorFields~ add iteratorAt# findIterator.. } findIterator$
{ 0 iteratorAt# 0 linkedIterator#
  findIterator.
  linkedIterator~ 0 eq unprovedStep.? // } traceIterator$

{ callCount~ 0 gt <-? //
  callCount~ optionalValue~ eq <-? //
  callCount~ composedLine~ eq unprovedStep.! // } requireNumericResult$
{ savedValue~ argument# findScript.
  scriptFound~ 0 eq traceIterator.? //
  scriptFound~ 0 eq <-? //
  completeCoverage~ 0 eq <-? //
  callArity~ 1 lt unprovedStep.? //
  {A fixed prefix and an optional tail use ordinary slots.
   The consumer reads the presence flag before selecting the tail.} //
  requireNumericResult.
  completeCoverage~ 0 eq <-? //
  declared~ 2 sub frameCache#
  limits frameCache~ :cached [l] :cached~ frameEntry#
  frameEntry~ 0 eq queueFrame.? //
  frameCallTag~ frames traceAt~ l= frameEntry~ frames traceValueAt~ l= } traceInvocation$
{ loadTag~ frames traceAt~ l= } traceParameter$
{ storeTag~ frames traceAt~ l= } traceMemory$
{Only a zero target returns. A named guarded script may change
 arbitrary state. Never treat it as a return from a numeric frame.} //
{ traceAt~ queuedFrom~ lt unprovedStep.? //
  savedValue~ 0 eq unprovedStep.! // } traceReturn$
{ savedValue~ commandBase~ add lawOp#
  lawOp~ commentOp~ eq <-? //
  classifyOperator.
  arithmeticOp~ comparisonOp~ add :recognized#
  :recognized~ 0 eq unprovedStep.? // } traceCommand$
{Keep the source identity until replay. Even a known length can
 be stale after a write on the selected path.} //
{ traceAt~ 4 add :command# frames :end #l :command~ :end~ ge <-? //
  traceAt~ 2 add :second# frames :second~ :name [l]
  :name~ nameTag~ eq <-! //
  frames :command~ :tag [l] :tag~ commandTag~ eq <-! //
  :command~ inc :field# frames :field~ :op [l]
  :op~ commandBase~ add lengthOp~ eq <-! //
  savedValue~ prefixSlots~ ge <-? //
  savedValue~ wantedList# listEvidence.
  listLengthTag~ frames traceAt~ l=
  storeTag~ frames :second~ l=
  commentOp~ commandBase~ sub :comment# :comment~ frames :field~ l=
  1 linkedList# } knownLength$

{In the proof copy, turn the list name into a no-op and the final
 command into a typed write to that resolved list. Evaluate the value
 and any index normally. The executable keeps the original writes.} //
{ commandTag~ frames traceAt~ l=
  commentOp~ commandBase~ sub :comment# :comment~ frames traceValueAt~ l=
  writeKind~ frames writeAt~ l= writeAt~ inc :operand#
  savedValue~ frames :operand~ l= 1 linkedList# } linkWrite$
{ writeAt~ inc :at# frames :at~ :id [l]
  :id~ commandBase~ add :op#
  appendPointTag~ writeKind# :op~ appendOp~ eq linkWrite.? //
  clearPointTag~ writeKind# :op~ clearOp~ eq linkWrite.? // } resizeTrace$
{ writeAt~ 2 add writeAt# writeAt~ traceLimit~ ge <-? //
  frames writeAt~ :tag [l] :tag~ commandTag~ eq <-! //
  writeAt~ inc :at# frames :at~ :id [l]
  replacePointTag~ writeKind# :id~ commandBase~ add writeOp~ eq linkWrite.? // } indexedTrace$
{ savedValue~ prefixSlots~ ge <-? //
  traceAt~ 2 add writeAt# frames traceLimit #l writeAt~ traceLimit~ ge <-? //
  frames writeAt~ :tag [l]
  :tag~ commandTag~ eq resizeTrace.? //
  :tag~ literalTag~ eq indexedTrace.? //
  :tag~ loadTag~ eq indexedTrace.? // } traceWrite$
{ 0 linkedList# knownLength.
  linkedList~ 0 eq traceWrite.? //
  linkedList~ 0 eq unprovedStep.? // } traceList$
{ savedKind~ frameBodyTag~ eq <-? //
  savedKind~ advancePointTag~ eq <-? //
  savedKind~ appendPointTag~ eq <-? //
  savedKind~ replacePointTag~ eq <-? //
  savedKind~ clearPointTag~ eq <-? //
  savedKind~ nameTag~ eq traceList.? //
  savedKind~ nameTag~ eq <-? //
  savedKind~ lineConditionTag~ eq <-? //
  savedKind~ freshTag~ eq <-? //
  savedKind~ branchTag~ eq <-? //
  savedKind~ alternativeTag~ eq <-? //
  savedKind~ joinTag~ eq <-? //
  savedKind~ yesTag~ eq traceReturn.? //
  savedKind~ yesTag~ eq <-? //
  savedKind~ noTag~ eq traceReturn.? //
  savedKind~ noTag~ eq <-? //
  savedKind~ callTag~ eq traceInvocation.? //
  savedKind~ callTag~ eq <-? //
  savedKind~ commandTag~ eq traceCommand.? //
  savedKind~ commandTag~ eq <-? //
  checkEffect. conditionStable~ 0 eq unprovedStep.? //
  savedKind~ popTag~ eq traceParameter.? //
  savedKind~ parameterTag~ eq traceParameter.? //
  savedKind~ memoryTag~ eq traceMemory.? // } checkStep$
{A guarded return can bypass a list fold or an effectful call.
 Mark that record in the copied body. Reaching it on even one
 tuple keeps this and all subsequent comparisons live.} //
{ traceAt~ queuedFrom~ lt <-? //
  unknownEffectTag~ frames traceAt~ l=
  1 completeCoverage# 1 conditionStable# } deferEffect$
{The queue grows only on a first call. Walk newly appended
 bodies in the same pass, without expanding repeated calls.} //
{ completeCoverage~ 0 eq <-? //
  frames :end #l traceAt~ :end~ eq <-? //
  traceAt~ inc traceValueAt#
  frames traceAt~ savedKind [l] frames traceValueAt~ savedValue [l]
  checkStep. completeCoverage~ 0 eq deferEffect.? //
  traceValueAt~ inc traceAt# linkTrace.. } linkTrace$
{ traceAt~ traceStop~ eq <-? //
  traceAt~ 0 lt badLaw.? //
  kinds traceAt~ savedKind [l] arguments traceAt~ savedValue [l]
  savedValue~ fileBytes l savedKind~ fileBytes l
  bodies traceAt~ :prior [l] :prior~ traceAt# traceChain.. } traceChain$
{ traceSize~ 0 eq <-? //
  traceSize~ dec traceSize# fileBytes traceSize~ :cell [l]
  :cell~ frames l appendTrace.. } appendTrace$
{ fileBytes l- 0 proofSlots#
  completeCoverage~ 0 eq <-? //
  lastRecord~ traceAt# choiceJoin~ traceStop# traceChain.
  trueTail~ traceAt# trueStart~ traceStop# traceChain.
  frames traceAt #l fileBytes traceSize #l appendTrace.
  frames queuedFrom #l fileBytes l- 1 conditionStable# linkTrace. } traceChoice$

{ pendingArms~ 0 == <-? //
  advanceScope. finishLawArms.. } finishLawArms$
{ cursor~ nextCall~ == <-? //
  finished~ 1 == badLaw.? //
  cursor~ nextCall~ >> badLaw.? //
  advanceScope. readContinuation.. } readContinuation$
{ cursor~ :resume# 0 nextSite# findSite. :resume~ cursor# } lookForSite$
{A nested quotation appends temporary scope records between two
 proof segments. Both replay and the final writer scan must resume
 after the entire block, even when it contains operand tag values.} //
{ frames :top #l :top~ entryEnd~ eq <-? //
  entryEnd~ inc :destination#
  :destination~ :top~ ge badLaw.? //
  scratchTag~ frames entryEnd~ l= :top~ frames :destination~ l= } linkSegments$
{ selectLawValue. finishLawArms. lookForSite.
  nextSite~ 0 == <-? //
  readContinuation. readLine. lineCells~ 0 == badLaw.! //
  linkSegments. anotherSite. traceChoice. } chooseLawValue$
{ lawOutput. skipLaw. lookForSite.
  nextSite~ 1 == anotherSite.? //
  nextSite~ 0 == exposeAnswer.? // } printLawValue$
{ lawEntry. skipLaw. 0 selectsValue# inspectLawChoice.
  selectsValue~ :choice# :choice~ 1 == chooseLawValue.? //
  :choice~ 0 == printLawValue.? //
  nextSite~ 0 == <-? //
  readSite.. } readSite$



{ nesting~ 0 == badLaw.! //
  frameAt~ 0 == badLaw.! //
  initialLists.
  readLine. lineCells~ 0 == badLaw.! //
  fileBytes l- fetch. left~ pos# sourceLength~ length#
  0 explicitLocal# 0 readingEntry# 0 returnTop# 0 returnDepth#
  1 hasLaws# needCount. limits firstSignature #l
  frames firstBodyRecord #l
  1 readingScript# 0 scriptAnswer# lawScripts. 0 readingScript#
  scriptAnswer~ 0 == badLaw.? //
  clauseFrom~ 1 - =~ pos# limits firstRegion #l
  fresh. assigned~ answerSlot# regions. newestPromise~ 0 lt badLaw.? //
  limits regionEnd #l regionEnd~ sitesEnd# frames entryFrom #l
  {An entry calls the root script. Its sixteen levels include the root.} //
  16 returnLimit# 1 readingEntry# 1 completeCoverage# 0 owner# -1 lawStart#
  startClause. readSite. fileBytes l- stores l- bounds l-
  walkScopes. } compileLaws$

{Walk back from the first declaration to its group of literal
 scripts. The normal reader handles everything on either side.
 A comment between two definitions is part of the same group.} //
{ cursor~ 1 - =~ cursor# fetch. } previousToken$
{ cursor~ scopeStart~ <<= <-? //
  previousToken. 0 comment# width~ 2 == commentCheck.? //
  last~ dollar~ == <-? //
  comment~ 1 == <-? //
  lawStart~ 0 >>= <-? //
  previousTokenInLaw.. } previousTokenInLaw$
{ 1 isScript# } markScript$
{ cursor~ lawStart# } startGroup$
{ previousTokenInLaw. cursor~ scopeStart~ <<= <-? //
  0 isScript# last~ dollar~ == markScript.? //
  isScript~ comment~ + =~ :pair# :pair~ 0 == <-? //
  previousToken. first~ openBrace~ == <-! //
  isScript~ 1 == startGroup.? //
  findGroup.. } findGroup$
{ cursor~ scopeStart# detectLaw.
  cursor~ count~ << findGroup.? //
  scopeStart~ cursor# } locateLaw$
{ beginScopes. locateLaw. walkMode~ 1 eq prepareWalk.? // walkScopes.
  lawStart~ 0 >>= compileLaws.? //
  openPasses~ 0 gt unresolved.? //
  walkMode~ walkUsed~ eq badWalk.! //
  endCell~ rootRecords# checkSelectors. scripts l- known l- arrays l- } scopedSource$
{ 0 pos# sourceLength~ length# 0 nested# 0 started#
  collect. detectLaw. walkMode~ 1 eq useScopes.? //
  cursor~ count~ << useScopes.? //
  scoped~ 1 == <-? //
  0 cursor# ordinaryRecords. } readPlainProgram$

{ loadVocabulary. 0 argumentCountSlot# 0 ordinalSlot# 0 hasLaws# 0 programStart# 0 modulesEnabled# 0 coreEnabled# 0 mathEnabled# 0 lineEnabled# -2 listHelper# -3 listFrame#
  -1 returnedLine# -1 variableLine# -2 nonemptyLine# -3 optionalValue# -4 composedLine# -5 mixedExits#
  importWords.
  {The standard library prelude selects static using clauses.} //
  chars keyword #l 115 116 100 47 109 111 100 117 108 101 115 46 115 46 chars l
  0 walkMode# 0 walkUsed# 0 unusedHistogram#
  0 pos# sourceLength~ length# preludeToken. tokenRange. 14 wordSize# keywordMatch.
  matchedWord~ 1 == enableModules.? //
  chars keyword #l 115 116 100 47 99 111 114 101 46 115 46 chars l
  keyword~ coreMarker# 11 wordSize# keywordMatch. matchedWord~ 1 == enableCore.? //
  chars keyword #l 115 116 100 47 109 97 116 104 46 115 46 chars l
  11 wordSize# keywordMatch. matchedWord~ 1 == enableMath.? //
  chars keyword #l 115 116 100 47 108 105 110 101 46 115 46 chars l
  11 wordSize# keywordMatch. matchedWord~ 1 == enableLine.? //
  -1 realLists# -1 realHead# -1 scaleHead# -1 laneScale# -1 templateHead# -1 valueHead# -1 checkedKeys# 0 inLane# 0 directTest#
  hasReplacements~ 1 eq useScopes.? //
  -1 lawStart# -1 lawBranch# lawNames. forkWords. 0 inspectAt# inspectSource.
  scoped~ 0 == readPlainProgram.? //
  starts l- ends l- scoped~ 1 == scopedSource.? // } readProgram$

{Both input protocols resolve the complete source before linking.} //
{ 0 hasReplacements# ordinaryContinuation. 0 remaining# 0 offsetInSource# validateSource.
  remaining~ 0 == invalid.! //
  readProgram. laneScale~ 0 ge badFork.? // compileImage. checkKeys. 0 writerIndex# checkWriters. } buildProgram$
