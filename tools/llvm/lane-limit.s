args 0 seed [l] {~seed~} 0 + =~ sign#
args 1 extra [l] {~extra~} 0 + =~ factor#
{+} first` {+} second` {+} third`
{{*} first`} scale$ {{-} second`} subtract$ {{*} third`} amplify$
argc~ 3 == scale.? //
sign~ 0 << subtract.? //
factor~ 0 << amplify.? //
{n~ xs l} fill$ 101 fill &&&
{{2 ~first~ =~ 3 ~second~ =~ 4 ~third~ =~} ~} apply$
⟪xs…⟫ apply.. ⨝ ys into
ys o l/ {~o~} >
