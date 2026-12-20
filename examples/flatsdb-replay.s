{Use a fresh archive.stage. Display only complete versions of the room.} //
std/flatstage.s.
{{} {flaterror > 1 sysexit} if} 'must' ><
archive.stage flatstagecreate must
door closed flatput must flatstagecommit must
lamp lit flatput must door open flatput must flatstagecommit must
lamp flatdel must flatstagecommit must
archive.stage 1 flatstageopenstep must
{flatstageseq flatcount door flatget must flatstageremaining >} 'showroom' ><
showroom
{flatstageremaining 0 gt} {1 flatstageadvance must showroom} while
