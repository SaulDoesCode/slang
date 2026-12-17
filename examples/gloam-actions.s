{One input. Arguments are button, prop, grounded, crouched, equipped slot,
 lamp, coins, key, open door and bell. Return inventory, command, sound and message.} //
args 0 button [l] args 1 prop [l] args 2 grounded [l]
args 3 stance [l] stance~ 0 + =~ crouch#
args 4 slot [l] slot~ 0 + =~ item#
args 5 flame [l] flame~ 0 + =~ lamp#
args 6 count [l] count~ 0 + =~ coins#
args 7 brass [l] brass~ 0 + =~ key#
args 8 lock [l] lock~ 0 + =~ opened#
args 9 prize [l] prize~ 0 + =~ bell#
{idle} command` {quiet} voice` {none} message`
{{switch} voice`} click$
{{jump} command`} leap$
{grounded~ 1 {=} check {crouch~ 0 = leap.? //} {} guard} spring$
{coins~ 0 {>>} check
 {coins~ 1 - =~ coins# {throw} command` {coin} voice`}
 {{Purse empty} message`} guard} toss$
{item~ 1 {=} check {1 lamp~ - =~ lamp# click..} {toss..} guard} use$
{key~ 1 {=} check
 {1 opened# {take} command` {door} voice`}
 {{Find the brass key} message`} guard} unlock$
{bell~ 1 {=} check
 {{exit} command` {bell} voice`}
 {{The bell is still inside} message`} guard} leave$
{{~prop~}
 {L} {{light} command` click..}
 {K} {1 key# {take} command` {coin} voice` {Brass key acquired} message`}
 {D} {unlock..}
 {B} {1 bell# {take} command` {bell} voice` {Return to the western seal} message`}
 {X} {leave..}
 {} match} interact$
{{wick} command` click..} adjust$
{~button~}
 {j} {spring..}
 {c} {1 crouch~ - =~ crouch#}
 1 {0 item# 0 lamp#}
 2 {1 item# 0 lamp#}
 {f} {use..}
 {r} {{~prop~} {L} = adjust.? //}
 {e} {interact..}
 {} match
crouch~ item~ lamp~ coins~ key~ opened~ bell~ {~command~} {~voice~} {~message~} >
