{Shared token cursor. The scanner reads Unicode scalars and the loop
 reader reads UTF-8 bytes. A span is half open. At EOF start equals length.
 No character in the input is executed.} //
{ {unclosed brace} > 2 <-- } unbrace$
{ {unclosed quote} > 2 <-- } unquote$
{ {unclosed angle} > 2 <-- } unangle$

{ ch~ 32 eq <-? //
  ch~  9 eq <-? //
  ch~ 10 eq <-? //
  ch~ 13 eq <-? //
  0 space# } whitespace$
{ chars pos~ ch [l] 1 space# whitespace. } peek$
{ pos~ length~ ge <-? //
  peek. space~ 0 eq <-? //
  pos; skipspace.. } skipspace$
{ depth; } deeper$
{ depth~ dec depth# } shallower$
{ pos~ length~ ge unbrace.? //
  chars pos~ ch [l] pos;
  ch~ 123 eq deeper.? //
  ch~ 125 eq shallower.? //
  depth~ 0 eq <-? //
  brace.. } brace$
{ pos~ length~ ge unquote.? //
  chars pos~ ch [l] pos;
  ch~ 39 eq <-? //
  quote.. } quote$
{ pos~ length~ ge <-? //
  peek. space~ 1 eq <-? //
  pos; suffix.. } suffix$
{ pos~ length~ ge unangle.? //
  chars pos~ ch [l] pos;
  ch~ 10217 eq <-? //
  angle.. } angle$
{ pos; angle. suffix. } named$
{ 1 depth# brace. } opening$
{ pos~ length~ ge <-? //
  peek. space~ 1 eq <-? //
  pos;
  ch~ 123 eq opening.? //
  depth~ 0 eq <-? //
  ch~ 39 eq quote.? //
  ch~ 39 eq <-? //
  word.. } word$
{ skipspace. pos~ start#
  pos~ length~ ge <-? //
  ch~ initial#
  initial~ 10216 eq named.? //
  initial~ 10216 eq <-? //
  1 depth# word. } nextspan$
