args 0 seed [l] {~seed~} 0 + =~ sign#
{n~ xs l} fill$ 101 fill &&&
{⟪xs…⟫ 2 * =~ 3 - =~ ⨝ ys into} ms$
{⟪xs…⟫ 2 * =~ 3 + =~ ⨝ ys into} ma$
{⟪xs…⟫ 2 + =~ 3 - =~ ⨝ ys into} asub$
{⟪xs…⟫ 2 + =~ 3 + =~ ⨝ ys into} aa$
{sign~ 0 << ms.? ma.! 1 1 ==} scale$
{sign~ 0 << asub.? aa.!} offset$
argc~ 2 == scale.? offset.!
ys o l/ {~o~} >
