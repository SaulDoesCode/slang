{One tick of watch suspicion. Columns are previous scores, row is visible
 exposure, first uniform is close contact. Zero exposure means lost sight.} //
args 0 exposure [l] {~exposure~} 0 + =~ rise#
args 1 contact [l] {~contact~} 0 + =~ close#
{n~ scores l} fill$ 901 fill &&&
{score#
 score~ 14 - =~ falling#
 falling~ 0 {<<} check {0} {falling~} guard calm#
 score~ rise~ + =~ seen#
 close~ 48 * =~ seen~ + =~ warning#
 warning~ 900 {>>} check {900} {warning~} guard danger#
 rise~ 0 {>>} check {danger~} {calm~} guard level#
 level~ 0 + =~
} update$
⟪scores…⟫ update.. ⨝ result into
result line l/ line~ >
