{Return key, zero-based pattern ID and byte offset for each hit.} //
std/flatsearch.s.
flatdbshared
{room/a} {ababa} flatput
{other} {aba} flatput
{aba} flatpattern
{ba} flatpattern
{} flatpattern
{aba} flatpattern
{room/} flatsearch
{flathit offset@ pattern@ key@} {{~key~} {~pattern~} {~offset~} >} while
