{Retain the mapped list, then clear the original before reduction.} //
std/line.s.
{n~ xs l} fill$ argc~ fill &&&
⟪xs…⟫ 2 * =~ 1 + =~ ⨝ odds into
odds saved \lcopy
odds \l-
saved lsum >
