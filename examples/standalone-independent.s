std/line.s.
{n~ xs l} fill$ argc~ fill &&&
{{*} op`} scale$
{{-} adjust`} lower$
{{x~ 2 ~op~ =~} ~} first$
{{y~ 5 ~adjust~ =~} ~} second$
⟪xs…⟫ x# {+} op` {+} adjust` x~ 3 >>= scale.? // x~ 6 >>= lower.? // first. y# second. ⨝ ys into
ys lsum >
