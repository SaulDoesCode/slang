{Literal byte walks share the ordinary scanner, binding slots and
 linker. The five leading list declarations describe sparse rows.
 Build a transition byte for each state and input class.
 The high bit marks a stop, leaving seven or fifteen destination bits.} //
{ {invalid byte walk} > 2 <-- } badWalk$
{ cursor~ count~ ge badWalk.? //
  fetch. } walkToken$
{ walkToken. 0 kind# 0 explicitLocal# classify.
  explicitLocal~ 0 eq badWalk.! // } walkOperand$
{ walkOperand. kind~ nameTag~ eq badWalk.! //
  argument~ walkName# cursor; } walkSymbol$
{ 0 listEnd# first~ escape~ eq <-! //
  width~ 2 eq <-! //
  last~ 108 eq {1} {0} if listEnd# } escapedAppend$
{ walkToken. escapedAppend. listEnd~ 1 eq <-? //
  cursor; findAppend.. } findAppend$
{ cursor~ walkFrom# findAppend.
  cursor~ walkFrom~ sub dec walkWidth# walkWidth~ 1 lt badWalk.? //
  cursor~ dec cursor# walkSymbol. cursor; } walkColumn$
{ cursor~ columnEnd~ eq <-? //
  fetch. 0 kind# left~ digitPos# parseNumber.
  kind~ literalTag~ eq badWalk.! //
  argument~ 0 lt badWalk.? //
  argument~ columnLimit~ ge badWalk.? //
  argument~ fileBytes l cursor; numericColumn.. } numericColumn$
{ walkColumn. cursor~ :next# walkFrom~ cursor#
  walkFrom~ walkWidth~ add columnEnd#
  numericColumn. :next~ cursor# } walkNumbers$
{ walkWidth~ walkStates~ eq badWalk.! // } stateWidth$
{ walkName~ rowNames~ eq badWalk.? //
  walkName~ baseNames~ eq badWalk.? //
  walkName~ edgeNames~ eq badWalk.? //
  walkName~ parentNames~ eq badWalk.? //
  walkName~ stopNames~ eq badWalk.? // } distinctName$

{ fileBytes l- walkColumn. walkFrom~ labelRows# walkWidth~ walkStates#
  walkStates~ 32768 gt badWalk.? //
  walkStates~ 128 gt {32768} {128} if stopMask#
  walkName~ rowNames# 0 baseNames# 0 edgeNames# 0 parentNames# 0 stopNames#
  capacity~ columnLimit# walkNumbers. stateWidth. distinctName. walkName~ baseNames#
  fileBytes edgeStart #l walkStates~ columnLimit# walkNumbers.
  distinctName. walkName~ edgeNames# walkWidth~ edgeCount#
  fileBytes parentStart #l walkNumbers. stateWidth. distinctName. walkName~ parentNames#
  fileBytes stopStart #l 2 columnLimit# walkNumbers. stateWidth. distinctName. walkName~ stopNames#
  fileBytes orderFlags #l } readColumns$

{ hexDigit~ 65 lt badWalk.? //
  hexDigit~ 70 le <-? //
  hexDigit~ 97 lt badWalk.? //
  hexDigit~ 102 gt badWalk.? //
  hexDigit~ 32 sub hexDigit# } letterDigit$
{ letterDigit. hexDigit~ 65 sub 10 add hexValue# } hexLetter$
{ hexAt~ dec hexAt# chars hexAt~ :raw [l] :raw~ hexDigit#
  hexDigit~ zero~ lt badWalk.? //
  hexDigit~ zero~ sub hexValue#
  hexDigit~ nine~ gt hexLetter.? // } previousDigit$
{ stopStart~ successor~ add :at# fileBytes :at~ :stop [l]
  :stop~ stopMask~ mul successor~ add packedState# } packSuccessor$
{Apply explicit edges backwards. The first occurrence of a
 duplicate byte wins, as in the sparse Slang planner.} //
{ hexAt~ left~ eq <-? //
  previousDigit. hexValue~ :low# previousDigit.
  hexValue~ 16 mul :low~ add columnStart~ add :field#
  fileBytes :field~ :column [l] rowAddress~ :column~ add :at#
  edgeAt~ dec edgeAt# fileBytes edgeAt~ :next [l]
  :next~ successor# packSuccessor. packedState~ chars :at~ l=
  overlayEdges.. } overlayEdges$
{ first~ openBrace~ eq <-! //
  left; right~ dec right# } unwrapRow$
{ labelRows~ rowIndex~ add cursor# fetch. unwrapRow.
  right~ left~ sub :width# :width~ 2 mod 0 eq badWalk.! //
  :width~ 512 gt badWalk.? //
  fileBytes rowIndex~ :base [l] :base~ 2 mul :width~ add edgeCount~ 2 mul gt badWalk.? //
  :base~ edgeStart~ add edgeAt# right~ hexAt# } rowBounds$
{Mark the alphabet before assigning any column numbers.} //
{ orderByte~ 256 eq <-? //
  0 fileBytes l orderByte; reserveAlphabet.. } reserveAlphabet$
{ hexAt~ left~ eq <-? //
  previousDigit. hexValue~ :low# previousDigit.
  hexValue~ 16 mul :low~ add orderFlags~ add :flag#
  1 fileBytes :flag~ l= edgeAt; markLabels.. } markLabels$
{ rowIndex~ walkStates~ eq <-? //
  rowBounds. markLabels. edgeAt~ fileBytes l rowIndex; scanLabels.. } scanLabels$
{ orderByte~ 256 eq <-? //
  columnStart~ orderByte~ add :at# fileBytes :at~ :column [l]
  :column~ chars l orderByte; keepColumns.. } keepColumns$

{ copyColumn~ walkStride~ eq <-? //
  parentAddress~ copyColumn~ add :from# chars :from~ :cell [l]
  rowAddress~ copyColumn~ add :to# :cell~ chars :to~ l=
  copyColumn; inheritBytes.. } inheritBytes$
{ parentStart~ rowIndex~ add :field# fileBytes :field~ :parent [l]
  :parent~ walkStride~ mul walkTable~ add parentAddress#
  0 copyColumn# inheritBytes. } inheritParent$
{ walkVisit~ walkStates~ eq <-? //
  queueStart~ walkVisit~ add :at# fileBytes :at~ :state [l]
  :state~ rowIndex# rowIndex~ walkStride~ mul walkTable~ add rowAddress#
  rowIndex~ 0 gt inheritParent.? //
  rowBounds. edgeEnds~ rowIndex~ add :end# fileBytes :end~ :edge [l]
  :edge~ edgeAt# overlayEdges. walkVisit; buildRows.. } buildRows$
{ initialCells~ 0 eq <-? //
  packedState~ chars l
  initialCells~ dec initialCells# reserveCells.. } reserveCells$
{ readColumns. cursor~ :resume#
  0 orderByte# reserveAlphabet. fileBytes edgeEnds #l 0 rowIndex# scanLabels. orderWalk.
  chars walkClasses #l
  walkClasses~ 256 add orderCells~ add 32 add capacity~ gt badWalk.? //
  0 orderByte# keepColumns. chars walkTable #l
  orderCells~ initialCells# 0 successor# packSuccessor. reserveCells.
  0 walkVisit# buildRows. fileBytes l- :resume~ cursor# } planWalk$

{The scope reader keeps the same spans for the table prefix and
 the executable statements. Skip only complete brace comments.} //
{ walkToken. first~ openBrace~ eq <-! //
  cursor~ inc count~ ge <-? //
  cursor; fetch. 0 comment# width~ 2 eq commentCheck.? //
  cursor~ dec cursor# comment~ 0 eq <-? //
  cursor~ 2 add cursor# skipWalkComments.. } skipWalkComments$
{ walkSymbol. distinctName. walkName~ walkInput#
  walkOperand. kind~ commandTag~ eq badWalk.! //
  argument~ commandBase~ add inputOp~ eq badWalk.! //
  cursor; } walkLine$
{ hexAt~ left~ eq <-? //
  previousDigit. hexValue~ :low# previousDigit.
  hexValue~ 16 mul :low~ add walkClasses~ add :at#
  chars :at~ :column [l] :column~ chars l
  literalBytes; literalOctets.. } literalOctets$
{ 1 fixedInput# cursor~ dec cursor# fetch. unwrapRow.
  right~ left~ sub 2 mod 0 eq badWalk.! //
  chars literalStart #l literalStart~ right~ add left~ sub 32 add capacity~ gt badWalk.? //
  right~ hexAt# 0 literalBytes# literalOctets.
  cursor; fetch. shorten. 0 explicitLocal# intern.
  explicitLocal~ 1 eq badWalk.? //
  argument~ walkName# distinctName. walkName~ walkInput# cursor; } fixedWalk$
{Additional numeric lists use the ordinary list records. Their
 cells stay mutable and need no special treatment in a walk.} //
{ walkOperand. kind~ literalTag~ eq <-! //
  saveRecord. cursor; walkValues.. } walkValues$
{ walkValues.
  kind~ nameTag~ eq badWalk.! //
  argument~ walkName# distinctName. saveRecord.
  cursor; walkToken. escapedAppend. listEnd~ 1 eq badWalk.! //
  commandTag~ kind# appendOp~ commandBase~ sub argument# saveRecord. cursor; } walkList$
{ skipWalkComments. cursor; walkToken.
  last~ atSign~ eq fixedWalk.? //
  fixedInput~ 1 eq <-? //
  first~ less~ eq {1} {0} if :line#
  cursor~ dec cursor#
  :line~ 1 eq walkLine.? //
  :line~ 1 eq <-? //
  walkList. walkInputs.. } walkInputs$
{ lawStart~ 0 ge badWalk.? //
  skipWalkComments. planWalk. 0 fixedInput# walkInputs.

  {The reader recognizes byte_walk and the guarded exit by spelling.} //
  chars walkKeyword #l 92 98 121 116 101 95 119 97 108 107 chars l
  chars histogramKeyword #l 98 121 116 101 95 104 105 115 116 chars l
  chars unlessExit #l 60 45 45 33 chars l } prepareWalk$

{ walkSymbol. walkName~ expectedName~ eq badWalk.! //
  resolve. assigned~ 0 gt badWalk.? // } matchTable$
{ walkOperand. kind~ loadTag~ eq badWalk.! //
  applyBindings. argument~ walkSlot# cursor; } walkSource$
{ walkSymbol. implicit. argument~ walkSlot~ eq badWalk.! // } sameDestination$
{ argument~ 0 lt badWalk.? //
  argument~ 255 gt badWalk.? //
  argument~ failureStatus# cursor; walkToken. unlessExit~ keyword# 4 wordSize# tokenIs.
  matchedWord~ 1 eq badWalk.! // } walkCode$
{ applyBindings. argument~ 0 eq badWalk.? //
  guardedScript. -1 argument~ sub failureStatus# } walkHandler$
{The next statement may ignore the result. Encode a checked
 exit as its status, a named handler below -1 and no guard as -1.} //
{ walkOperand. kind~ literalTag~ eq walkCode.? //
  kind~ noTag~ eq walkHandler.? //
  failureStatus~ -1 eq <-? //
  cursor; walkOperand. kind~ commandTag~ eq badWalk.! //
  argument~ commandBase~ add commentOp~ eq badWalk.! //
  cursor; } walkFailure$

{ fetch. first~ quoteChar# left~ inc inner# right~ dec limit# literal.
  kind~ interpolateTag~ eq badWalk.! //
  applyBindings. argument~ walkInput~ eq badWalk.! //
  cursor; } matchInput$
{ -1 failureStatus# cursor~ count~ lt walkFailure.? //
  chars :site #l :site~ 3 add capacity~ gt badWalk.? //
  walkPosition~ chars l walkState~ chars l failureStatus~ chars l
  walkStepTag~ kind# :site~ argument# saveRecord.
  1 handled# } saveWalk$
{ owner~ 0 eq badWalk.? //
  arity~ 0 gt badWalk.? //
  matchInput. walkSource. walkSlot~ walkPosition#
  walkSource. walkSlot~ walkState#
  walkPosition~ walkState~ eq badWalk.? //
  rowNames~ expectedName# matchTable.
  baseNames~ expectedName# matchTable.
  edgeNames~ expectedName# matchTable.
  parentNames~ expectedName# matchTable.
  stopNames~ expectedName# matchTable.
  walkPosition~ walkSlot# sameDestination.
  walkState~ walkSlot# sameDestination.
  cursor; saveWalk. 1 walkUsed# } walkCall$
{When only the status of byte_hist is observed, validation of
 the same line already supplies it. Reject every use of the text
 destination in symbolCheck, even in code preceding the check.
 Slot zero cannot denote a cursor.} //
{ owner~ 0 eq badWalk.! //
  fixedInput~ 1 eq badWalk.? //
  unusedHistogram~ 0 eq badWalk.! //
  matchInput. walkSymbol. distinctName. walkName~ walkInput~ eq badWalk.? //
  walkName~ unusedHistogram# cursor;
  0 walkPosition# 0 walkState# saveWalk. } histogramCheck$
{ cursor~ 2 add :command# :command~ count~ ge <-? //
  cursor~ :saved# :command~ cursor# fetch. histogramKeyword~ keyword# 9 wordSize# tokenIs.
  :saved~ cursor# fetch. matchedWord~ 1 eq histogramCheck.? // } tryHistogram$
{ first~ openBrace~ eq <-! //
  tryHistogram. handled~ 1 eq <-? //
  cursor~ 10 add :command# :command~ count~ ge <-? //
  cursor~ :saved# :command~ cursor# fetch. walkKeyword~ keyword# 10 wordSize# tokenIs.
  :saved~ cursor# fetch. matchedWord~ 1 eq walkCall.? // } tryWalk$
{ first~ escape~ eq <-! //
  escapedAppend. listEnd~ 1 eq {1} {walkMode~} if walkMode# } detectWalk$
