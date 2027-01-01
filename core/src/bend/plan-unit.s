{The largest row offset must fit below the stop bit.} //
{ 0 stride# width~ stateStep# } useOffsets$

mode <_ {~mode~} {unit} = badLayout.! //
readLayout.
walkStates~ dec width~ mul stopBit~ lt useOffsets.? //
prepareWords. publishLayout.
