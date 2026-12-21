{x~ 3 *} triple$
{triple. =~ 1 +} gain$
{gain fits a byte} {x 0 255} {x~ 85 <<} requires {gain. =~ 256 <<} law
{gain is bounded} {x 0 255} {gain. =~ 766 <<=} law
argc~ 256 % =~ x# gain. =~ 766 <<= {bounded} >? {overflow} >! //
