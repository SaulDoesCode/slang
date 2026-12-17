{Sound distance in centimeters, radius in meters. Return investigation ticks.} //
args 0 rawradius [l] {~rawradius~} 0 + =~ radius#
args 1 rawtransmission [l] {~rawtransmission~} 0 + =~ transmission#
args 2 rawalert [l] {~rawalert~} 0 + =~ alert#
{n~ inputs l} fill$ 801 fill &&&
{distance#
 radius~ transmission~ * =~ 100 * =~ reach#
 distance~ reach~ {>>} check {0} {90} guard heard#
 alert~ 300 {<<} check {heard~} {0} guard ticks#
 ticks~ 0 + =~
} hearing$
⟪inputs…⟫ hearing.. ⨝ result into
result line l/ line~ >
