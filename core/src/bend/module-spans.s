{Static import grammar shared by the graph checker and the native
 reader. Work in byte spans. Never call code supplied by a module.} //
{ {expected literal module declaration} > 2 <-- } malformed$
{ chars usingStart #l 117 115 105 110 103 chars l
  chars moduleStart #l 109 111 100 117 108 101 chars l } importWords$
{ compared~ wordSize~ == <-? //
  wordFrom~ compared~ + =~ wordAt# keyword~ compared~ + =~ keywordAt#
  chars wordAt~ sourceByte [l] chars keywordAt~ keywordByte [l]
  sourceByte~ keywordByte~ == <-! //
  compared; matchWord.. } matchWord$
{ 0 matchedWord# wordTo~ wordFrom~ - =~ wordWidth#
  wordWidth~ wordSize~ == <-! //
  0 compared# matchWord.
  compared~ wordSize~ == <-! //
  1 matchedWord# } keywordMatch$
{ start~ wordFrom# pos~ wordTo# } tokenRange$
{ tokenRange. usingStart~ keyword# 5 wordSize# keywordMatch. } usingWord$
{ nextspan. start~ length~ == malformed.? //
  chars start~ braceByte [l] braceByte~ 123 == malformed.! //
  start~ 1 + =~ inside# pos~ 1 - =~ boundary# } required$
{ required. inside~ exportsFrom# boundary~ exportsTo#
  required. inside~ implementationFrom# boundary~ implementationTo#
  nextspan. tokenRange. moduleStart~ keyword# 6 wordSize# keywordMatch.
  matchedWord~ 1 == malformed.! //
  nextspan. start~ length~ == malformed.! // } moduleSpans$
