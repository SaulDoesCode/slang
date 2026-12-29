{A table uses alternating page sizes. Derive the width from both
 endpoints, then reuse the source slots. Across one twelve-step
 cycle the widest page is fifteen and only odd columns have odd widths.} //
{width~ column~ +} extent$
{within page} {width 0 15 column 0 3}
    {width~ 2 % =~ parity# column~ 2 % =~ parity~ ==} requires
    {extent. =~ 19 <<} law

argc~ 6 % =~ row#
argc~ 4 % =~ column#
row~ column~ * =~ cells#
cells~ 4096 * =~ start#
start~ cells~ + =~ stop#
stop~ start~ - =~ width#
0 start#  0 stop#  0 cells#
extent. =~ 19 << {fits} >? // {overflow} >! //
