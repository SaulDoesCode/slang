{Build a complete compiler source from a manifest on stdin.
 Copy files beneath the working directory verbatim. Use & for a
 group of paths, @ for the vocabulary and + for library bytes,
 and finish with the entry call after !. A lone ! closes an
 unmodified source list. Publish only at the end.} //
{ {invalid source package} > 2 <-- } malformed$
{ 10 newline# 32 blank# 33 entryMark# 38 groupMark# 43 libraryMark# 64 vocabularyMark#
  48 digitZero# 45 negativeMark# 32 rowWidth# } settings$

{The largest cell is one byte. A command code has a leading minus.
 Each cell ends in one space, including the last cell of a row.} //
{ digitValue~ digitZero~ + =~ ascii# ascii~ source l } digitOut$
{ magnitude~ scale~ << <-? //
  magnitude~ scale~ - =~ magnitude# digitValue; dividePlace.. } dividePlace$
{ 0 digitValue# dividePlace. digitOut. } placeOut$
{ 100 scale# placeOut. 1 tensNeeded# } hundredsOut$
{ 10 scale# placeOut. 0 tensNeeded# } tensOut$
{ negativeMark~ source l 0 cell~ - =~ magnitude# } negativeOut$
{ cell~ magnitude# cell~ 0 << negativeOut.? //
  magnitude~ 255 >> malformed.? //
  0 tensNeeded# magnitude~ 100 >>= hundredsOut.? //
  magnitude~ 10 >>= tensOut.? //
  tensNeeded~ 1 == tensOut.? //
  magnitude~ digitValue# digitOut. blank~ source l } decimal$

{Slang row endings: firstSlot#, commands l, chars l and fileBytes l.} //
{ 102 105 114 115 116 83 108 111 116 35 10 source l } endReserved$
{ 99 111 109 109 97 110 100 115 32 108 10 source l } endCommands$
{ 99 104 97 114 115 32 108 10 source l } endVocabulary$
{ 102 105 108 101 66 121 116 101 115 32 108 10 source l } endLibrary$
{ column~ 0 == <-? //
  mode~ libraryMark~ == endLibrary.? //
  mode~ vocabularyMark~ == endVocabulary.? //
  0 column# } endRow$
{ decimal. column; column~ rowWidth~ == endRow.? // } emitCell$
{ fileAt~ fileSize~ == <-? //
  contents fileAt~ octet [l] octet~ cell# emitCell. fileAt; packBytes.. } packBytes$

{The first line declares reserved names. The second orders the
 operations needed by the emitter. The remaining words define the
 complete command numbering used for recognition and rejection.} //
{ offsets reservedEnd #l } saveReserved$
{ offsets opsEnd #l } saveOps$
{ lineNumber; } nextLine$
{ spellingFrom~ fileAt~ == <-? //
  spellingFrom~ offsets l fileAt~ spellingFrom~ - =~ spellingSize#
  spellingSize~ widths l } saveWord$
{ lineNumber~ 0 == saveReserved.? //
  lineNumber~ 1 == saveOps.? //
  nextLine. } closeLine$
{ saveWord. character~ newline~ == closeLine.? //
  fileAt~ 1 + =~ spellingFrom# } separate$
{ fileAt~ fileSize~ == <-? //
  contents fileAt~ character [l]
  character~ blank~ <<= separate.? //
  fileAt; scanWords.. } scanWords$
{ compared~ wantedSize~ == <-? //
  wantedFrom~ compared~ + =~ leftAt# contents leftAt~ leftByte [l]
  otherFrom~ compared~ + =~ rightAt# contents rightAt~ rightByte [l]
  leftByte~ rightByte~ == <-! //
  compared; compareBytes.. } compareBytes$
{ probe~ wordCount~ == malformed.? //
  widths probe~ otherSize [l] offsets probe~ otherFrom [l]
  0 compared# wantedSize~ otherSize~ == compareBytes.? //
  compared~ wantedSize~ == <-? //
  probe; locateWord.. } locateWord$
{ spelling~ opsEnd~ == <-? //
  offsets spelling~ wantedFrom [l] widths spelling~ wantedSize [l]
  opsEnd~ probe# locateWord.
  probe~ opsEnd~ - =~ cell# decimal. spelling; writeOps.. } writeOps$
{ wordAt~ wordEnd~ == <-? //
  contents wordAt~ nameByte [l] nameByte~ cell# emitCell.
  wordAt; writeName.. } writeName$
{ spelling~ stop~ == <-? //
  code~ cell# emitCell.
  widths spelling~ nameSize [l] nameSize~ cell# emitCell.
  offsets spelling~ nameStart [l] nameStart~ wordAt#
  wordAt~ nameSize~ + =~ wordEnd# writeName.
  code~ step~ - =~ code# spelling; writeWords.. } writeWords$
{ haveTable~ 0 == malformed.! //
  0 lineNumber# 0 spellingFrom# scanWords. saveWord.
  lineNumber~ 2 << malformed.? //
  offsets wordCount #l wordCount~ opsEnd~ <<= malformed.? //
  reservedEnd~ 0 == malformed.? //
  opsEnd~ reservedEnd~ == malformed.? //
  reservedEnd~ cell# decimal. endReserved.
  reservedEnd~ spelling# writeOps. endCommands.
  0 spelling# reservedEnd~ stop# -1 code# 0 step# writeWords.
  opsEnd~ spelling# wordCount~ stop# -2 code# 1 step# writeWords.
  endRow. 1 haveTable# } vocabulary$

{ fileAt~ fileSize~ == <-? //
  contents fileAt~ sourceByte [l] sourceByte~ source l fileAt; copySource.. } copySource$
{ cursor~ lineEnd~ == <-? //
  manifest cursor~ pathByte [l] pathByte~ contents l cursor; copyPath.. } copyPath$
{ cursor~ lineEnd~ == malformed.? //
  contents l- copyPath. contents byte_load contents fileSize #l
  fileSize~ 0 == malformed.? // 0 fileAt# } readPart$
{ haveTable~ 1 == malformed.! //
  packBytes. endRow. } library$
{ lineEnd~ extent~ == <-? //
  manifest lineEnd~ lineByte [l] lineByte~ newline~ == <-? //
  lineEnd; findEnd.. } findEnd$
{Groups share the same source order across tools. Append paths
 after the active manifest so a file read cannot overwrite the
 remaining paths. A group contains only plain source files.} //
{ fileAt~ fileSize~ == <-? //
  contents fileAt~ groupByte [l] groupByte~ manifest l
  fileAt; appendGroup.. } appendGroup$
{ cursor~ extent~ >>= <-? //
  cursor~ lineEnd# findEnd.
  manifest cursor~ firstByte [l]
  firstByte~ groupMark~ == malformed.? //
  firstByte~ entryMark~ == malformed.? //
  firstByte~ libraryMark~ == malformed.? //
  firstByte~ vocabularyMark~ == malformed.? //
  readPart. copySource. cursor; groupFiles.. } groupFiles$
{ cursor~ outerCursor# extent~ outerExtent#
  manifest cursor #l appendGroup. manifest extent #l groupFiles.
  outerCursor~ cursor# outerExtent~ extent# } includeGroup$
{ cursor; } skipMark$
{ mode~ groupMark~ == skipMark.? //
  mode~ vocabularyMark~ == skipMark.? //
  mode~ libraryMark~ == skipMark.? //
  readPart.
  mode~ vocabularyMark~ == vocabulary.? //
  mode~ vocabularyMark~ == <-? //
  mode~ libraryMark~ == library.? //
  mode~ libraryMark~ == <-? //
  haveTable~ 0 == malformed.! //
  mode~ groupMark~ == includeGroup.? //
  mode~ groupMark~ == copySource.! // } includePart$
{ cursor~ lineEnd~ == <-? //
  manifest cursor~ entryByte [l] entryByte~ source l cursor; copyEntry.. } copyEntry$
{ haveTable~ 0 == malformed.! //
  source size #l size~ 0 == malformed.? //
  1 complete# } plainSource$
{ cursor; cursor~ lineEnd~ == plainSource.? //
  complete~ 1 == <-? //
  haveTable~ 1 == malformed.! //
  copyEntry. newline~ source l 1 complete# } entry$
{ cursor~ extent~ >>= <-? //
  complete~ 1 == malformed.? //
  cursor~ lineEnd# findEnd. cursor~ lineEnd~ == malformed.? //
  manifest cursor~ mode [l]
  mode~ entryMark~ == entry.? //
  mode~ entryMark~ == includePart.! //
  cursor; package.. } package$

settings. manifest byte_stdin manifest extent #l
0 cursor# 0 column# 0 haveTable# 0 complete# package.
complete~ 1 == malformed.! //
source byte_stdout
