std/core.s.

{Build a complete compiler source from a manifest on stdin.
 Copy files beneath the working directory verbatim. Use & for a
 group of paths, @ for an optional vocabulary, + for library bytes,
 and finish with the entry call after !. A lone ! closes an
 unmodified source list. Publish only at the end.} //
{ {invalid source package} > 2 <-- } malformed$
{ 10 newline# 32 blank# 33 entryMark# 38 groupMark# 43 libraryMark# 64 vocabularyMark#
  48 digitZero# 45 negativeMark# 32 rowWidth# } settings$

{Write a signed byte as decimal followed by one space. Use the
 original magnitude to decide whether to keep a zero tens digit.
 Only the remainder, place and current digit cross helper calls.} //
{ ⟨ascii⟩private
  digit~ digitZero~ add ascii# ascii~ source l } emitDigit$
{ remainder~ place~ lt <-? //
  remainder~ place~ sub remainder# digit; dividePlace.. } dividePlace$
{ 0 digit# dividePlace. emitDigit. } emitPlace$
{ 100 place# emitPlace. } hundreds$
{  10 place# emitPlace. } tens$
{ negativeMark~ source l cell~ neg remainder# } emitSign$
{ ⟨magnitude⟩private
  cell~ remainder# cell~ 0 lt emitSign.? //
  remainder~ magnitude# magnitude~ 255 gt malformed.? //
  magnitude~ 100 ge hundreds.? //
  magnitude~  10 ge tens.? //
  remainder~ digit# emitDigit. blank~ source l } decimal$

{Slang row endings: firstSlot#, commands l, chars l and fileBytes l.} //
{ 102 105 114 115 116 83 108 111 116 35 10 source l } endReserved$
{ 99 111 109 109 97 110 100 115 32 108 10 source l } endCommands$
{ 99 104 97 114 115 32 108 10 source l } endVocabulary$
{ 102 105 108 101 66 121 116 101 115 32 108 10 source l } endCore$
{ 101 120 116 114 97 115 32 108 10 source l } endLine$  {extras l} //
{ libraryNumber~ 1 eq endCore.? //
  libraryNumber~ 2 eq endLine.? // } endLibrary$
{ column~ 0 eq <-? //
  mode~ libraryMark~ eq endLibrary.? //
  mode~ vocabularyMark~ eq endVocabulary.? //
  0 column# } endRow$
{ decimal. column; column~ rowWidth~ eq endRow.? // } emitCell$
{ fileAt~ fileSize~ eq <-? //
  contents fileAt~ octet [l] octet~ cell# emitCell. fileAt; packBytes.. } packBytes$

{The first line declares reserved names. The second orders the
 operations needed by the emitter. The remaining words define the
 complete command numbering used for recognition and rejection.} //
{ offsets reservedEnd #l } saveReserved$
{ offsets opsEnd #l } saveOps$
{ lineNumber; } nextLine$
{ ⟨width⟩private
  spellingFrom~ fileAt~ eq <-? //
  spellingFrom~ offsets l fileAt~ spellingFrom~ sub width#
  width~ widths l } saveWord$
{ lineNumber~ 0 eq saveReserved.? //
  lineNumber~ 1 eq saveOps.? //
  nextLine. } closeLine$
{ saveWord. character~ newline~ eq closeLine.? //
  fileAt~ inc spellingFrom# } separate$
{ fileAt~ fileSize~ eq <-? //
  contents fileAt~ character [l]
  character~ blank~ le separate.? //
  fileAt; scanWords.. } scanWords$
{ ⟨leftAt rightAt⟩private
  compared~ wantedSize~ eq <-? //
  wantedFrom~ compared~ add leftAt# contents leftAt~ leftByte [l]
  otherFrom~ compared~ add rightAt# contents rightAt~ rightByte [l]
  leftByte~ rightByte~ eq <-! //
  compared; compareBytes.. } compareBytes$
{ probe~ wordCount~ eq malformed.? //
  widths probe~ otherSize [l] offsets probe~ otherFrom [l]
  0 compared# wantedSize~ otherSize~ eq compareBytes.? //
  compared~ wantedSize~ eq <-? //
  probe; locateWord.. } locateWord$
{ spelling~ opsEnd~ eq <-? //
  offsets spelling~ wantedFrom [l] widths spelling~ wantedSize [l]
  opsEnd~ probe# locateWord.
  probe~ opsEnd~ sub cell# decimal. spelling; writeOps.. } writeOps$
{ wordAt~ wordEnd~ eq <-? //
  contents wordAt~ nameByte [l] nameByte~ cell# emitCell.
  wordAt; writeName.. } writeName$
{ spelling~ stop~ eq <-? //
  code~ cell# emitCell.
  widths spelling~ nameSize [l] nameSize~ cell# emitCell.
  offsets spelling~ nameStart [l] nameStart~ wordAt#
  wordAt~ nameSize~ add wordEnd# writeName.
  code~ step~ sub code# spelling; writeWords.. } writeWords$
{ haveTable~ 0 eq malformed.! //
  libraryNumber~ 0 eq malformed.! //
  0 lineNumber# 0 spellingFrom# scanWords. saveWord.
  lineNumber~ 2 lt malformed.? //
  offsets wordCount #l wordCount~ opsEnd~ le malformed.? //
  reservedEnd~ 0 eq malformed.? //
  opsEnd~ reservedEnd~ eq malformed.? //
  reservedEnd~ cell# decimal. endReserved.
  reservedEnd~ spelling# writeOps. endCommands.
  0 spelling# reservedEnd~ stop# -1 code# 0 step# writeWords.
  opsEnd~ spelling# wordCount~ stop# -2 code# 1 step# writeWords.
  endRow. 1 haveTable# } vocabulary$

{ fileAt~ fileSize~ eq <-? //
  contents fileAt~ sourceByte [l] sourceByte~ source l fileAt; copySource.. } copySource$
{ cursor~ lineEnd~ eq <-? //
  manifest cursor~ pathByte [l] pathByte~ contents l cursor; copyPath.. } copyPath$
{ cursor~ lineEnd~ eq malformed.? //
  contents l- copyPath. contents byte_load contents fileSize #l
  fileSize~ 0 eq malformed.? // 0 fileAt# } readPart$
{ source size #l size~ 0 eq malformed.? //
  libraryNumber; libraryNumber~ 2 gt malformed.? //
  packBytes. endRow. } library$
{ lineEnd~ extent~ eq <-? //
  manifest lineEnd~ lineByte [l] lineByte~ newline~ eq <-? //
  lineEnd; findEnd.. } findEnd$
{Groups share the same source order across tools. Append paths
 after the active manifest so a file read cannot overwrite the
 remaining paths. A group contains only plain source files.} //
{ fileAt~ fileSize~ eq <-? //
  contents fileAt~ groupByte [l] groupByte~ manifest l
  fileAt; appendGroup.. } appendGroup$
{ cursor~ extent~ ge <-? //
  cursor~ lineEnd# findEnd.
  manifest cursor~ firstByte [l]
  firstByte~ groupMark~ eq malformed.? //
  firstByte~ entryMark~ eq malformed.? //
  firstByte~ libraryMark~ eq malformed.? //
  firstByte~ vocabularyMark~ eq malformed.? //
  readPart. copySource. cursor; groupFiles.. } groupFiles$
{ ⟨outerCursor outerExtent⟩private
  cursor~ outerCursor# extent~ outerExtent#
  manifest cursor #l appendGroup. manifest extent #l groupFiles.
  outerCursor~ cursor# outerExtent~ extent# } includeGroup$
{ cursor; } skipMark$
{ mode~ groupMark~ eq skipMark.? //
  mode~ vocabularyMark~ eq skipMark.? //
  mode~ libraryMark~ eq skipMark.? //
  readPart.
  mode~ vocabularyMark~ eq vocabulary.? //
  mode~ vocabularyMark~ eq <-? //
  mode~ libraryMark~ eq library.? //
  mode~ libraryMark~ eq <-? //
  haveTable~ libraryNumber~ add 0 eq malformed.! //
  mode~ groupMark~ eq includeGroup.? //
  mode~ groupMark~ eq copySource.! // } includePart$
{ cursor~ lineEnd~ eq <-? //
  manifest cursor~ entryByte [l] entryByte~ source l cursor; copyEntry.. } copyEntry$
{ haveTable~ libraryNumber~ add 0 eq malformed.! //
  source size #l size~ 0 eq malformed.? //
  1 complete# } plainSource$
{ cursor; cursor~ lineEnd~ eq plainSource.? //
  complete~ 1 eq <-? //
  haveTable~ libraryNumber~ add 0 eq malformed.? //
  copyEntry. newline~ source l 1 complete# } entry$
{ cursor~ extent~ ge <-? //
  complete~ 1 eq malformed.? //
  cursor~ lineEnd# findEnd. cursor~ lineEnd~ eq malformed.? //
  manifest cursor~ mode [l]
  mode~ entryMark~ eq entry.? //
  mode~ entryMark~ eq includePart.! //
  cursor; package.. } package$

settings. manifest byte_stdin manifest extent #l
0 cursor# 0 column# 0 haveTable# 0 complete# 0 libraryNumber# package.
complete~ 1 eq malformed.! //
source byte_stdout
