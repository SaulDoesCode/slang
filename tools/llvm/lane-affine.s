args 0 seed [l] {~seed~} 0 + =~ sign#
args 1 extra [l] {~extra~} 0 + =~ factor#
{3 * =~} gain` {7 + =~} bias` {+} op`
{{5 * =~} gain`} scale$ {{11 + =~} bias`} shift$ {{-} op`} subtract$
factor~ 0 << scale.? //
sign~ 0 << shift.? //
argc~ 3 == subtract.? //
{n~ xs l} fill$ 101 fill &&&
{{~gain~} ~ {~bias~} ~ {13 ~op~ =~} ~} apply$
⟪xs…⟫ apply.. ⨝ ys into
ys o l/ {~o~} >
