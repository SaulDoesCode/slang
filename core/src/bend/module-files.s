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
{ 64 frameLimit# 0 frameAt# 0 activePath#
  65 upperA# 90 upperZ# 97 lowerA# 122 lowerZ# 95 underscore#
  115 suffixS# 4095 pathLimit# } beginTraversal$
{ cursor~ frames frameAt~ l= frameAt;
  count~ frames frameAt~ l= frameAt; } saveTokens$
{ frameAt~ 0 eq invalid.? //
  frameAt~ dec frameAt# frames frameAt~ restored [l] } restoreField$
{ restoreField. restored~ count#
  restoreField. restored~ cursor# } restoreTokens$

{ 1 allowed# } allow$
{ pathByte~ zero~ lt <-? //
  pathByte~ nine~ le allow.? //
  pathByte~ upperA~ lt <-? //
  pathByte~ upperZ~ le allow.? //
  pathByte~ lowerA~ lt <-? //
  pathByte~ lowerZ~ le allow.? // } alphanumeric$
{ inPath~ 1 eq allow.? // } allowSlash$
{ nameAt~ right~ eq <-? //
  chars nameAt~ pathByte [l] 0 allowed# alphanumeric.
  pathByte~ underscore~ eq allow.? //
  pathByte~ dot~ eq allow.? //
  pathByte~ minus~ eq allow.? //
  pathByte~ slash~ eq allowSlash.? //
  allowed~ 0 eq badModuleName.? //
  nameAt; checkLetters.. } checkLetters$
{ left~ nameAt# checkLetters. } validateName$
{ pathCursor~ inc componentFrom# } acceptPart$
{ componentSize~ 1 eq badImport.? //
  componentFrom~ inc secondAt# chars secondAt~ secondPart [l]
  secondPart~ dot~ eq badImport.? // } checkParent$
{ pathCursor~ componentFrom~ sub componentSize#
  componentSize~ 0 eq badImport.? //
  componentSize~ 2 gt acceptPart.? //
  componentSize~ 2 gt <-? //
  chars componentFrom~ firstPart [l]
  firstPart~ dot~ eq checkParent.? //
  acceptPart. } component$
{ pathCursor~ right~ eq <-? //
  chars pathCursor~ pathCell [l]
  pathCell~ slash~ eq component.? //
  pathCell~ fileBytes l pathCursor; pathBytes.. } pathBytes$
{ left~ 2 add afterDot# afterDot~ right~ ge <-? //
  chars left~ leadingDot [l] leadingDot~ dot~ eq <-! //
  left~ inc afterSlash# chars afterSlash~ pathSlash [l]
  pathSlash~ slash~ eq <-! //
  afterDot~ left# trimRelative.. } trimRelative$
{ trimRelative. bounds. width~ pathLimit~ gt badImport.? //
  first~ slash~ eq badImport.? //
  width~ 3 lt badImport.? //
  last~ suffixS~ eq badImport.! //
  right~ 2 sub extensionAt# chars extensionAt~ extension [l]
  extension~ dot~ eq badImport.! //
  1 inPath# validateName. 0 inPath#
  fileBytes l- left~ pathCursor# left~ componentFrom# pathBytes.
  intern. argument~ fileId# } fileName$

{Frames keep active module IDs separate from the import cache.
 A repeated ID outside the active chain is a shared dependency.} //
{ ancestorAt~ frameAt~ ge <-? //
  frames ancestorAt~ ancestorPath [l]
  ancestorPath~ fileId~ eq cycle.? //
  ancestorAt~ frameWidth~ add ancestorAt# ancestors.. } ancestors$
{ 1 cached# cachedFrom~ pos# cachedTo~ length# } useCached$
{ cacheAt~ cacheSize~ eq <-? //
  modules cacheAt~ cachedId [l] cacheAt;
  modules cacheAt~ cachedFrom [l] cacheAt;
  modules cacheAt~ cachedTo [l] cacheAt;
  cachedId~ fileId~ eq useCached.? //
  cachedId~ fileId~ eq <-? //
  findFile.. } findFile$
{ fileAt~ fileLength~ eq <-? //
  fileBytes fileAt~ unitByte [l] unitByte~ chars l fileAt; appendFile.. } appendFile$
{ fileBytes byte_load fileBytes fileLength #l
  chars fileFrom #l 0 fileAt# appendFile. chars sourceLength #l
  ordinaryContinuation. 0 remaining# fileFrom~ offsetInSource# validateSource.
  remaining~ 0 eq invalid.! //
  fileId~ modules l fileFrom~ modules l sourceLength~ modules l
  fileFrom~ pos# sourceLength~ length# } loadFile$
{ activePath~ fileId~ eq cycle.? //
  pathField~ ancestorAt# ancestors.
  0 cached# 0 cacheAt# modules cacheSize #l findFile.
  cached~ 0 eq loadFile.? // } readFile$
{ readFile. moduleSpans. } readModule$

{Resolve literal names using the same interner as script calls.} //
{ memberAt~ memberCount~ eq <-? //
  fileBytes memberAt~ publicName [l]
  publicName~ argument~ eq <-? //
  memberAt; membership.. } membership$
{ memberAt~ memberCount~ lt duplicateName.? //
  argument~ fileBytes l } advertise$
{ memberAt~ memberCount~ eq unknownExport.? //
  resolve. assigned~ 0 gt duplicateName.? //
  newLocal. } selectName$
{ nextspan. start~ length~ eq <-? //
  start~ left# pos~ right# validateName.
  0 kind# 0 explicitLocal# classify. kind~ nameTag~ eq badModuleName.! //
  fileBytes memberCount #l 0 memberAt# membership.
  choosing~ 0 eq advertise.? //
  choosing~ 1 eq selectName.? //
  namesRead; moduleNames.. } moduleNames$
{ 0 namesRead# moduleNames. namesRead~ 0 eq badModuleName.? // } checkList$
{ fileBytes l- 0 choosing# exportsFrom~ pos# exportsTo~ length# checkList.
  1 choosing# selectionFrom~ pos# selectionTo~ length# checkList. } matchSelection$

{ fetch. first~ openBrace~ eq badImport.! //
  left~ inc inside# right~ dec boundary# cursor; } importPart$
