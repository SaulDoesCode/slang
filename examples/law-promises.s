{Two calls advance x. The middle call observes the first write.
 Only the matching script, comparison and bound can cover a site.} //
std/core.s.
{x~ 1 + =~ x#} step$
{x~ 0 +} sample$

{first steps} {x 0 3} {step. =~ 6 <<} law
{low end}     {x 2 3} {step. =~ 6 <<=} law
{sampled}     {x 1 4} {sample. =~ 6 <<=} law
{high end}    {x 4 5} {step. =~ 6 <<=} law

argc~ 4 mod x#
step.   =~ 6 <<  {first}  >? // {missA} >! //
sample. =~ 6 <<= {second} >? // {missB} >! //
x~ inc x#
step. =~ 6 <<= {third} >? // {missC} >! //
x~ >
