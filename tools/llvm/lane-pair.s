args 0 seed [l] {~seed~} 0 + =~ sign#
{+} first` {+} second`
{{*} first`} scale$ {{-} second`} subtract$
argc~ 2 == scale.? //
sign~ 0 << subtract.? //
{n~ xs l} fill$ 101 fill &&&
{{2 ~first~ =~ 3 ~second~ =~} ~} apply$
⟪xs…⟫ apply.. ⨝ ys into
ys o l/ {~o~} >
