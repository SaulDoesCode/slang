{A file is read once per compilation. Cache its byte range, never
 a caller's selection. Every edge checks its own requested names.} //
{ {cyclic import} > 2 <-- } cycle$
{ {unknown export} > 2 <-- } unknownExport$
{ {invalid module name} > 2 <-- } badModuleName$
{ {duplicate module name} > 2 <-- } duplicateName$
{ {expected literal import} > 2 <-- } badImport$
{The compiler and the standalone graph checker save the same
 token range in different frames. The first field to restore is
 always the end of the range.} //
{ 64 frameLimit# 0 frameAt# 0 activePath# } beginTraversal$
{ cursor~ frames frameAt~ l= frameAt;
  count~ frames frameAt~ l= frameAt; } saveTokens$
{ frameAt~ 0 == invalid.? //
  frameAt~ 1 - =~ frameAt# frames frameAt~ restored [l] } restoreField$
{ restoreField. restored~ count#
  restoreField. restored~ cursor# } restoreTokens$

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
  cached~ 0 == loadFile.? // } readFile$
{ readFile. moduleSpans. } readModule$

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

{ fetch. first~ openBrace~ == badImport.! //
  left~ 1 + =~ inside# right~ 1 - =~ boundary# cursor; } importPart$
