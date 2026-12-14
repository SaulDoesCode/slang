args 0 count [l] args 1 scaleBy [l]
{~scaleBy~} 0 + =~ gain#
{*} op`
{{+} op`} plus$
argc~ 3 == plus.? //
{n~ xs l} fill$ {~count~} fill &&&
{{gain~ ~op~ =~} ~} apply$
⟪xs…⟫ apply.. ⨝ ys into
ys o l/ {~o~} >
