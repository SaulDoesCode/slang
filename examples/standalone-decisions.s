std/line.s.
{n~ xs l} fill$ argc~ fill &&&
{{*} op`} scale$
{{x~ 2 ~op~ =~} ~} first$
⟪xs…⟫ x# {+} op` x~ 3 >>= scale.? // first. ⨝ ys into
{{-} adjust`} lower$
{{y~ 5 ~adjust~ =~} ~} second$
⟪ys…⟫ y# {+} adjust` y~ 8 >>= lower.? // second. ⨝ zs into
zs lsum >
