{Mark one cell per input word and put a stop marker after the last one.} //
input <_ {~input~} words /l words count #l
10 20 30 40 xs l
{ -7 xs n~ l= } mark$
count~ mark &&&
99 xs count~ l=
xs result l/
{~result~} >
