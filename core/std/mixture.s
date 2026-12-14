{std/mixture.s  named choices and independent readings of a value} //
std/core.s.
0 \( _mixture.s~ 1 \= \) <-?
0 \( 1 _mixture.s#

{A mixture is an ordinary list of three quotations. No quotation runs here.} //
{4 \( :name@ :no@ :yes@ :test@
  {} {~:name~} \/l
  {~:test~} {~:yes~} {~:no~} {~:name~} \l
\)} 'mix' ><

{Expose the decision as material. Fail on a missing or malformed triple.} //
{1 \( :name@
  1 0 drop? nip! :prior@
  {~:name~} :size \#l {~:size~} 3 \== :invalid-mixture@!
  {~:name~} 0 :test \[l]
  {~:name~} 1 :yes \[l]
  {~:name~} 2 :no \[l]
  {~:prior~} 1 \==
  {~:test~} {~:yes~} {~:no~}
\)} 'non' ><
{:dest@ non {~:dest~} mix} 'clone' ><

{Evaluate the predicate on a copy and choose one quotation before running it.} //
{4 \( :no@ :yes@ :test@
  dup 1 \( {~:test~} \~ \// \)
  {~:yes~} {~:no~} if
\)} '_choose' ><
{non _choose} 'decide' ><
{non swap _choose} 'residue' ><
{:other@ non rot drop {~:other~} rot rot _choose} 'heresy' ><

{Lane-local writes stay in their lane. External effects are still real.} //
{2 \( ⟪drop¦\~⟫ ⨝ \// collect \)} 'unilateral' ><
{non rot drop 3 \( ⟪drop¦nip⟫ \~ ⨝ \// collect \)} 'dualize' ><
{:read@ dualize 2 \( {~:read~} \~ \)} 'according' ><
{dualize sub} 'difference' ><
{difference abs} 'discrepancy' ><
{dualize eq 1 0 drop? nip!} 'coincide' ><

\)
