{Read a byte class width and one stop flag per state.
 A zero output stride tells the scanner to use precomputed row offsets.} //
{ wordSettings.
  widthLine <_ {~widthLine~} widths /l widths :count #l
  :count~ 1 eq badLayout.! //
  widths 0 width [l]
  width~ 1 lt badLayout.? //
  width~ byteValues~ gt badLayout.? //
  mask <_ {~mask~} stops /l stops walkStates #l
  walkStates~ 1 lt badLayout.? //
  walkStates~ stopBit~ gt badLayout.? //
  width~ stride# 1 stateStep# } readLayout$

{ wordIndex~ walkStates~ eq <-? //
  10 output l appendWord.
  wordIndex; writeReplacements.. } writeReplacements$
{ stride~ > 0 wordIndex# writeReplacements. flushRows. } publishLayout$
