{Travel in centimeters along a climb. The last 56 units ease the body over the lip.
 Kind 0 ledge, 1 rough wall, 2 ladder, 3 rope. Channels travel, rise,
 inward movement and lateral rope sway. A zero direction holds position.} //
args 0 rawkind [l] {~rawkind~} 0 + =~ kind#
args 1 rawrise [l] {~rawrise~} 0 + =~ rise#
args 2 rawdir [l] {~rawdir~} 0 + =~ dir#
args 3 rawchannel [l] {~rawchannel~} 0 + =~ channel#
{n~ inputs l} fill$ 401 fill &&&
{travel#
 kind~ 3 {=} check {4.5} {6.8} guard rig#
 kind~ 1 {=} check {3.8} {rig~} guard grip#
 kind~ 0 {=} check {8} {grip~} guard pace#
 rise~ 56 + =~ length#
 dir~ pace~ * =~ travel~ + =~ moved#
 moved~ 0 {<<} check {0} {moved~} guard start#
 start~ length~ {>>} check {length~} {start~} guard t#
 t~ rise~ {>>} check {rise~} {t~} guard lift#
 t~ lift~ - =~ 56 / =~ fraction#
 fraction~ fraction~ * =~ square#
 fraction~ 2 * =~ twice#
 3 twice~ - =~ square~ * =~ 0.86 * =~ inward#
 lift~ 120 % =~ phase#
 phase~ 60 {<<} check {phase~} {120 phase~ - =~} guard triangle#
 triangle~ 30 - =~ 0.002 * =~ swing#
 kind~ 3 {=} check {swing~} {0} guard sway#
 channel~ 2 {=} check {inward~} {sway~} guard horizontal#
 channel~ 1 {=} check {lift~ 100 / =~} {horizontal~} guard position#
 channel~ 0 {=} check {t~} {position~} guard output#
 output~ 0 + =~
} climb$
⟪inputs…⟫ climb.. ⨝ result into
result line l/ line~ >
