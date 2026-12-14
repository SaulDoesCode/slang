args 0 count [l]  args 1 a [l]  a~ 0 + =~ gain#
{n~ xs l} fill$ count~ fill &&&
⟪xs…⟫ gain~ * =~ 0.25 + =~ ⨝ ys into
args 2 mode [l]
{ys all l/ all~ >  xs old l/ old~ >} showall$
mode~ dump = showall.?
ys 0 first [l]  ys -1 last [l]  xs -1 original [l]
first~ last~ original~ >
