{Read the entry path from stdin. Each frame saves the active module,
 its first token, the next token to visit and the end of the body.
 A nested using body runs in the caller's import chain.} //
{ frameAt~ stackCells~ ge badImport.? //
  activePath~ frames frameAt~ l= frameAt;
  firstToken~ frames frameAt~ l= frameAt;
  saveTokens. } suspend$
{ restoreTokens.
  restoreField. restored~ firstToken#
  restoreField. restored~ activePath# } resume$

{ starts firstToken #l firstToken~ cursor# scan. starts count #l } openRange$
{ fileId~ activePath# checked;
  implementationFrom~ pos# implementationTo~ length# openRange. } visit$
{The three operands of using are the path, selection and body.
 Save the continuation before opening the nested token range.} //
{ cursor~ firstToken~ sub importOperands~ lt badImport.? //
  cursor; suspend.
  cursor~ importWidth~ sub cursor#
  importPart. inside~ left# boundary~ right# fileName.
  importPart. inside~ selectionFrom# boundary~ selectionTo#
  importPart. inside~ pos# boundary~ length# openRange.
  readModule. 0 bindingEnd# matchSelection.
  cached~ 1 eq <-? //
  suspend. visit. } follow$
{ cursor; } advanceToken$
{ fetch. left~ start# right~ pos# usingWord.
  matchedWord~ 0 eq advanceToken.? //
  matchedWord~ 1 eq follow.? // } inspectToken$
{ 1 finished# } done$
{ frameAt~ 0 eq done.? //
  frameAt~ 0 gt resume.? // } atEnd$
{ cursor~ count~ eq atEnd.? //
  cursor~ count~ lt inspectToken.? //
  finished~ 1 eq <-? //
  traverse.. } traverse$
{ frames size #l size~ stackCells~ eq <-? //
  0 0 0 0 frames l reserveStack.. } reserveStack$
{ right~ dec right# } trimNewline$
{ fileBytes fileLength #l fileLength~ 0 eq badImport.? //
  chars left #l 0 fileAt# appendFile. chars right #l
  bounds. last~ newline~ eq trimNewline.? //
  fileName. } entryPath$
{ 0 sourceLength# loadVocabulary. importWords.
  beginTraversal. 0 pathField# 4 frameWidth#
  frameLimit~ frameWidth~ mul stackCells# reserveStack.
  10 newline# 3 importOperands# importOperands~ inc importWidth#
  0 checked# 0 finished# 0 bindingBase# 0 bindingEnd#
  fileBytes byte_stdin entryPath. readModule.
  fileBytes l- 0 choosing# exportsFrom~ pos# exportsTo~ length# checkList.
  visit. traverse.
  checked~ > {modules checked} > } checkGraph$
prepareOperands.
