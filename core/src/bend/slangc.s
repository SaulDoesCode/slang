{The installer appends the shared command and reserved word tables
 after the source, in the same format as the diagnostic reader.} //
{ mapCommands. readProgram. compileImage.
  0 writerIndex# checkWriters. finishImage. image byte_stdout } assemble$
constants. prepareOperands.
chars byte_stdin chars sourceLength #l
ordinaryContinuation. 0 remaining# 0 offsetInSource# validateSource.
remaining~ 0 == invalid.! //
