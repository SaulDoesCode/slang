std/core.s.

{Build a complete Slang source from a manifest on stdin.
 Copy files beneath the working directory verbatim. Use & for a
 group of paths, @ for an optional vocabulary, + for library bytes,
 and finish with the entry call after !. A lone ! closes an
 unmodified source list. Publish only at the end.} //
{ {invalid source package} > 2 <-- } badPackage$
{ 10 newline# 32 blank# 33 entryMark# 38 groupMark# 43 libraryMark# 64 vocabularyMark#
  48 digitZero# 45 negativeMark# 32 rowWidth# } settings$

{Write a signed byte as decimal followed by one space. Use the
 original magnitude to decide whether to keep a zero tens digit.
 Only the remainder, place and current digit cross helper calls.} //
{ ⟨ascii⟩private
  decimalDigit~ digitZero~ add ascii# ascii~ chars l } emitDigit$
{ decimalRest~ digitPlace~ lt <-? //
  decimalRest~ digitPlace~ sub decimalRest# decimalDigit; dividePlace.. } dividePlace$
{ 0 decimalDigit# dividePlace. emitDigit. } emitPlace$
{ 100 digitPlace# emitPlace. } hundreds$
{  10 digitPlace# emitPlace. } tens$
{ negativeMark~ chars l packageCell~ neg decimalRest# } emitSign$
{ ⟨magnitude⟩private
  packageCell~ decimalRest# packageCell~ 0 lt emitSign.? //
  decimalRest~ magnitude# magnitude~ 255 gt badPackage.? //
  magnitude~ 100 ge hundreds.? //
  magnitude~  10 ge tens.? //
  decimalRest~ decimalDigit# emitDigit. blank~ chars l } writeDecimal$

{Slang row endings include firstSlot#, commands l, chars l and fileBytes l.} //
{ 102 105 114 115 116 83 108 111 116 35 10 chars l } endReserved$
{ 99 111 109 109 97 110 100 115 32 108 10 chars l } finishCommands$
{ 99 104 97 114 115 32 108 10 chars l } endVocabulary$
{ 102 105 108 101 66 121 116 101 115 32 108 10 chars l } endCore$
{ 101 120 116 114 97 115 32 108 10 chars l } endLine$  {extras l} //
{ libraryNumber~ 1 eq endCore.? //
  libraryNumber~ 2 eq endLine.? // } endLibrary$
{ column~ 0 eq <-? //
  mode~ libraryMark~ eq endLibrary.? //
  mode~ vocabularyMark~ eq endVocabulary.? //
  0 column# } endPackageRow$
{ writeDecimal. column; column~ rowWidth~ eq endPackageRow.? // } emitCell$
{ partAt~ partLength~ eq <-? //
  ends partAt~ libraryByte [l] libraryByte~ packageCell# emitCell. partAt; encodeLibrary.. } encodeLibrary$

{The first line declares reserved names. The second orders the
 operations needed by the emitter. The remaining words define the
 complete command numbering used for recognition and rejection.} //
{ offsets reservedEnd #l } saveReserved$
{ offsets opsEnd #l } saveOps$
{ lineNumber; } nextLine$
{ ⟨width⟩private
  spellingFrom~ partAt~ eq <-? //
  spellingFrom~ offsets l partAt~ spellingFrom~ sub width#
  width~ widths l } saveWord$
{ lineNumber~ 0 eq saveReserved.? //
  lineNumber~ 1 eq saveOps.? //
  nextLine. } closeLine$
{ saveWord. wordByte~ newline~ eq closeLine.? //
  partAt~ inc spellingFrom# } separate$
{ partAt~ partLength~ eq <-? //
  ends partAt~ wordByte [l]
  wordByte~ blank~ le separate.? //
  partAt; scanWords.. } scanWords$
{ ⟨leftAt rightAt⟩private
  matchedBytes~ wantedSize~ eq <-? //
  wantedFrom~ matchedBytes~ add leftAt# ends leftAt~ leftByte [l]
  otherFrom~ matchedBytes~ add rightAt# ends rightAt~ rightByte [l]
  leftByte~ rightByte~ eq <-! //
  matchedBytes; compareBytes.. } compareBytes$
{ candidateAt~ wordCount~ eq badPackage.? //
  widths candidateAt~ otherSize [l] offsets candidateAt~ otherFrom [l]
  0 matchedBytes# wantedSize~ otherSize~ eq compareBytes.? //
  matchedBytes~ wantedSize~ eq <-? //
  candidateAt; locateWord.. } locateWord$
{ spellingAt~ opsEnd~ eq <-? //
  offsets spellingAt~ wantedFrom [l] widths spellingAt~ wantedSize [l]
  opsEnd~ candidateAt# locateWord.
  candidateAt~ opsEnd~ sub packageCell# writeDecimal. spellingAt; writeOps.. } writeOps$
{ wordByteAt~ wordEnd~ eq <-? //
  ends wordByteAt~ nameByte [l] nameByte~ packageCell# emitCell.
  wordByteAt; writeName.. } writeName$
{ spellingAt~ stop~ eq <-? //
  tokenCode~ packageCell# emitCell.
  widths spellingAt~ nameSize [l] nameSize~ packageCell# emitCell.
  offsets spellingAt~ nameStart [l] nameStart~ wordByteAt#
  wordByteAt~ nameSize~ add wordEnd# writeName.
  tokenCode~ codeStep~ sub tokenCode# spellingAt; writeWords.. } writeWords$
{ haveTable~ 0 eq badPackage.! //
  libraryNumber~ 0 eq badPackage.! //
  0 lineNumber# 0 spellingFrom# scanWords. saveWord.
  lineNumber~ 2 lt badPackage.? //
  offsets wordCount #l wordCount~ opsEnd~ le badPackage.? //
  reservedEnd~ 0 eq badPackage.? //
  opsEnd~ reservedEnd~ eq badPackage.? //
  reservedEnd~ packageCell# writeDecimal. endReserved.
  reservedEnd~ spellingAt# writeOps. finishCommands.
  0 spellingAt# reservedEnd~ stop# -1 tokenCode# 0 codeStep# writeWords.
  opsEnd~ spellingAt# wordCount~ stop# -2 tokenCode# 1 codeStep# writeWords.
  endPackageRow. 1 haveTable# } encodeVocabulary$

{ partAt~ partLength~ eq <-? //
  ends partAt~ partOctet [l] partOctet~ chars l partAt; copySource.. } copySource$
{ manifestAt~ lineEnd~ eq <-? //
  starts manifestAt~ pathOctet [l] pathOctet~ ends l manifestAt; copyPath.. } copyPath$
{ manifestAt~ lineEnd~ eq badPackage.? //
  ends l- copyPath. ends byte_load ends partLength #l
  partLength~ 0 eq badPackage.? // 0 partAt# } readPart$
{ chars packageLength #l packageLength~ 0 eq badPackage.? //
  libraryNumber; libraryNumber~ 2 gt badPackage.? //
  encodeLibrary. endPackageRow. } library$
{ lineEnd~ manifestEnd~ eq <-? //
  starts lineEnd~ lineByte [l] lineByte~ newline~ eq <-? //
  lineEnd; findEnd.. } findEnd$
{Groups share the same source order across tools. Append paths
 after the active manifest so a file read cannot overwrite the
 remaining paths. A group contains only plain source files.} //
{ partAt~ partLength~ eq <-? //
  ends partAt~ groupByte [l] groupByte~ starts l
  partAt; appendGroup.. } appendGroup$
{ manifestAt~ manifestEnd~ ge <-? //
  manifestAt~ lineEnd# findEnd.
  starts manifestAt~ firstByte [l]
  firstByte~ groupMark~ eq badPackage.? //
  firstByte~ entryMark~ eq badPackage.? //
  firstByte~ libraryMark~ eq badPackage.? //
  firstByte~ vocabularyMark~ eq badPackage.? //
  readPart. copySource. manifestAt; groupFiles.. } groupFiles$
{ ⟨outerCursor outerExtent⟩private
  manifestAt~ outerCursor# manifestEnd~ outerExtent#
  starts manifestAt #l appendGroup. starts manifestEnd #l groupFiles.
  outerCursor~ manifestAt# outerExtent~ manifestEnd# } includeGroup$
{ manifestAt; } skipMark$
{ mode~ groupMark~ eq skipMark.? //
  mode~ vocabularyMark~ eq skipMark.? //
  mode~ libraryMark~ eq skipMark.? //
  readPart.
  mode~ vocabularyMark~ eq encodeVocabulary.? //
  mode~ vocabularyMark~ eq <-? //
  mode~ libraryMark~ eq library.? //
  mode~ libraryMark~ eq <-? //
  haveTable~ libraryNumber~ add 0 eq badPackage.! //
  mode~ groupMark~ eq includeGroup.? //
  mode~ groupMark~ eq copySource.! // } includePart$
{ manifestAt~ lineEnd~ eq <-? //
  starts manifestAt~ entryByte [l] entryByte~ chars l manifestAt; copyEntry.. } copyEntry$
{ haveTable~ libraryNumber~ add 0 eq badPackage.! //
  chars packageLength #l packageLength~ 0 eq badPackage.? //
  1 complete# } plainSource$
{ manifestAt; manifestAt~ lineEnd~ eq plainSource.? //
  complete~ 1 eq <-? //
  haveTable~ libraryNumber~ add 0 eq badPackage.? //
  copyEntry. newline~ chars l 1 complete# } finishPackage$
{ manifestAt~ manifestEnd~ ge <-? //
  complete~ 1 eq badPackage.? //
  manifestAt~ lineEnd# findEnd. manifestAt~ lineEnd~ eq badPackage.? //
  starts manifestAt~ mode [l]
  mode~ entryMark~ eq finishPackage.? //
  mode~ entryMark~ eq includePart.! //
  manifestAt; package.. } package$

{The manifest and each part borrow the scanner lists. Release
 them and the vocabulary index before scanning the assembled chars.} //
{ settings. starts byte_stdin starts manifestEnd #l
  0 manifestAt# 0 column# 0 haveTable# 0 complete# 0 libraryNumber# package.
  complete~ 1 eq badPackage.! //
  starts l- ends l- offsets l- widths l- } readPackage$
