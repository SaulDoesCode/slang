{Direct compiler scope reader. Source spans and interned spellings
 stay on the shared input tape. A binding maps a spelling to a fresh
 slot only in the declaring script. Bare data keeps its spelling.} //
{ {invalid private declaration} > 2 <-- } badDeclaration$
{ 1 scoped# } useScopes$
{ inspectAt~ sourceLength~ == <-? //
  chars inspectAt~ leadByte [l]
  leadByte~ colon~ == useScopes.? //
  leadByte~ 226 == useScopes.? //
  scoped~ 1 == <-? //
  inspectAt; inspectSource.. } inspectSource$

{Bindings are pairs in a stack. A child starts a new search range.
 Unwinding restores the previous range without touching its slots.} //
{ nextSlot~ slotLimit~ >>= invalid.? //
  nextSlot~ assigned# nextSlot; } fresh$
{ atBinding~ 1 + =~ slotIndex#
  bindings slotIndex~ mapped [l] mapped~ assigned# } foundBinding$
{ atBinding~ bindingBase~ == <-? //
  atBinding~ 2 - =~ atBinding#
  bindings atBinding~ spelling [l]
  spelling~ argument~ == foundBinding.? //
  spelling~ argument~ == <-? //
  searchBinding.. } searchBinding$

{ 0 assigned# bindingEnd~ atBinding# searchBinding. } resolve$
{ argument~ bindings bindingEnd~ l= bindingEnd;
  assigned~ bindings bindingEnd~ l= bindingEnd; } setBinding$
{ argument~ bindings l assigned~ bindings l bindingEnd~ 2 + =~ bindingEnd# } appendBinding$
{ bindings bindingSize #l
  bindingEnd~ bindingSize~ == appendBinding.? //
  bindingEnd~ bindingSize~ >> <-? //
  setBinding. } bind$
{ fresh. bind. } newLocal$
{ 0 argument~ - =~ argument# resolve.
  assigned~ 0 == newLocal.? // } colonBinding$
{ kind~ nameTag~ == invalid.? //
  resolve. assigned~ 0 == colonBinding.? //
  assigned~ argument# } explicit$
{ assigned~ argument# } useBinding$
{ resolve. assigned~ 0 >> useBinding.? // } implicit$
{ explicitLocal~ 1 == explicit.? //
  explicitLocal~ 1 == <-? //
  kind~ loadTag~ == implicit.? //
  kind~ storeTag~ == implicit.? //
  kind~ incrementTag~ == implicit.? //
  kind~ incYesTag~ == implicit.? //
  kind~ incNoTag~ == implicit.? //
  kind~ callTag~ == implicit.? //
  kind~ tailTag~ == implicit.? //
  kind~ yesTag~ == implicit.? //
  kind~ noTag~ == implicit.? //
  kind~ interpolateTag~ == implicit.? // } applyBindings$

{A declaration is the first token in a script. Delimiters are
 UTF-8 encodings of the two mathematical angle brackets.} //
{ pos~ 3 + =~ pastAngle#
  pastAngle~ length~ >> badDeclaration.? //
  chars pos~ openingByte [l] openingByte~ 226 == badDeclaration.! //
  pos; chars pos~ middleByte [l] middleByte~ 159 == badDeclaration.! //
  pos; chars pos~ finalByte [l] finalByte~ angleEnd~ == badDeclaration.! //
  pos; } angleBytes$
{ pos~ length~ == badDeclaration.? //
  chars pos~ symbolByte [l]
  symbolByte~ 226 == <-? //
  pos; closeNames.. } closeNames$
{ nextspan. start~ length~ == <-? //
  start~ left# pos~ right# bounds.
  first~ colon~ == badDeclaration.? //
  0 explicitLocal# 0 kind# classify. kind~ nameTag~ == badDeclaration.! //
  resolve. assigned~ 0 >> badDeclaration.? //
  newLocal. declarations.. } declarations$
{ 168 angleEnd# angleBytes. pos~ namesFrom#
  closeNames. pos~ namesTo# 169 angleEnd# angleBytes.
  pos~ wordFrom# pos~ 7 + =~ pos# pos~ length~ >> badDeclaration.? //
  pos~ wordTo# 7 wordSize# privateStart~ keyword# keywordMatch.
  matchedWord~ 1 == badDeclaration.! //
  pos~ length~ == badDeclaration.? //
  peek. space~ 1 == badDeclaration.! //
  pos~ afterNames# length~ afterBody#
  namesFrom~ pos# namesTo~ length# declarations.
  bindingEnd~ bindingBase~ == badDeclaration.? //
  afterNames~ pos# afterBody~ length# skipspace.
  pos~ length~ == badDeclaration.? // } privateNames$

{Each scope owns a backward chain of operand pairs. Finish children
 before their callers. Copy each chain in reverse into its final
 positions, preserving the source order inside every script.} //
{ kinds recordIndex #l
  kind~ kinds l argument~ arguments l lastRecord~ bodies l
  recordIndex~ lastRecord# recordCount; } saveRecord$
{ recordCount~ 0 == <-? //
  0 0 tape l recordCount~ 1 - =~ recordCount# makeRoom.. } makeRoom$
{ 0 onlyPrint# } changedCondition$
{ savedKind~ commandTag~ == changedCondition.! //
  savedValue~ printCommand~ == changedCondition.! // } checkPrint$
{ lastRecord~ 0 << <-? //
  kinds lastRecord~ savedKind [l] arguments lastRecord~ savedValue [l]
  savedKind~ textTag~ <<= checkPrint.? //
  endCell~ 1 - =~ endCell# savedValue~ tape endCell~ l=
  endCell~ 1 - =~ endCell# savedKind~ tape endCell~ l=
  bodies lastRecord~ previousRecord [l] previousRecord~ lastRecord#
  copyRecords.. } copyRecords$
{ resetIndex~ bindingEnd~ >>= <-? //
  bindings resetIndex~ localSlot [l]
  freshTag~ tape l localSlot~ tape l
  resetIndex~ 2 + =~ resetIndex# resetSlots.. } resetSlots$
{ beginTag~ tape l owner~ tape l } startScript$
{ endTag~ tape l 0 tape l owner~ limits l onlyPrint~ limits l } stopScript$
{ owner~ 0 >> startScript.? //
  bindingBase~ 1 + =~ resetIndex# resetSlots.
  1 onlyPrint# printOp~ commandBase~ - =~ printCommand#
  makeRoom. tape endCell #l copyRecords.
  owner~ 0 >> stopScript.? // } finishScope$

{The same scanner supplies all token ranges. Earlier spans survive
 while a child is being parsed. Limit nesting independently of input.} //
{ ch~ 226 == privateNames.? // } readHeader$
{ starts cursor #l
  skipspace. pos~ length~ << peek.? //
  pos~ length~ << readHeader.? //
  scan. starts count #l -1 lastRecord# 0 recordCount# } openScope$
{ 0 activePath# 0 nextExport# 0 exportEnd# 0 codeFrom# 0 codeTo#
  0 importingPath# 0 actionId# 0 parameter# 0 dispatch# } clearModule$
{ nesting~ 64 >>= invalid.? //
  nesting; cursor~ frames frameAt~ l= frameAt;
  count~ frames frameAt~ l= frameAt;
  owner~ frames frameAt~ l= frameAt;
  bindingBase~ frames frameAt~ l= frameAt;
  lastRecord~ frames frameAt~ l= frameAt;
  recordCount~ frames frameAt~ l= frameAt;
  activePath~ frames frameAt~ l= frameAt;
  nextExport~ frames frameAt~ l= frameAt;
  exportEnd~ frames frameAt~ l= frameAt;
  codeFrom~ frames frameAt~ l= frameAt;
  codeTo~ frames frameAt~ l= frameAt;
  importingPath~ frames frameAt~ l= frameAt;
  actionId~ frames frameAt~ l= frameAt;
  parameter~ frames frameAt~ l= frameAt;
  dispatch~ frames frameAt~ l= frameAt;
  clearModule. bindingEnd~ bindingBase#
  child~ owner# inner~ pos# limit~ length# openScope. } descend$
{ bindingBase~ bindingEnd#
  frameAt~ 1 - =~ frameAt# frames frameAt~ outerDispatch [l] outerDispatch~ dispatch#
  frameAt~ 1 - =~ frameAt# frames frameAt~ outerParameter [l] outerParameter~ parameter#
  frameAt~ 1 - =~ frameAt# frames frameAt~ outerActionId [l] outerActionId~ actionId#
  frameAt~ 1 - =~ frameAt# frames frameAt~ outerImportingPath [l] outerImportingPath~ importingPath#
  frameAt~ 1 - =~ frameAt# frames frameAt~ outerCodeTo [l] outerCodeTo~ codeTo#
  frameAt~ 1 - =~ frameAt# frames frameAt~ outerCodeFrom [l] outerCodeFrom~ codeFrom#
  frameAt~ 1 - =~ frameAt# frames frameAt~ outerExportEnd [l] outerExportEnd~ exportEnd#
  frameAt~ 1 - =~ frameAt# frames frameAt~ outerNextExport [l] outerNextExport~ nextExport#
  frameAt~ 1 - =~ frameAt# frames frameAt~ outerActivePath [l] outerActivePath~ activePath#
  frameAt~ 1 - =~ frameAt# frames frameAt~ savedCount [l] savedCount~ recordCount#
  frameAt~ 1 - =~ frameAt# frames frameAt~ savedRecord [l] savedRecord~ lastRecord#
  frameAt~ 1 - =~ frameAt# frames frameAt~ savedBase [l] savedBase~ bindingBase#
  frameAt~ 1 - =~ frameAt# frames frameAt~ savedOwner [l] savedOwner~ owner#
  frameAt~ 1 - =~ frameAt# frames frameAt~ savedLimit [l] savedLimit~ count#
  frameAt~ 1 - =~ frameAt# frames frameAt~ savedCursor [l] savedCursor~ cursor#
  nesting~ 1 - =~ nesting# } ascend$
{ 1 finished# } doneReading$
{ 1 atEnd# } endScope$
{ cursor; } skipComment$
{ finishScope. nesting~ 0 == doneReading.? //
  nesting~ 0 >> ascend.? // } leave$
{ explicitLocal~ 1 == explicit.? //
  explicitLocal~ 1 == <-? //
  resolve. assigned~ 0 >> useBinding.? //
  assigned~ 0 >> <-? //
  owner~ 0 >> badDeclaration.? // } applyDefinition$
{ beginTag~ kind# stem. applyDefinition. argument~ child# cursor; descend. } script$
{ scanText~ limit~ == <-? //
  chars scanText~ textByte [l] textByte~ tilde~ == <-? //
  scanText; findSuffix.. } findSuffix$
{ scanText~ inner~ - =~ prefixWidth#
  prefixWidth~ literalLimit~ >> invalid.? //
  textTag~ prefixWidth~ + =~ kind# inner~ argument# saveRecord.
  scanText~ 1 + =~ left# limit~ 1 - =~ right#
  chars right~ closingMark [l] closingMark~ tilde~ == invalid.! //
  intern. resolve. assigned~ 0 == invalid.? //
  suffixTag~ kind# assigned~ argument# saveRecord. } numericSuffix$
{ quoteChar~ openBrace~ == <-! //
  inner~ scanText# findSuffix.
  scanText~ inner~ == <-? //
  scanText~ limit~ == <-? //
  numericSuffix. 1 withSuffix# } checkSuffix$
{ fetch. width~ 2 == commentCheck.? //
  comment~ 1 == skipComment.? //
  comment~ 1 == <-? //
  last~ followingByte# followingByte~ dollar~ == script.? //
  followingByte~ dollar~ == <-? //
  0 withSuffix# checkSuffix. withSuffix~ 1 == <-? //
  literal. applyBindings. saveRecord. } quotedToken$
{ first~ quoteChar# left~ 1 + =~ inner# right~ 1 - =~ limit#
  cursor; cursor~ count~ == invalid.? //
  quotedToken. } quoteOperand$
{ declared~ 0 == unresolved.? //
  declared~ 1 - =~ declared# limits declared~ outputOnly [l]
  declared~ 1 - =~ declared# limits declared~ completedScript [l]
  completedScript~ argument~ == <-? //
  checkCall.. } checkCall$
{ argument~ 0 == <-? //
  limits declared #l checkCall. } requireScript$
{ argument~ owner~ == <-? //
  cursor~ 1 + =~ afterTail# afterTail~ count~ == invalid.! //
  callTag~ kind# } finalCall$
{ kind~ tailTag~ == finalCall.? //
  kind~ callTag~ == requireScript.? //
  kind~ yesTag~ == requireScript.? //
  kind~ noTag~ == requireScript.? // } checkAction$
