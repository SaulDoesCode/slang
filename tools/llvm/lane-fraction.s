args 0 extra [l] {~extra~} 0 + =~ bias#
{3.0000000000000004 * =~} gain`
{{5.25 * =~} gain`} change$
argc~ 2 == change.? //
{n~ xs l} fill$ 101 fill &&&
{{~gain~} ~ {bias~ + =~} ~} apply$
⟪xs…⟫ apply.. ⨝ ys into
ys o l/ {~o~} >
