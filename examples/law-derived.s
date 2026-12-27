{Two offsets into the same sequence. The larger grows twice as fast.} //
{x~ y~ -} gap$
{nearby} {x 1 11 y 1 6} {x~ y~ - =~ y~ <<} requires {gap. =~ 6 <<} law
argc~ 6 % =~ raw#
raw~ 1 + =~ shifted#
raw~ shifted~ + =~ x#
x~ raw~ - =~ y#
99 raw#
gap. =~ 6 << {fits} >? // {overflow} >! //
