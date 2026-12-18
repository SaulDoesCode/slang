std/line.s.
{n~ xs l} fill$ argc~ fill &&&
⟪xs…⟫ 2 * =~ 1 + =~ ⨝ odds into
odds lsum 7 - =~ score#
{+} op`
{{*} op`} scale$
score~ 3 / =~ 2.1 >>= scale.? //
{{3 ~op~ =~} ~} step$
{step..} inner$
score~ inner.. >
