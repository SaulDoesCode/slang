{Expose the same tape for standalone reader diagnostics.} //
{ at~ cells~ eq <-? //
  tape at~ itemTag [l] at;
  tape at~ itemArgument [l] at;
  itemTag~ itemArgument~ >
  showRows.. } showRows$
readOperands. tape cells #l 0 at# showRows.
