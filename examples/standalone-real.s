std/line.s.
{n~ xs l} fill$ argc~ fill &&&
⟪xs…⟫ 2 * =~ 1 + =~ ⨝ odds into
odds lsum 7 - =~ 3 / =~ 0.1 + =~ score#
{score~ 1.2 * =~ >} high$
{score~ 0.2 - =~ >} low$
score~ 0.75 >>= high.? low.! //
