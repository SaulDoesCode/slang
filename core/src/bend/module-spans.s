{Static import grammar shared by the graph checker and the native
 reader. Work in byte spans. Never call code supplied by a module.} //
{ {expected literal module declaration} > 2 <-- } malformed$
{ chars usingStart #l 117 115 105 110 103 chars l
  chars moduleStart #l 109 111 100 117 108 101 chars l } importWords$
{ compared~ wordSize~ eq <-? //
  wordFrom~ compared~ add wordAt# keyword~ compared~ add keywordAt#
  chars wordAt~ sourceByte [l] chars keywordAt~ keywordByte [l]
  sourceByte~ keywordByte~ eq <-! //
  compared; matchWord.. } matchWord$
{ 0 matchedWord# wordTo~ wordFrom~ sub wordWidth#
  wordWidth~ wordSize~ eq <-! //
  0 compared# matchWord.
  compared~ wordSize~ eq <-! //
  1 matchedWord# } keywordMatch$
{ start~ wordFrom# pos~ wordTo# } tokenRange$
{ tokenRange. usingStart~ keyword# 5 wordSize# keywordMatch. } usingWord$
{ nextspan. start~ length~ eq malformed.? //
  chars start~ braceByte [l] braceByte~ openBrace~ eq malformed.! //
  start~ inc inside# pos~ dec boundary# } required$
{ required. inside~ exportsFrom# boundary~ exportsTo#
  required. inside~ implementationFrom# boundary~ implementationTo#
  nextspan. tokenRange. moduleStart~ keyword# 6 wordSize# keywordMatch.
  matchedWord~ 1 eq malformed.! //
  nextspan. start~ length~ eq malformed.! // } moduleSpans$
