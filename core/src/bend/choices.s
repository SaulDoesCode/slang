{ 1 arithmeticOp# } arithmeticWord$
{ 0 arithmeticOp# 0 comparisonOp#
  lawOp~ addOp~ == arithmeticWord.? //
  lawOp~ subtractOp~ == arithmeticWord.? //
  lawOp~ multiplyOp~ == arithmeticWord.? //
  lawOp~ remainderOp~ == arithmeticWord.? // } arithmeticOperator$
{ cursor; cursor~ count~ eq badFrame.? //
  fetch. 0 explicitLocal# 0 kind# } forkToken$

{A literal replacement can select arithmetic or a named numeric
 template. Each linked entry holds its predecessor, spelling,
 and three fields. Script declarations and replacement values
 have separate heads. Both share the existing signature arena.} //
{ {unresolved operator choice} > 2 <-- } badChoice$
{ entryAt~ 0 lt <-? //
  entryAt~ inc :at# limits :at~ :name [l]
  :name~ lookupName~ eq <-? //
  limits entryAt~ :older [l] :older~ entryAt# findChoice.. } findChoice$
{ templateHead~ entryAt# findChoice. } findTemplate$
{ valueHead~ entryAt# findChoice.
  entryAt~ 0 lt badChoice.? // } requireValue$
{ entryAt~ 2 add :at# limits :at~ :input [l] :input~ templateInput#
  :at; limits :at~ :operand [l] :operand~ templateOperand#
  :at; limits :at~ :key [l] :key~ templateKey# } readTemplate$
{ entryAt~ 2 add :at# limits :at~ :base [l] :base~ originalOp#
  :at; limits :at~ :other [l] :other~ guardedOp#
  :at; limits :at~ :flag [l] :flag~ decisionSlot# } readValue$
{ limits :entry #l valueHead~ limits l lookupName~ limits l
  originalOp~ limits l guardedOp~ limits l decisionSlot~ limits l
  :entry~ valueHead#
  lookupName~ indexes l
  limits :check #l checkedKeys~ limits l lookupName~ limits l
  :check~ checkedKeys# } saveValue$
{A memory binding can hide a replacement. Check all writers
 including scripts whose definitions come after a use.} //
{ checkedKeys~ 0 lt <-? //
  checkedKeys~ inc :at# limits :at~ :key [l] :key~ symbol#
  symbolCheck. roleRow. roles bankAt~ :storage [l]
  :storage~ 0 eq badChoice.! //
  limits checkedKeys~ :older [l] :older~ checkedKeys# checkKeys.. } checkKeys$

{Only exact quoted forms are specialized. A setter has no
 input and records one literal operation. A numeric template
 consumes the current line value or a named item captured in
 this fork. Single-call wrappers inherit a completed signature.} //
{ 0 explicitLocal# 0 kind# classify.
  explicitLocal~ 0 eq badChoice.! // } choiceClass$
{ skipspace. pos~ length~ eq badChoice.! // } endChoice$
{ first~ tilde~ eq badChoice.! //
  interpolation. explicitLocal~ 0 eq badChoice.! //
  argument~ templateKey# } readKey$
{ argument~ commandBase~ add lawOp# arithmeticOperator.
  arithmeticOp~ 1 eq badChoice.! //
  lawOp~ templateOperand# } literalOperator$
{ argument~ lookupName# findTemplate.
  entryAt~ 0 lt badChoice.? //
  readTemplate. templateInput~ 0 gt badChoice.! //
  -1 entryAt~ sub templateOperand# } literalScript$
{ coreToken. choiceClass.
  kind~ commandTag~ eq literalOperator.? //
  kind~ callTag~ eq literalScript.? //
  kind~ commandTag~ eq {1} {0} if :operator#
  kind~ callTag~ eq {1} {0} if :script#
  :operator~ :script~ add 1 eq badChoice.! //
  endChoice. } literalOption$
{ stem. explicitLocal~ 0 eq badChoice.! //
  argument~ :key# singleFrom~ pos# singleTo~ length# literalOption.
  :key~ templateKey# -1 templateInput# } readSetter$
{ argument~ templateInput# coreToken. choiceClass. } namedInput$
{ width~ 1 eq badChoice.! //
  singleFrom~ pos# singleTo~ length# 0 templateInput#
  coreToken. choiceClass. kind~ loadTag~ eq namedInput.? //
  kind~ literalTag~ eq badChoice.! //
  argument~ templateOperand# coreToken. readKey.
  coreToken. choiceClass. kind~ resultTag~ eq badChoice.! //
  endChoice. } readFormula$
{ lookupName~ argument# findScript. scriptFound~ 0 eq badChoice.! //
  findTemplate. entryAt~ 0 lt badChoice.! //
  limits :entry #l templateHead~ limits l lookupName~ limits l
  templateInput~ limits l templateOperand~ limits l templateKey~ limits l
  :entry~ templateHead# 1 handled# } saveTemplate$
{ quoteRange. nextspan. start~ length~ eq <-? //
  start~ left# pos~ right# bounds.
  last~ grave~ eq {1} {0} if :setter#
  first~ tilde~ eq {1} {0} if :formula#
  :setter~ :formula~ add 1 eq <-! //
  endChoice. :setter~ 1 eq readSetter.? //
  :formula~ 1 eq readFormula.? //
  definitionName~ lookupName# saveTemplate. } quotedTemplate$
{A dotted call with one value is repetition. Only a pass can
 carry that value to the next script as its arithmetic input.} //
{ 2 lineCells# requirePass. } singleInput$
{ templateHead~ 0 lt <-? //
  last~ dot~ eq <-! //
  skipspace. pos~ length~ eq <-! //
  choiceClass. argument~ lookupName# findTemplate.
  entryAt~ 0 lt <-? //
  readTemplate. templateInput~ 0 eq singleInput.? //
  definitionName~ lookupName# saveTemplate. } aliasTemplate$
{ stem. explicitLocal~ 0 eq badChoice.! //
  argument~ definitionName# argument~ lookupName# findTemplate.
  entryAt~ 0 lt badChoice.! //
  bodyFrom~ pos# bodyTo~ length# nextspan. start~ length~ eq <-? //
  start~ left# pos~ right# bounds.
  first~ openBrace~ eq {1} {0} if :quoted#
  :quoted~ 1 eq quotedTemplate.? //
  :quoted~ 0 eq aliasTemplate.? // } inspectTemplate$

{Emit the same records into an iterator or an ordinary caller.
 A guard stores its result at the original comparison. Arithmetic
 runs only at the use site, so an inactive arm cannot overflow.} //
{ inLane~ 1 eq recordPair.? //
  inLane~ 0 eq saveRecord.? // } choiceRecord$
{ literalTag~ kind# choiceNumber~ argument# choiceRecord. } choiceLiteral$
{ loadTag~ kind# choiceSource~ argument# choiceRecord. } choiceLoad$
{ storeTag~ kind# choiceTarget~ argument# choiceRecord. } choiceStore$
{ commandTag~ kind# choiceOp~ commandBase~ sub argument# choiceRecord. } choiceCommand$
{ branchTag~ kind# choiceTarget~ argument# choiceRecord. } openChoice$
{ alternativeTag~ kind# choiceTarget~ argument# choiceRecord. } otherChoice$
{ joinTag~ kind# choiceTarget~ argument# choiceRecord. } closeChoice$
{ templateKey~ lookupName# templateOperand~ originalOp#
  0 guardedOp# 0 decisionSlot# saveValue. } installOption$
{ readSetter. installOption. 1 handled# } installLiteral$
{ owner~ 0 eq <-! //
  libraryTop~ 0 eq <-! //
  cursor~ inc count~ ge <-? //
  left~ inc bodyFrom# right~ dec bodyTo#
  cursor; fetch. 0 explicitLocal#
  last~ dollar~ eq {1} {0} if :definition#
  last~ grave~ eq {1} {0} if :literal#
  :definition~ 1 eq inspectTemplate.? //
  bodyFrom~ singleFrom# bodyTo~ singleTo#
  :literal~ 1 eq installLiteral.? //
  handled~ 1 eq cursor;? //
  handled~ 1 eq <-? //
  cursor~ dec cursor# fetch. 0 explicitLocal# 0 kind# } choiceQuote$
{ templateInput~ -1 eq badChoice.! //
  templateKey~ lookupName# requireValue. readValue.
  decisionSlot~ 0 eq badChoice.! //
  templateOperand~ guardedOp# fresh. assigned~ decisionSlot# saveValue.
  forkToken. choiceClass. kind~ commandTag~ eq badChoice.! //
  argument~ commandBase~ add commentOp~ eq badChoice.! //
  decisionSlot~ choiceTarget# openChoice.
  guardValue~ choiceNumber# choiceLiteral. choiceStore. otherChoice.
  1 guardValue~ sub choiceNumber# choiceLiteral. choiceStore. closeChoice. } guardOption$
{ decisionSlot~ choiceSource# choiceLoad.
  1 choiceNumber# choiceLiteral. equalOp~ choiceOp# choiceCommand. openChoice. } testChoice$
{ choiceOp~ 0 gt badChoice.! //
  formulaInput~ choiceSource# choiceLoad.
  templateOperand~ choiceNumber# choiceLiteral. choiceCommand.
  resultTag~ kind# 0 argument# choiceRecord. choiceStore. } formulaArm$
{ testChoice. guardedOp~ choiceOp# formulaArm. otherChoice. } selectedArm$
{ templateKey~ lookupName# requireValue. readValue.
  decisionSlot~ 0 gt selectedArm.? //
  originalOp~ choiceOp# formulaArm.
  decisionSlot~ 0 gt closeChoice.? // } formula$
{ readLine. lineCells~ 2 eq badChoice.! //
  0 pairAt# emitPair. fresh. assigned~ formulaInput#
  assigned~ choiceTarget# choiceStore. } captureLine$
{ templateInput~ 0 eq badChoice.! //
  captureLine. fresh. assigned~ choiceTarget# formula.
  choiceTarget~ choiceSource# choiceLoad. } applyFormula$
{ readLine. lineCells~ 0 eq badChoice.! //
  installOption. } callSetter$
{ templateInput~ -1 eq callSetter.? //
  templateInput~ -1 eq <-? //
  singleInput. applyFormula. } directChoice$
{ argument~ lookupName# findTemplate. entryAt~ 0 lt <-? //
  owner~ 0 eq badChoice.! //
  kind~ :action# readTemplate.
  :action~ yesTag~ eq {1} {0} if guardValue#
  :action~ yesTag~ eq guardOption.? //
  :action~ noTag~ eq guardOption.? //
  :action~ callTag~ eq directChoice.? //
  :action~ tailTag~ eq directChoice.? //
  cursor; 1 handled# } choiceCall$
{ templateHead~ 0 lt <-? //
  kind~ callTag~ eq choiceCall.? //
  handled~ 1 eq <-? //
  kind~ tailTag~ eq choiceCall.? //
  handled~ 1 eq <-? //
  kind~ yesTag~ eq choiceCall.? //
  handled~ 1 eq <-? //
  kind~ noTag~ eq choiceCall.? // } tryChoice$
