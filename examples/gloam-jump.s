{Foot altitude in centimeters. Speed, floor and ceiling in meters per tick or meters.} //
args 0 rawspeed [l] {~rawspeed~} 0 + =~ speed#
args 1 rawfloor [l] {~rawfloor~} 0 + =~ floor#
args 2 rawceiling [l] {~rawceiling~} 0 + =~ ceiling#
{n~ inputs l} fill$ 401 fill &&&
{feet#
 feet~ 100 / =~ speed~ + =~ next#
 ceiling~ 1.62 - =~ limit#
 next~ limit~ {>>} check {limit~} {next~} guard top#
 top~ floor~ - =~ offset#
 offset~ 0 {<<} check {0} {offset~} guard lift#
 lift~ 0 + =~
} jump$
⟪inputs…⟫ jump.. ⨝ result into
result line l/ line~ >
