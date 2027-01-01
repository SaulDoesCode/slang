{Literal byte walks share the ordinary scanner, binding slots and
 linker. The five leading list declarations describe sparse rows.
 Build a dense transition byte for each state and input octet.
 The high bit marks a stop, leaving seven bits for the next state.} //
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
  argument~ columnLimit~ ge badWalk.? //
  argument~ fileBytes l cursor; numericColumn.. } numericColumn$
{ walkColumn. cursor~ :next# walkFrom~ cursor#
  walkFrom~ walkWidth~ add columnEnd#
  numericColumn. :next~ cursor# } walkNumbers$
{ walkWidth~ walkStates~ eq badWalk.! // } stateWidth$
{ walkName~ rowNames~ eq {1} {0} if tableName#
  walkName~ baseNames~ eq {1} {tableName~} if tableName#
  walkName~ edgeNames~ eq {1} {tableName~} if tableName#
  walkName~ parentNames~ eq {1} {tableName~} if tableName#
  walkName~ stopNames~ eq {1} {tableName~} if tableName# } isTable$
{ isTable. tableName~ 1 eq badWalk.? // } distinctName$
{ fileBytes l- walkColumn. walkFrom~ labelRows# walkWidth~ walkStates#
  walkStates~ stopMask~ gt badWalk.? //
  walkName~ rowNames# 0 baseNames# 0 edgeNames# 0 parentNames# 0 stopNames#
  capacity~ columnLimit# walkNumbers. stateWidth. distinctName. walkName~ baseNames#
  fileBytes edgeStart #l walkStates~ columnLimit# walkNumbers.
  distinctName. walkName~ edgeNames# walkWidth~ edgeCount#
  fileBytes parentStart #l walkNumbers. stateWidth. distinctName. walkName~ parentNames#
  fileBytes stopStart #l 2 columnLimit# walkNumbers. stateWidth. distinctName. walkName~ stopNames#
  fileBytes parentStart~ :root [l] :root~ 0 eq badWalk.! //
  fileBytes readyStart #l } readColumns$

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
  hexValue~ 16 mul :low~ add rowAddress~ add :at#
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
{ hexAt~ left~ eq <-? //
  hexAt~ 2 sub hexAt# edgeAt; countEdges.. } countEdges$
{ copyColumn~ 256 eq <-? //
  parentAddress~ copyColumn~ add :from# chars :from~ :cell [l]
  rowAddress~ copyColumn~ add :to# :cell~ chars :to~ l=
  copyColumn; inheritBytes.. } inheritBytes$
{ parentStart~ rowIndex~ add :field# fileBytes :field~ :parent [l]
  readyStart~ :parent~ add :flag# fileBytes :flag~ :done [l]
  :done~ 0 eq <-? //
  :parent~ 256 mul walkTable~ add parentAddress#
  0 copyColumn# inheritBytes. 1 canBuild# } inheritParent$
{ readyStart~ rowIndex~ add :flag# fileBytes :flag~ :done [l]
  :done~ 1 eq <-? //
  rowIndex~ 256 mul walkTable~ add rowAddress#
  rowIndex~ 0 eq {1} {0} if canBuild#
  rowIndex~ 0 gt inheritParent.? //
  canBuild~ 0 eq <-? //
  rowBounds. countEdges. right~ hexAt# overlayEdges.
  1 fileBytes :flag~ l= readyRows; } buildRow$
{ rowIndex~ walkStates~ eq <-? //
  buildRow. rowIndex; buildRows.. } buildRows$
{ readyRows~ :before# 0 rowIndex# buildRows.
  readyRows~ walkStates~ eq <-? //
  readyRows~ :before~ eq badWalk.? //
  finishRows.. } finishRows$
{ rowIndex~ walkStates~ eq <-? //
  0 fileBytes l rowIndex; reserveRows.. } reserveRows$
{ initialCells~ 0 eq <-? //
  packedState~ chars l
  initialCells~ dec initialCells# reserveCells.. } reserveCells$
{ 128 stopMask# readColumns. cursor~ :resume# 0 rowIndex# reserveRows.
  chars walkTable #l walkStates~ 256 mul initialCells#
  walkTable~ initialCells~ add 32 add capacity~ gt badWalk.? //
  0 successor# packSuccessor. reserveCells.
  0 readyRows# finishRows. fileBytes l- :resume~ cursor# } planWalk$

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
  hexValue~ 16 mul :low~ add :byte# :byte~ chars l
  literalBytes; literalOctets.. } literalOctets$
{ 1 fixedInput# cursor~ dec cursor# fetch. unwrapRow.
  right~ left~ sub 2 mod 0 eq badWalk.! //
  chars literalStart #l literalStart~ right~ add left~ sub 32 add capacity~ gt badWalk.? //
  right~ hexAt# 0 literalBytes# literalOctets.
  cursor; fetch. shorten. 0 explicitLocal# intern.
  explicitLocal~ 1 eq badWalk.? //
  argument~ walkName# distinctName. walkName~ walkInput# cursor; } fixedWalk$
{ cursor~ dec cursor# walkLine. } readWalkLine$
{ lawStart~ 0 ge badWalk.? //
  skipWalkComments. planWalk.
  cursor; walkToken. 0 fixedInput#
  last~ atSign~ eq fixedWalk.? //
  fixedInput~ 0 eq readWalkLine.? //
  {The reader recognizes byte_walk and the guarded exit by spelling.} //
  chars walkKeyword #l 92 98 121 116 101 95 119 97 108 107 chars l
  chars unlessExit #l 60 45 45 33 chars l } prepareWalk$

{ walkSymbol. walkName~ expectedName~ eq badWalk.! //
  resolve. assigned~ 0 gt badWalk.? // } matchTable$
{ walkOperand. kind~ loadTag~ eq badWalk.! //
  applyBindings. argument~ walkSlot# cursor; } walkSource$
{ walkSymbol. implicit. argument~ walkSlot~ eq badWalk.! // } sameDestination$
{ walkOperand. kind~ literalTag~ eq badWalk.! //
  argument~ 0 lt badWalk.? //
  argument~ 255 gt badWalk.? //
  argument~ failureStatus# cursor; walkToken. unlessExit~ keyword# 4 wordSize# tokenIs.
  matchedWord~ 1 eq badWalk.! //
  cursor; walkOperand. kind~ commandTag~ eq badWalk.! //
  argument~ commandBase~ add commentOp~ eq badWalk.! //
  cursor; } walkFailure$
{ owner~ 0 eq badWalk.? //
  arity~ 0 gt badWalk.? //
  fetch. first~ quoteChar# left~ inc inner# right~ dec limit# literal.
  kind~ interpolateTag~ eq badWalk.! //
  applyBindings. argument~ walkInput~ eq badWalk.! //
  cursor; walkSource. walkSlot~ walkPosition#
  walkSource. walkSlot~ walkState#
  walkPosition~ walkState~ eq badWalk.? //
  rowNames~ expectedName# matchTable.
  baseNames~ expectedName# matchTable.
  edgeNames~ expectedName# matchTable.
  parentNames~ expectedName# matchTable.
  stopNames~ expectedName# matchTable.
  walkPosition~ walkSlot# sameDestination.
  walkState~ walkSlot# sameDestination.
  cursor; -1 failureStatus# cursor~ count~ lt walkFailure.? //
  chars :site #l :site~ 3 add capacity~ gt badWalk.? //
  walkPosition~ chars l walkState~ chars l failureStatus~ chars l
  walkStepTag~ kind# :site~ argument# saveRecord.
  1 walkUsed# 1 handled# } walkCall$
{ first~ openBrace~ eq <-! //
  cursor~ 10 add :command# :command~ count~ ge <-? //
  cursor~ :saved# :command~ cursor# fetch. walkKeyword~ keyword# 10 wordSize# tokenIs.
  :saved~ cursor# fetch. matchedWord~ 1 eq walkCall.? // } tryWalk$
{ first~ escape~ eq <-! //
  escapedAppend. listEnd~ 1 eq {1} {walkMode~} if walkMode# } detectWalk$
