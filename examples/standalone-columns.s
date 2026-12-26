{Each position on the first line names a destination.
 Read the corresponding signed value from the second line.
 The third line holds the initial row. Later writes win.} //
indices <_ values <_ initial <_
{~indices~} targets /l targets count #l
{~values~} weights /l
{~initial~} result /l
{ 0 slot@ 0 weight@
  targets n~ slot [l]
  weights n~ weight [l]
  {~weight~} result {~slot~} l= } install$
count~ install &&&
result packed l/ {~packed~} >
