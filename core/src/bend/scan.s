{Read Unicode scalar values as decimal numbers. Emit half-open plain-token spans.
 Source characters never execute as s words.} //
line <_ {~line~} chars /l chars length #l
0 pos#
{ chars pos~ ch [l]
  0 space#
  ch~ 32 == 1 space#? //
  ch~ 9 == 1 space#? //
  ch~ 10 == 1 space#? //
  ch~ 13 == 1 space#? // } peek$
{ pos~ length~ >>= unbrace.?
  chars pos~ ch [l] pos;
  ch~ 123 == depth;? //
  ch~ 125 == depth:? //
  depth~ 0 == <-? //
  brace. } brace$
{ pos~ length~ >>= unquote.?
  chars pos~ ch [l] pos;
  ch~ 39 == <-? //
  quote. } quote$
{ pos~ length~ >>= <-? //
  peek. space~ 1 == <-? //
  pos; suffix. } suffix$
{ pos~ length~ >>= unangle.?
  chars pos~ ch [l] pos;
  ch~ 10217 == <-? //
  angle. } angle$
{ pos~ length~ >>= <-? //
  peek. space~ 1 == <-? //
  pos;
  ch~ 123 == 1 depth#? 1 ended#? brace.? //
  ended~ 1 == <-? //
  ch~ 39 == quote.? //
  ch~ 39 == <-? //
  word. } word$
{ {unclosed brace} > 2 <-- } unbrace$
{ {unclosed quote} > 2 <-- } unquote$
{ {unclosed angle} > 2 <-- } unangle$
{ pos; angle. suffix. } named$
{ start~ pos~ > } span$
{ pos~ start# 0 ended# 0 depth#
  ch~ 10216 == 1 namedflag#? //
  namedflag~ 1 == named.? //
  namedflag~ 0 == word.? //
  span. } token$
{ pos~ length~ >>= <-? //
  peek. 0 namedflag#
  space~ 1 == pos;? //
  space~ 0 == token.? //
  scan. } scan$
scan.
