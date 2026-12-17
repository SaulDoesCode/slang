std/line.s.
{n~ xs l} fill$ argc~ fill &&&
⟪xs…⟫ 2 * =~ 3 - =~ ⨝ values into
values lsum total#
values lmax peak#
{total~ 2 * =~ >} scaled$
{peak~ 1 + =~ >} raised$
total~ peak~ >> scaled.? raised.! //
