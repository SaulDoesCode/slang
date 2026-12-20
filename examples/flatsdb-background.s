{Use a new path. The worker only sees batch one.} //
std/flatpack.s.
{workshop.stage} flatstagecreate
{{door} {latched} flatput} when
{{lamp} {lit} flatput} when
{flatstagecommit} when
{flatpackstart} when
{{door} {open} flatput} when
{{lamp} flatdel} when
{flatstagecommit} when
{{tool} {pick} flatput} when
{flatpackwait} when
{flatstagepacked flatstageseq flatstagepending >
 flatstagecommit} when
{{workshop.stage} flatstageopen} when
{{door} flatget state@} when
{{tool} flatget item@} when
{flatstagepacked flatstageseq flatcount {~state~} {~item~} >} {flaterror >} if
