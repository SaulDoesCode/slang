{Phase per 100. Channels ankle travel, lift, knee flex, wrist, shoulder bob, lantern.} //
args 0 rawchannel [l] {~rawchannel~} 0 + =~ channel#
{n~ inputs l} fill$ 200 fill &&&
{phase#
 phase~ 100 % =~ t#
 t~ 50 {<<} check {t~} {100 t~ - =~} guard half#
 half~ 25 - =~ 25 / =~ position#
 position~ position~ * =~ square#
 1 square~ - =~ arc#
 t~ 50 {<<} check {arc~} {0} guard swing#
 position~ 0.19 * =~ reach#
 swing~ 0.105 * =~ lift#
 swing~ 0.14 * =~ 0.055 + =~ bend#
 0 position~ - =~ 0.126 * =~ wrist#
 arc~ 0.034 * =~ bob#
 wrist~ 0.76 * =~ 0.15 + =~ lantern#
 channel~ 4 {=} check {bob~} {lantern~} guard top#
 channel~ 3 {=} check {wrist~} {top~} guard arms#
 channel~ 2 {=} check {bend~} {arms~} guard joints#
 channel~ 1 {=} check {lift~} {joints~} guard legs#
 channel~ 0 {=} check {reach~} {legs~} guard value#
 value~ 0 + =~
} gait$
⟪inputs…⟫ gait.. ⨝ result into
result line l/ line~ >
