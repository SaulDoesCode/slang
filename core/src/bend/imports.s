{A file is read once per compilation. Cache its byte range, never
 a caller's selection. Every edge checks its own requested names.} //
{ {cyclic import} > 2 <-- } cycle$
{ {unknown export} > 2 <-- } unknownExport$
{ {invalid module name} > 2 <-- } badModuleName$
{ {duplicate module name} > 2 <-- } duplicateName$
{ {expected literal import} > 2 <-- } badImport$
{ 1 allowed# } allow$
{ pathByte~ 48 << <-? //
  pathByte~ 57 <<= allow.? //
  pathByte~ 65 << <-? //
  pathByte~ 90 <<= allow.? //
  pathByte~ 97 << <-? //
  pathByte~ 122 <<= allow.? // } alphanumeric$
{ inPath~ 1 == allow.? // } allowSlash$
{ nameAt~ right~ == <-? //
  chars nameAt~ pathByte [l] 0 allowed# alphanumeric.
  pathByte~ 95 == allow.? //
  pathByte~ dot~ == allow.? //
  pathByte~ minus~ == allow.? //
  pathByte~ slash~ == allowSlash.? //
  allowed~ 0 == badModuleName.? //
  nameAt; checkLetters.. } checkLetters$
{ left~ nameAt# checkLetters. } validateName$
{ pathCursor~ 1 + =~ componentFrom# } acceptPart$
{ componentSize~ 1 == badImport.? //
  componentFrom~ 1 + =~ secondAt# chars secondAt~ secondPart [l]
  secondPart~ dot~ == badImport.? // } checkParent$
{ pathCursor~ componentFrom~ - =~ componentSize#
  componentSize~ 0 == badImport.? //
  componentSize~ 2 >> acceptPart.? //
  componentSize~ 2 >> <-? //
  chars componentFrom~ firstPart [l]
  firstPart~ dot~ == checkParent.? //
  acceptPart. } component$
{ pathCursor~ right~ == <-? //
  chars pathCursor~ pathCell [l]
  pathCell~ slash~ == component.? //
  pathCell~ fileBytes l pathCursor; pathBytes.. } pathBytes$
{ left~ 2 + =~ afterDot# afterDot~ right~ >>= <-? //
  chars left~ leadingDot [l] leadingDot~ dot~ == <-! //
  left~ 1 + =~ afterSlash# chars afterSlash~ pathSlash [l]
  pathSlash~ slash~ == <-! //
  afterDot~ left# trimRelative.. } trimRelative$
{ trimRelative. bounds. width~ 4095 >> badImport.? //
  first~ slash~ == badImport.? //
  width~ 3 << badImport.? //
  last~ 115 == badImport.! //
  right~ 2 - =~ extensionAt# chars extensionAt~ extension [l]
  extension~ dot~ == badImport.! //
  1 inPath# validateName. 0 inPath#
  fileBytes l- left~ pathCursor# left~ componentFrom# pathBytes.
  intern. argument~ fileId# } fileName$

{Frames keep active module IDs separate from the import cache.
 A repeated ID outside the active chain is a shared dependency.} //
{ ancestorAt~ frameAt~ >>= <-? //
  frames ancestorAt~ ancestorPath [l]
  ancestorPath~ fileId~ == cycle.? //
  ancestorAt~ frameWidth~ + =~ ancestorAt# ancestors.. } ancestors$
{ 1 cached# cachedFrom~ pos# cachedTo~ length# } useCached$
{ cacheAt~ cacheSize~ == <-? //
  modules cacheAt~ cachedId [l] cacheAt;
  modules cacheAt~ cachedFrom [l] cacheAt;
  modules cacheAt~ cachedTo [l] cacheAt;
  cachedId~ fileId~ == useCached.? //
  cachedId~ fileId~ == <-? //
  findFile.. } findFile$
{ fileAt~ fileLength~ == <-? //
  fileBytes fileAt~ unitByte [l] unitByte~ chars l fileAt; appendFile.. } appendFile$
{ fileBytes byte_load fileBytes fileLength #l
  chars fileFrom #l 0 fileAt# appendFile. chars sourceLength #l
  ordinaryContinuation. 0 remaining# fileFrom~ offsetInSource# validateSource.
  remaining~ 0 == invalid.! //
  fileId~ modules l fileFrom~ modules l sourceLength~ modules l
  fileFrom~ pos# sourceLength~ length# } loadFile$
{ activePath~ fileId~ == cycle.? //
  pathField~ ancestorAt# ancestors.
  0 cached# 0 cacheAt# modules cacheSize #l findFile.
  cached~ 0 == loadFile.? //
  moduleSpans. } readModule$

{Resolve literal names using the same interner as script calls.} //
{ memberAt~ memberCount~ == <-? //
  fileBytes memberAt~ publicName [l]
  publicName~ argument~ == <-? //
  memberAt; membership.. } membership$
{ memberAt~ memberCount~ << duplicateName.? //
  argument~ fileBytes l } advertise$
{ memberAt~ memberCount~ == unknownExport.? //
  resolve. assigned~ 0 >> duplicateName.? //
  newLocal. } selectName$
{ nextspan. start~ length~ == <-? //
  start~ left# pos~ right# validateName.
  0 kind# 0 explicitLocal# classify. kind~ nameTag~ == badModuleName.! //
  fileBytes memberCount #l 0 memberAt# membership.
  choosing~ 0 == advertise.? //
  choosing~ 1 == selectName.? //
  namesRead; moduleNames.. } moduleNames$
{ 0 namesRead# moduleNames. namesRead~ 0 == badModuleName.? // } checkList$
{ fileBytes l- 0 choosing# exportsFrom~ pos# exportsTo~ length# checkList.
  1 choosing# selectionFrom~ pos# selectionTo~ length# checkList. } matchSelection$

{A using block is an independent script. Name resolution enters its
 implementation for each selection before compiling any caller code.} //
{ fetch. first~ openBrace~ == badImport.! //
  left~ 1 + =~ inside# right~ 1 - =~ boundary# cursor; } importPart$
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

{Export implementations consume the selected action. A drop accepts
 any action. A private parameter can instead dispatch on the name.} //
{ left~ wordFrom# right~ wordTo# keywordMatch. } tokenIs$
{ last~ atSign~ == badImport.! //
  0 explicitLocal# stem. resolve. assigned~ 0 == badImport.? //
  argument~ parameter# } actionParameter$
{An empty frame around an implementation has no operand values to
 transfer. Accept it only when both delimiters enclose the whole body.} //
{ cursor~ 2 + =~ closingAt# closingAt~ count~ >>= <-? //
  fetch. width~ 1 == <-! //
  first~ zero~ == <-! //
  cursor; fetch. frameStart~ keyword# 5 wordSize# tokenIs.
  cursor~ 1 - =~ cursor# matchedWord~ 1 == <-! //
  cursor~ 2 + =~ firstBody# count~ 1 - =~ count# count~ cursor#
  fetch. endFrameStart~ keyword# 8 wordSize# tokenIs.
  matchedWord~ 1 == badImport.! //
  firstBody~ cursor# } unwrapFrame$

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
  outputOnly~ 0 == clearChoice.? // } includeCall$
{ guard. argument~ 0 == badImport.? //
  implicit. requireScript.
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
  cursor; unwrapFrame. } compileExport$
