{Classify a body entering a suspended floor cell. Input is absolute
 foot height in centimeters. The slab is 16 cm thick. A step up of
 18 cm is legal. Return ground 0, walking surface 1 or blocked 2.} //
args 0 rawlevel [l] {~rawlevel~} 0 + =~ level#
args 1 rawbody [l] {~rawbody~} 0 + =~ body#
{n~ samples l} fill$ 531 fill &&&
{feet#
 level~ 18 - =~ threshold#
 level~ 16 - =~ underside#
 feet~ body~ + =~ head#
 head~ underside~ {>>} check {2} {0} guard below#
 feet~ threshold~ {<<} check {below~} {1} guard resultCode#
 resultCode~ 0 + =~
} layer$
⟪samples…⟫ layer.. ⨝ result into
result line l/ line~ >
