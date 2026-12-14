args 0 seed [l] {~seed~} 0 + =~ sign#
{} first` {} second`
{{2 * =~} first`} early$ {{2 * =~} second`} late$
argc~ 2 == early.? //
sign~ 0 << late.? //
{n~ xs l} fill$ 101 fill &&&
{{~first~ ~second~ 1 + =~} ~} apply$
⟪xs…⟫ apply.. ⨝ ys into
ys o l/ {~o~} >
