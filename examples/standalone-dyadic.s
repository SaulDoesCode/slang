std/line.s.
{n~ xs l} fill$ argc~ fill &&&
⟪xs…⟫ 2 * =~ 1 + =~ ⨝ odds into
odds lsum 7 - =~ 8 / =~ 0.25 + =~ score#
{score~ 0.5 * =~ 0.125 + =~ >} high$
{score~ 0.25 - =~ >} low$
score~ 0.5 >>= high.? low.! //
