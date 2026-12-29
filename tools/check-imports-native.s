{Read the entry path from stdin. Each frame saves the active module,
 its first token, the next token to visit and the end of the body.
 A nested using body runs in the caller's import chain.} //
{ depthLimit~ frameAt~ == badImport.? //
  activePath~ frames frameAt~ l= frameAt;
  firstToken~ frames frameAt~ l= frameAt;
  cursor~ frames frameAt~ l= frameAt;
  count~ frames frameAt~ l= frameAt; } suspend$
{ frameAt~ 1 - =~ frameAt# frames frameAt~ savedEnd [l] savedEnd~ count#
  frameAt~ 1 - =~ frameAt# frames frameAt~ savedNext [l] savedNext~ cursor#
  frameAt~ 1 - =~ frameAt# frames frameAt~ savedStart [l] savedStart~ firstToken#
  frameAt~ 1 - =~ frameAt# frames frameAt~ savedPath [l] savedPath~ activePath# } resume$
{ starts firstToken #l firstToken~ cursor# scan. starts count #l } openRange$
{ fileId~ activePath# checked;
  implementationFrom~ pos# implementationTo~ length# openRange. } visit$
{ cursor~ firstToken~ - =~ preceding# preceding~ 3 << badImport.? //
  cursor; suspend.
  cursor~ 4 - =~ cursor#
  importPart. inside~ left# boundary~ right# fileName.
  importPart. inside~ selectionFrom# boundary~ selectionTo#
  importPart. inside~ pos# boundary~ length# openRange.
  readModule. 0 bindingEnd# matchSelection.
  cached~ 1 == <-? //
  suspend. visit. } follow$
{ cursor; } advanceToken$
{ fetch. left~ start# right~ pos# usingWord.
  matchedWord~ 0 == advanceToken.? //
  matchedWord~ 1 == follow.? // } inspectToken$
{ 1 finished# } done$
{ frameAt~ 0 == done.? //
  frameAt~ 0 >> resume.? // } atEnd$
{ cursor~ count~ == atEnd.? //
  cursor~ count~ << inspectToken.? //
  finished~ 1 == <-? //
  traverse.. } traverse$
{ frames size #l size~ depthLimit~ == <-? //
  0 0 0 0 frames l reserveStack.. } reserveStack$
{ right~ 1 - =~ right# } trimNewline$
{ fileBytes fileLength #l fileLength~ 0 == badImport.? //
  chars left #l 0 fileAt# appendFile. chars right #l
  bounds. last~ 10 == trimNewline.? //
  fileName. } entryPath$
{ 0 sourceLength# loadVocabulary. importWords.
  0 activePath# 0 frameAt# 0 pathField# 4 frameWidth#
  64 frameWidth~ * =~ depthLimit# reserveStack.
  0 checked# 0 finished# 0 bindingBase# 0 bindingEnd#
  fileBytes byte_stdin entryPath. readModule.
  fileBytes l- 0 choosing# exportsFrom~ pos# exportsTo~ length# checkList.
  visit. traverse.
  checked~ > {modules checked} > } checkGraph$
prepareOperands.
