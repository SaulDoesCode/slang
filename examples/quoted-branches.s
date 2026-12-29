{Keep one value below each comparison. Each quotation receives
 that value and leaves one result for the next comparison.} //
std/core.s.

{dup 0 lt {neg} when}              'magnitude' ><
{dup 10 lt {inc} {2 mul} if}       'step' ><
{dup 20 lt {dec} unless}           'limitstep' ><

input <_
input~ magnitude step limitstep >
