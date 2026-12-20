{Run in a writable directory. This example never replaces an existing file.} //
std/flatstage.s.
{room.stage} flatstagecreate
{{door} {latched} flatput} when
{{lamp} {lit} flatput} when
{flatstagecommit} when
{{door} {open} flatput} when
{{lamp} flatdel} when
{flatstagecommit} when
{{room.stage} flatstageopen} when
{{door} flatget state@} when
{flatstageseq flatstagepacked flatcount {~state~} >
 flatstagepack} when
{{room.stage} flatstageopen} when
{{door} flatget state@} when
{flatstageseq flatstagepacked flatcount {~state~} >} {flaterror >} if
