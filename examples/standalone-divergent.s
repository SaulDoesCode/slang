std/line.s.
{n~ xs l} fill$ argc~ fill &&&
{{*} op`} scale$
{{-} adjust`} lower$
{{x~ 2 ~op~ =~} ~} first$
{{x~ 5 ~adjust~ =~} ~} second$
{{first.} pick`} choose$
⟪xs…⟫ x# {+} op` {+} adjust` {second.} pick` x~ 5 >>= scale.? // x~ 2 >>= lower.? // x~ 4 >>= choose.? // {~pick~} ~ 3 + =~ ⨝ ys into
ys lsum >
