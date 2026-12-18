{Prove the maximum absolute numerator or return -1. All inputs are
 exact nonnegative integers. A rounded product equal to 2^53 could
 be 2^53+1. An exact factor of 2^53 excludes that case.} //
kind <_ x <_ amount <_
9007199254740992 ceiling#
{ result~ 0 == <-? //
  result~ factor~ * =~ result#
  result~ ceiling~ >> -1 result#? <-? //
  result~ ceiling~ == <-! //
  ceiling~ factor~ % =~ 0 == -1 result#! // } multiply$
{ result~ 0 << <-? // multiply. } step$
{ ceiling~ amount~ - =~ x~ << -1 result#? <-? //
  x~ amount~ + =~ result# } addbound$
{ amount~ factor# x~ result# multiply. } mulbound$
{ 1 result# amount~ 0 == <-? //
  x~ result# x~ 1 <<= <-? //
  amount~ 53 >> -1 result#? <-? //
  x~ factor# amount~ 1 - =~ step &&& } product$
{ x~ result# 5 factor# amount~ step &&&
  result~ ceiling~ >>= -1 result#? // } decimal$
{~kind~} add = addbound.? //
{~kind~} mul = mulbound.? //
{~kind~} product = product.? //
{~kind~} decimal = decimal.? //
{Linux bounds include the argv pointers. Use 2^20 as a conservative
 ceiling for dynamic counts. A range of length zero has bound zero.} //
{ x~ result# amount~ 1 == 1048576 result#? //
  result~ 0 >> result:? // } indices$
{ fields n~ entry [l]
  entry~ result~ >> entry~ result#? // } maxitem$
{ 0 result# {~x~} fields /l amount~ maxitem &&& } literal$
{ result~ 0 >> <-? //
  factor~ 65536 >> <-? //
  x~ factor~ * =~ scaled#
  scaled~ 1 % =~ 0 == factor~ result#? //
  factor~ 2 * =~ factor# } refine$
{ -1 result# amount~ factor# 17 refine &&& } grid$
{ x~ result# amount~ x~ >> amount~ result#? // } common$
{~kind~} indices = indices.? //
{~kind~} literal = literal.? //
{~kind~} grid = grid.? //
{~kind~} common = common.? //
{Read the assembler's lane instruction pairs. A selector saves its
 input while checking the predicate, then starts both arms at that
 bound. Join by maximum. A failed proof stops all later instructions.} //
{ ceiling~ factor~ - =~ result~ << -1 result#? <-? //
  result~ factor~ + =~ result# } grow$
{ {~arg~} argc = limit~ factor#? <-? //
  arg~ factor# factor~ 0 << 0 factor~ - =~ factor#? // } magnitude$
{ result~ inputs l } saveinput$
{ inputs -1 saved [l] saved~ result# } restart$
{ result~ arms l restart. } otherarm$
{ arms -l $~ result~ >> $~ result#? // inputs -l // } joinarms$
{ result~ 0 << <-? //
  fields pos~ op [l] pos; fields pos~ arg [l] pos;
  {begin 1 original 2 yes 3 no 4 eq 5 lt 5 gt 5 le 5 ge 5 enter 6 leave 6 mul 7 add 8 sub 8} {~op~} 0 ?) action#
  action~ 0 == -1 result#? <-? //
  action~ 1 == saveinput.? //
  action~ 2 == saveinput.? source~ result#? //
  action~ 3 == restart.? //
  action~ 4 == otherarm.? //
  action~ 5 == joinarms.? //
  action~ 7 << <-? //
  magnitude.
  action~ 7 == multiply.? //
  action~ 8 == grow.? // } laneop$
{ {~x~} fields /l fields 0 source [l] fields 1 limit [l]
  2 pos# source~ result# amount~ laneop &&& } lanebound$
{~kind~} {lane} = lanebound.? //
{~result~} >_
