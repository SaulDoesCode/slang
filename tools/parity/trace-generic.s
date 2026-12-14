args 0 count [l] args 1 trace [l] args 2 mode [l]
{~trace~} inputs /l
{n~ xs l} fill$ count~ fill &&&
{3 + =~} gain`
{{~gain~} ~} apply$
{xs values l/ {~values~} >} show$
{inputs n~ key [l]
 {~key~} 0 {{3 + =~} gain`} 1 {{-5 - =~} gain`} 2 {{7 + =~} gain`} 3 {{-11 - =~} gain`} 4 {{3 + =~ 3 + =~} gain`} 5 {{3 + =~ 3 + =~ 3 + =~} gain`} 6 {{3 + =~ 3 + =~ 3 + =~ 3 + =~} gain`} 7 {{3 + =~ 3 + =~ 3 + =~ 3 + =~ 3 + =~} gain`} 8 {{3 + =~ 3 + =~ 3 + =~ 3 + =~ 3 + =~ 3 + =~} gain`} 9 {{3 + =~ 3 + =~ 3 + =~ 3 + =~ 3 + =~ 3 + =~ 3 + =~} gain`} {{11 + =~} gain`} match
 ⟪xs…⟫ apply.. ⨝ xs into
 {~mode~} all = show.? //} step$
inputs #l =~ step &&&
{~mode~} all != show.? //
