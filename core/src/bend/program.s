{ last~ dot~ == badImport.! // } requireLibrary$
{ fetch. 0 kind# 0 explicitLocal# 0 comment#
  selectAction. handled~ 1 == <-? //
  tryImport. importing~ 1 == <-? //
  libraryContext. 0 foundSpill# libraryTop~ 0 == trySpill.? //
  foundSpill~ 1 == <-? //
  0 iteratorKind# libraryTop~ 0 == tryIteration.? //
  iteratorKind~ 0 >> <-? //
  first~ tokenLead#
  tokenLead~ openBrace~ == quoteOperand.? //
  tokenLead~ openBrace~ == <-? //
  tokenLead~ apostrophe~ == quoteOperand.? //
  tokenLead~ apostrophe~ == <-? //
  libraryTop~ 1 == requireLibrary.? //
  last~ atSign~ == popLocal.? //
  handled~ 1 == <-? //
  classify. kind~ callTag~ == tryLibrary.? //
  importing~ 1 == <-? //
  libraryTop~ 1 == badImport.? //
  0 receivingLine# applyBindings. checkAction.
  kind~ returnedLine~ == resumeLine.? //
  receivingLine~ 1 == <-? //
  kind~ 0 >> saveRecord.? //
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
{ finished~ 1 == <-? //
  pendingArms~ readyArm#
  expansionDepth~ guardDepth~ == deferChoice.! //
  readyArm~ 0 >> resumeChoice.? //
  readyArm~ 0 == readStep.? //
  walkScopes.. } walkScopes$
{ frameCount~ 64 == <-? //
  0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 frames l frameCount; reserveFrames.. } reserveFrames$
{Each frame saves six reader fields, the active path and eight
 module fields followed by five call fields. The active
 path is at index six.} //
{ 20 frameWidth# 0 hasWords# 6 pathField# 0 frameCount# reserveFrames. clearModule. 0 inPath#
  0 choiceTop# 0 pendingArms# 0 guardDepth# -1 compoundArity# 0 expansionDepth# 0 wordCutoff#
  0 indexedSlots# 0 owner# 0 bindingBase# 0 bindingEnd# 0 nesting# 0 frameAt# 0 finished#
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
  openScope. walkScopes. checkSelectors.
  scripts l- known l- arrays l- } scopedSource$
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
{ loadVocabulary. 0 programStart# 0 modulesEnabled# 0 coreEnabled# 0 mathEnabled# 0 lineEnabled# -2 listHelper# -3 listFrame#
  -1 returnedLine# -1 variableLine# -2 nonemptyLine# -3 optionalValue#
  importWords.
  {The standard library prelude selects static using clauses.} //
  chars keyword #l 115 116 100 47 109 111 100 117 108 101 115 46 115 46 chars l
  0 pos# sourceLength~ length# preludeToken. tokenRange. 14 wordSize# keywordMatch.
  matchedWord~ 1 == enableModules.? //
  chars keyword #l 115 116 100 47 99 111 114 101 46 115 46 chars l
  keyword~ coreMarker# 11 wordSize# keywordMatch. matchedWord~ 1 == enableCore.? //
  chars keyword #l 115 116 100 47 109 97 116 104 46 115 46 chars l
  11 wordSize# keywordMatch. matchedWord~ 1 == enableMath.? //
  chars keyword #l 115 116 100 47 108 105 110 101 46 115 46 chars l
  11 wordSize# keywordMatch. matchedWord~ 1 == enableLine.? //
  0 inspectAt# inspectSource.
  scoped~ 0 == ordinarySource.? //
  scoped~ 1 == scopedSource.? // } readProgram$

{Both input protocols resolve the complete source before linking.} //
{ ordinaryContinuation. 0 remaining# 0 offsetInSource# validateSource.
  remaining~ 0 == invalid.! //
  readProgram. compileImage. 0 writerIndex# checkWriters. } buildProgram$
