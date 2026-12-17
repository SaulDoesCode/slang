{Fire exposure by distance in centimeters and wick setting.} //
args 0 rawlow [l] {~rawlow~} 0 + =~ low#
{n~ inputs l} fill$ 401 fill &&&
{distance#
 low~ 0 {>>} check {8} {18} guard power#
 distance~ 0.05 * =~ fall#
 power~ fall~ - =~
} exposure$
⟪inputs…⟫ exposure.. ⨝ result into
result line l/ line~ >
