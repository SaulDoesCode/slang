{Channel 0 amplitude, channel 1 low-pass cutoff in Hz. Distance in meters.} //
args 0 rawtransmission [l] {~rawtransmission~} 0 + =~ transmission#
args 1 rawdistance [l] {~rawdistance~} 0 + =~ distance#
{n~ inputs l} fill$ 128 fill &&&
{channel#
 distance~ 0.28 * =~ 1 + =~ loss#
 transmission~ loss~ / =~ volume#
 distance~ 0.12 * =~ 1 + =~ roll#
 transmission~ transmission~ * =~ 15520 * =~ roll~ / =~ 480 + =~ cutoff#
 channel~ 0 {=} check {volume~} {cutoff~} guard output#
 output~ 0 + =~
} mix$
⟪inputs…⟫ mix.. ⨝ result into
result line l/ line~ >
