{forks in a chain: a list read only by the next fork is not made; one read twice is} //
args 0 c [l]
{n~ xs l} fill$ c~ fill &&&
3 k#
⟪xs…⟫ x# x~ k~ * =~ 1 + =~ ⨝ us into
⟪us…⟫ u# u~ 7 % =~ ⨝ vs into
⟪vs…⟫ v# v~ v~ * =~ k~ - =~ ⨝ ws into
us \#l =~ >  vs \#l =~ >  ws 4 a [l]  a~ >
⟪xs…⟫ x# x~ 2 / =~ ⨝ ps into
⟪ps…⟫ p# p~ 1 + =~ ⨝ qs into
ps 3 b [l]  qs 3 d [l]  b~ d~ >
⟪xs…⟫ x# x~ x~ * =~ 5 - =~ ⨝ rs into
rs 99 e [l]  rs -1 g [l]  rs 0 h [l]  e~ g~ h~ >
