args 0 count [l]  args 1 rounds [l]  args 2 mode [l]
{n~ xs l} fill$  count~ fill &&&
{⟪xs…⟫ 2 \* =~ 1 \+ =~ 3 \/ =~ ⨝ xs into} once$
rounds~ once.
{xs values l/ values~ >} showall$
mode~ dump = showall.?
xs \#l =~ >  xs 5 sample [l]  sample~ >
