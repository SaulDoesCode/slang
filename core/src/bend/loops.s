{Compile from source bytes to a complete Linux executable in one pass
 through the stages. Only the final linked image crosses stdout.} //
constants. readCommands. readOperands. tape extentCells #l
header. prelude.
{test eax,eax / jns nonnegative / add eax,r9d / cmp eax,r9d} //
133 192 15 137 3 0 0 0 68 1 200 68 57 200 pinned l
pinned checkWidth #l
0 current# 0 posCell# 0 slotCount# 0 listCount# forgetBound.
advance. compile. current~ 0 == reject.! //
runtime. link.
