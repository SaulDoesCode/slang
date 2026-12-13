{std/line.s words over lines read from input: each runs in s3 native, with the machine's output} //
std/line.s.
{ln <_  eof~ 1 == <-?
 ln~ ws /l
 ws spill rev >
 ws spill sum >
 ws spill most >
 ws spill {2 mul} map >
 ws spill {2 mod 0 eq} filter >
 ws spill {2 mod 0 eq} filter {dup mul} map sum >
 ws spill count >
 ws spill gs gather  gs \#l =~ >
 more.} more$
more.
