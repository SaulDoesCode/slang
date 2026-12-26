{Read the child, column and destination as word counts on three lines.} //
a <_ b <_ c <_
{~a~} aa /l aa current #l
1 0 -1 parents l
parents current~ parent [l]
{~b~} bb /l bb column #l
{~c~} cc /l cc state #l
{0000 0100} {0200 0380} {0400 0500} rows l
{0000 0000} base@
rows parent~ base [l]
{~base~} row /l
{0680} {0700} words l
{FFFF} word@
words parent~ word [l]
{~word~} row column~ l=
row packed l/
{~packed~} rows state~ l=
rows 2 result [l]
{~result~} >
