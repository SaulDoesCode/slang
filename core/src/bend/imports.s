{A using block is an independent script. Name resolution enters its
 implementation for each selection before compiling any caller code.} //
{ 1 importing#
  importPart. inside~ left# boundary~ right# fileName.
  importPart. inside~ selectionFrom# boundary~ selectionTo#
  importPart. inside~ inner# boundary~ limit# cursor;
  readModule.
  fresh. assigned~ child# callTag~ kind# child~ argument# saveRecord.
  descend.
  bindingBase~ bindingEnd~ == badDeclaration.! //
  matchSelection.
  bindingBase~ nextExport# bindingEnd~ exportEnd#
  implementationFrom~ codeFrom# implementationTo~ codeTo# fileId~ importingPath# } importBlock$
{ 0 importing#
  modulesEnabled~ 0 == <-? //
  first~ openBrace~ == <-! //
  cursor~ 3 + =~ markerAt# markerAt~ count~ >>= <-? //
  starts markerAt~ markerFrom [l] ends markerAt~ markerTo [l]
  markerFrom~ start# markerTo~ pos# usingWord.
  matchedWord~ 1 == importBlock.? // } tryImport$

{A dotted path at the start of a core program can supply a
 library of literal declarations. Local and previously defined
 scripts take precedence. Share file validation, caching and the
 active path chain with module selections.} //
{ 1 libraryTop# } insideLibrary$
{ 0 libraryTop# owner~ 0 >> <-? //
  activePath~ 0 >> insideLibrary.? // } libraryContext$
{ 1 importing# cursor; } consumeLibrary$
{ recordCount~ 0 >> badImport.? //
  coreMarker~ keyword# 10 wordSize# tokenIs.
  matchedWord~ 1 == consumeLibrary.? //
  matchedWord~ 1 == <-? //
  fileName. readFile.
  pos~ inner# length~ limit# fileId~ libraryPath#
  consumeLibrary. 0 child# descend.
  bindingBase~ bindingEnd~ == badDeclaration.! //
  libraryPath~ activePath# } openLibrary$
{ owner~ 0 >> <-? //
  coreEnabled~ 0 == <-? //
  modulesEnabled~ 1 == <-? //
  explicitLocal~ 1 == <-? //
  width~ 3 << <-? //
  last~ 115 == <-! //
  right~ 2 - =~ pathAt# chars pathAt~ pathDot [l]
  pathDot~ dot~ == <-! //
  resolve. assigned~ 0 >> <-? //
  findScript. scriptFound~ 1 == <-? //
  openLibrary. } tryLibrary$

{Export implementations consume the selected action. A drop accepts
 any action. A private parameter can instead dispatch on the name.} //
{ last~ atSign~ == badImport.! //
  0 explicitLocal# stem. resolve. assigned~ 0 == badImport.? //
  argument~ parameter# } actionParameter$
{Specialize a literal action comparison. The name is consumed as data,
 never as a script. Only a proven output-only helper can leave the
 selection available for a following conditional print.} //
{ 1 dispatch# } selected$
{ right~ 2 - =~ lastMark# chars lastMark~ finalMark [l]
  finalMark~ tilde~ == badImport.! //
  left~ 2 + =~ left# lastMark~ right# intern.
  argument~ parameter~ == badImport.! //
  cursor; fetch. first~ openBrace~ == badImport.! //
  {Compare the literal bytes. A leading colon here is data and
   must never be stripped as a local binding prefix.} //
  left; right~ 1 - =~ right# bounds. left~ index# checkName.
  0 wantCommand# find.
  2 dispatch# code~ actionId~ == selected.? //
  cursor; fetch. sameStart~ keyword# 4 wordSize# tokenIs.
  matchedWord~ 1 == badImport.! //
  cursor; 1 handled# } actionTest$
{ parameter~ 0 == <-? //
  first~ openBrace~ == <-! //
  width~ 5 << <-? //
  cursor~ 2 + =~ testEnd# testEnd~ count~ >>= <-? //
  left~ 1 + =~ firstMark# chars firstMark~ leadingMark [l]
  leadingMark~ tilde~ == actionTest.? // } tryActionTest$
{ 1 takeAction# } take$
{ dispatch~ 1 == take.? // } whenSelected$
{ dispatch~ 2 == take.? // } whenOther$
{ 0 takeAction#
  last~ question~ == whenSelected.? //
  last~ bang~ == whenOther.? // } decide$
{ cursor; cursor~ count~ == badImport.? //
  fetch. width~ 2 == badImport.! //
  0 comment# commentCheck. comment~ 1 == badImport.! // cursor; } consumeComment$
{ textTag~ innerWidth~ + =~ kind# inner~ argument# saveRecord.
  commandTag~ kind# printOp~ commandBase~ - =~ argument# saveRecord. } includePrint$
{ decide. innerWidth~ 0 == badImport.? //
  innerWidth~ literalLimit~ >> badImport.? //
  inner~ left# limit~ right# left~ index# checkText.
  takeAction~ 1 == includePrint.? //
  consumeComment. 1 handled# } includeChoice$
{ width~ 2 == <-! //
  first~ greaterByte~ == <-! //
  last~ question~ == includeChoice.? //
  last~ bang~ == includeChoice.? // } guardedText$
{ left~ 1 + =~ inner# right~ 1 - =~ limit#
  limit~ inner~ - =~ innerWidth#
  cursor; cursor~ count~ == badImport.? //
  fetch. guardedText.
  handled~ 0 == restore.? // } tryGuardedText$
{ 0 dispatch# } clearChoice$
{ callTag~ kind# saveRecord.
  keepsCondition~ 0 == clearChoice.? // } includeCall$
{ guard. argument~ 0 == badImport.? //
  kind~ passYesTag~ eq badImport.? //
  kind~ passNoTag~ eq badImport.? //
  implicit. guardedScript.
  takeAction~ 1 == includeCall.? //
  cursor; 1 handled# } selectedCall$
{ width~ 3 << <-? //
  right~ 2 - =~ testDot# chars testDot~ beforeGuard [l]
  beforeGuard~ dot~ == <-! //
  decide. selectedCall. } tryGuardedCall$
{ first~ openBrace~ == tryGuardedText.? //
  handled~ 1 == <-? //
  fetch.
  last~ question~ == tryGuardedCall.? //
  handled~ 1 == <-? //
  last~ bang~ == tryGuardedCall.? // } staticChoice$
{ 0 handled# parameter~ 0 == <-? //
  tryActionTest. handled~ 1 == <-? //
  dispatch~ 0 >> staticChoice.? //
  handled~ 1 == <-? //
  0 dispatch# fetch. } selectAction$

{ bindings nextExport~ selectedName [l] nextExport;
  bindings nextExport~ selectedSlot [l] nextExport;
  codeFrom~ inner# codeTo~ limit# selectedSlot~ child#
  importingPath~ activeChild# selectedName~ chosen#
  descend.
  activeChild~ activePath# chosen~ actionId#
  cursor~ count~ == badImport.? //
  fetch. dropStart~ keyword# 4 wordSize# tokenIs.
  matchedWord~ 0 == actionParameter.? //
  cursor; readFrame. } compileExport$
