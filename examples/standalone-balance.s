std/line.s.
{n~ xs l} fill$ argc~ fill &&&
⟪xs…⟫ 3 / =~ 0.1 + =~ ⨝ weights into
weights lsum total#
xs lsum 7 / =~ baseline#
total~ baseline~ - =~ score#
{score~ 1.2 * =~ >} high$
{score~ 0.2 - =~ >} low$
score~ 0.75 >>= high.? low.! //
