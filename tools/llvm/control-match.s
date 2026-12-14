args 0 key [l]
{raw| 2 * =~} {2 / =~ raw#} level proxy
{~key~} {quiet} {0} {normal} {10} {loud} {16} {4} match level.set..
level.get.. 8 {>>} check loud#
0 1 ==
loud~ {level.get..} {0} guard >
{ow-false} >! //
