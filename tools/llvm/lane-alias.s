{3} three$ {0 ( 1 2 + =~ )} derived$
args 0 seed [l] {~seed~} 0 + =~ sign#
args 1 extra [l] {~extra~} 0 + =~ factor#
{+} first` {+} second` {three..} term`
{{*} first`} scale$ {{-} second`} subtract$ {{derived..} term`} alias$
argc~ 3 == scale.? //
sign~ 0 << subtract.? //
factor~ 0 << alias.? //
{n~ xs l} fill$ 101 fill &&&
{{2 ~first~ =~ ~term~ ~second~ =~} ~} apply$
⟪xs…⟫ apply.. ⨝ ys into
ys o l/ {~o~} >
