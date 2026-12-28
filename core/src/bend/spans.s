{Shared token cursor. The scanner reads Unicode scalars and the loop
 reader reads UTF-8 bytes. A span is half open. At EOF start equals length.
 No character in the input is executed.} //
{ {unclosed brace} > 2 <-- } unbrace$
{ {unclosed quote} > 2 <-- } unquote$
{ {unclosed angle} > 2 <-- } unangle$

{ ch~ 32 == <-? //
  ch~  9 == <-? //
  ch~ 10 == <-? //
  ch~ 13 == <-? //
  0 space# } whitespace$
{ chars pos~ ch [l] 1 space# whitespace. } peek$
{ pos~ length~ >>= <-? //
  peek. space~ 0 == <-? //
  pos; skipspace.. } skipspace$
{ depth; } deeper$
{ depth~ 1 - =~ depth# } shallower$
{ pos~ length~ >>= unbrace.? //
  chars pos~ ch [l] pos;
  ch~ 123 == deeper.? //
  ch~ 125 == shallower.? //
  depth~ 0 == <-? //
  brace.. } brace$
{ pos~ length~ >>= unquote.? //
  chars pos~ ch [l] pos;
  ch~ 39 == <-? //
  quote.. } quote$
{ pos~ length~ >>= <-? //
  peek. space~ 1 == <-? //
  pos; suffix.. } suffix$
{ pos~ length~ >>= unangle.? //
  chars pos~ ch [l] pos;
  ch~ 10217 == <-? //
  angle.. } angle$
{ pos; angle. suffix. } named$
{ 1 depth# brace. } opening$
{ pos~ length~ >>= <-? //
  peek. space~ 1 == <-? //
  pos;
  ch~ 123 == opening.? //
  depth~ 0 == <-? //
  ch~ 39 == quote.? //
  ch~ 39 == <-? //
  word.. } word$
{ skipspace. pos~ start#
  pos~ length~ >>= <-? //
  ch~ initial#
  initial~ 10216 == named.? //
  initial~ 10216 == <-? //
  1 depth# word. } nextspan$
