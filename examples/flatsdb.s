std/flatsdb.s.
flatdbnew
{} 950 padbytes sample@
{n~ le8 {~sample~} flatputb} store$ 9 store &&&
{archive} asbytes {} 8200 padbytes flatputb
{loot/coin} {gold} flatput
{loot/ring} {silver} flatput
flatdbcommit
{loot/coin} flatdel
flatdbrollback
flatdbtxn flatcount >
{archive} asbytes flatgetb bytelen >
{loot/} {loot0} flatrange
flatnext >
flatnext >
