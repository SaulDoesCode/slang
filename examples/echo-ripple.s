{A radial opacity table. Each lane receives squared pixel distance from the impact.} //
args 0 sizeArg [l] {~sizeArg~} 0 + =~ radius#
{n~ distances l} fill$ 2049 fill &&&
⟪distances…⟫ d# radius~ radius~ * =~ center# d~ center~ - =~ delta# delta~ 0 {<<} check {0 delta~ - =~} {delta~} guard away# away~ 5 * =~ fall# 248 fall~ - =~ light# light~ 0 {>>} check {light~} {0} guard ⨝ opacity into
opacity values l/ {~values~} >
