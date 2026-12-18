std/flatsdb.s.
flatdbpacked
{music/a} asbytes {aabb} 8200 padbytes flatputb
{music/b} asbytes {aabb} 8200 padbytes flatputb
{silence} asbytes {} 300 padbytes flatputb
{room} {bell tower} flatput
{texture} asbytes cc 1800 padbytes flatputb
flatdbcommit
flatdbtxn flatcount flatdbsaved >
{music/a} flatdel
flatdbcommit
flatdbtxn flatcount flatdbsaved >
{music/b} asbytes flatgetb bytelen >
{silence} asbytes flatgetb bytelen >
