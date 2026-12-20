{Use a fresh editor.stage. Run one scheduler step after each save.
 A two-batch trigger keeps this example small.} //
std/flatpack.s.
{{} {flaterror > 1 sysexit} if} 'must' ><
{flatstagecommit must 900000 2 1048576 flatpackstep must} 'save' ><
editor.stage flatstagecreate must
door closed flatput must save
flatstagebacklog flatpackbusy >
lamp lit flatput must save
flatpackbusy >
door open flatput must save
flatpackwait must
flatstagepacked flatstageseq flatstagebacklog >
editor.stage flatstageopen must
door flatget must lamp flatget must >
