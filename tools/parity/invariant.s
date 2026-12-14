args 0 count [l]  args 1 rounds [l]
args 2 a [l]  a~ 0 + =~ gain#
args 3 b [l]  b~ 0 + =~ bias#
{n~ xs l} fill$ count~ fill &&&
{⟪xs…⟫ gain~ \* =~ bias~ \+ =~ ⨝ xs into} once$
rounds~ once.
xs values l/ values~ >
