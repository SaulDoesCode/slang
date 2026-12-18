std/line.s.
{n~ xs l} fill$ argc~ fill &&&
{{*} op`} scale$
{{x~ 2 ~op~ =~} ~} apply$
{apply.. {3 ~op~ =~} ~} nested$
⟪xs…⟫ x# {+} op` x~ 3 >>= scale.? // nested. ⨝ ys into
ys lsum 4 / =~ >
