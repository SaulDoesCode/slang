{Inherit one packed row, override a column and install the result.
 With no arguments inherit row 1. With arguments inherit row 0.} //
{0000 0100} {0200 0380} rows l
0 parent# argc~ 0 == 1 parent#? //
rows parent~ base [l]
{~base~} row /l
{0480} row parent~ l=
row packed l/
{~packed~} rows 0 l=
rows 0 result [l]
{~result~} >
