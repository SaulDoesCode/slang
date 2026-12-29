{std/archive.s  Whole-archive inspection and verified lookup.} //
std/tar.s.
std/epub.s.
{1 frame :result \byte_archive {~:result~} endframe} 'archiveinfo' ><
{2 frame :result \byte_member {~:result~} endframe} 'archiveget' ><

{The host still handles oversized metadata and layouts
 outside the cursor formats. Use the original budget for the whole file.} //
{2 frame :result \fs_archive {~:result~} endframe} 'archive.inspectExtended' ><
{3 frame :result \fs_member {~:result~} endframe} 'archive.readExtended' ><
{{~archive.problem~} {} same} 'archive.valid' ><
{1 frame :reason@ archive.valid {~:reason~} archive.problem@? // endframe} 'archive.fail' ><
{1 archive.extended#} 'archive.extendedFormat' ><
{4096} 'archive.nameLimit' ><
{65535} 'archive.window' ><

{Only retain data for a matching name. Hold it until all later entries
 have passed their own checks. The empty member is distinct from a miss.} //
{ {~archive.name~} asbytes archive.encoded@
  {false} archive.directory@
  {~archive.encoded~} entry.directory
    {{true} archive.directory@
     {~archive.encoded~} entry.strip astext archive.name@
     {~archive.size~} 0 ne {{invalid member size} archive.fail} when} when
  {~archive.name~} asbytes bytelen archive.nameBytes#
  {~archive.nameBytes~} archive.nameLimit gt {{invalid-name} archive.fail} when
  {~archive.size~} {~archive.remaining~} gt {{invalid member size} archive.fail} when
  archive.valid not <-? //
  {~archive.remaining~} {~archive.size~} sub archive.remaining#
  0 archive.take#
  {~archive.lookup~} 1 eq
    {{~archive.directory~} {false} same
       {{~archive.name~} {~archive.wanted~} same {1 archive.take# 1 archive.found#} when} when}
    {{~archive.name~} :quoted json_quote
     {"name":~:quoted~,"directory":~archive.directory~,"size":~archive.size~,"packed":~archive.packed~,"method":"~archive.method~"}
     quote archive.entries l} if } archive.entry$

{The host can validate alternative flags, reordered
 local records and extended tar headers that the cursors cannot represent.
 Never retry a failed data check with another decoder.} //
{ {~archive.layoutError~} {invalid-name} same {archive.extendedFormat} when
  {~archive.layoutError~} {unsupported-type} same {archive.extendedFormat} when
  {~archive.layoutError~} {unsupported-flags} same {archive.extendedFormat} when
  {~archive.layoutError~} {overlapping-records} same {archive.extendedFormat} when
  {~archive.layoutError~} {directory-too-large} same {archive.extendedFormat} when
  {~archive.layoutError~} {name-work-limit} same {archive.extendedFormat} when
  {~archive.extended~} 0 eq {{~archive.layoutError~} archive.fail} when } 'archive.zipLayout' ><
{ {~archive.layoutError~} {unsupported-type} same {archive.extendedFormat} when
  {~archive.layoutError~} {unsupported-tar} same {archive.extendedFormat} when
  {~archive.extended~} 0 eq {{~archive.layoutError~} archive.fail} when } 'archive.tarLayout' ><

{A skipped ZIP member still needs the DEFLATE trailer, size and CRC.} //
{ inflatechunk {archive.windowText@} {archive.fail} if
  archive.valid not <-? //
  {~archive.windowText~} {} same <-? //
  {~archive.take~} 1 eq {~archive.windowText~} archive.windows l? //
  archive.drain.. } archive.drain$
{ archive.valid not <-? //
  {~archive.name~} {} same <-? //
  zipsize archive.size# {~index.stored~} archive.packed#
  {~index.encoding~} 8 eq {deflate} {store} drop? nip! archive.method@
  archive.entry. archive.valid not <-? //
  {~archive.size~} zipstream
    {drop archive.drain.}
    {archive.fail} if
  archive.valid not <-? //
  zipnext {archive.name@} {archive.fail} if
  archive.zipEntries.. } archive.zipEntries$
{ {zip} archive.format@
  {~archive.path~} zipopen
    {archive.name@ archive.zipEntries.}
    {archive.layoutError@ archive.zipLayout} if } archive.zip$

{Tar payloads have no CRC. Verify the padding and the entire zero tail.
 Read the selected payload in windows even if it exceeds bytecapacity.} //
{ {~archive.offset~} {~archive.stop~} ge <-? //
  {~archive.stop~} {~archive.offset~} sub archive.window min archive.count#
  {~archive.path~} {~archive.offset~} {~archive.count~} readbytes
    {{} {~archive.count~} padbytes differ {{invalid tar padding} archive.fail} when}
    {archive.fail} if
  archive.valid not <-? //
  {~archive.offset~} {~archive.count~} add archive.offset#
  archive.zeros.. } archive.zeros$
{ {~archive.offset~} {~archive.size~} ge <-? //
  {~archive.size~} {~archive.offset~} sub archive.window min archive.count#
  {~archive.offset~} {~archive.count~} tarpart {archive.windows l} {archive.fail} if
  archive.valid not <-? //
  {~archive.offset~} {~archive.count~} add archive.offset#
  archive.copy.. } archive.copy$
{ archive.valid not <-? //
  archive.names n~ :prior [l]
  {~:prior~} {~archive.encoded~} entrycheck {drop} {archive.fail} if } archive.compare$
{ tarsize archive.size# {~archive.size~} archive.packed#
  archive.entry. archive.valid not <-? //
  {~archive.encoded~} bytelen archive.nameBytes#
  archive.names :priorCount #l
  {~archive.work~} {~archive.namesSize~} add :priorCount~ {~archive.nameBytes~} mul add archive.work#
  {~archive.namesSize~} {~archive.nameBytes~} add archive.namesSize#
  {~archive.work~} bytecapacity gt {archive.extendedFormat} when
  {~archive.extended~} 1 eq <-? //
  :priorCount~ archive.compare &&&
  archive.valid not <-? //
  {~archive.encoded~} archive.names l } archive.register$
{ archive.valid not <-? //
  {~archive.name~} {} same <-? //
  archive.register.
  {~archive.extended~} 1 eq <-? //
  {~tar.position~} {~archive.extent~} gt {{truncated tar member} archive.fail} when
  archive.valid not <-? //
  {~archive.take~} 1 eq {0 archive.offset# archive.copy.} when
  archive.valid not <-? //
  {~tar.payload~} {~archive.size~} add archive.offset# {~tar.position~} archive.stop# archive.zeros.
  archive.valid not <-? //
  tarnext {archive.name@} {archive.layoutError@ archive.tarLayout} if
  {~archive.extended~} 1 eq <-? //
  archive.tarEntries.. } archive.tarEntries$
{ {tar} archive.format@ {store} archive.method@
  {~archive.extent~} tar.block mod 0 ne {{invalid tar ending} archive.fail} when
  archive.valid not <-? //
  {~archive.path~} taropen {archive.name@} {archive.layoutError@ archive.tarLayout} if
  {~archive.extended~} 1 eq <-? //
  archive.tarEntries. clear
  {~archive.extended~} 1 eq <-? //
  archive.valid not <-? //
  {~tar.position~} archive.offset# {~archive.extent~} archive.stop# archive.zeros.
  clear } archive.tar$

{A forward-only tar reader consumes complete blocks from each gzip
 window. Carry at most one partial block into the next window. The
 file cursor and stream share metadata, path and conflict checks.} //
{ {~archive.zeroBlocks~} 0 gt {{invalid tar ending} archive.fail} when
  archive.valid not <-? //
  tar.verify tar.valid {tar.metadata} when
  tar.valid not {{~tar.failure~} archive.layoutError@ archive.tarLayout} when
  tar.valid not <-?
  {~tar.length~} archive.left#
  {~tar.type~} 78 same
    {{~archive.local~} 1 eq {tar.badPax} when
     {~tar.length~} tar.paxLimit gt {archive.extendedFormat} when
     1 archive.local# {} tar.pax@}
    {tar.member. tar.valid
       {0 archive.local# 0 tar.hasPath# {~tar.current~} archive.name@ archive.register.} when} if
  tar.valid not {{~tar.failure~} archive.layoutError@ archive.tarLayout} when } archive.header$
{ {~archive.left~} tar.block min archive.partSize#
  {~tar.header~} 0 {~archive.partSize~} bytepart archive.part@
  {~archive.partSize~} tar.block lt
    {{~tar.header~} {~archive.partSize~} tar.block {~archive.partSize~} sub bytepart
     {} tar.block {~archive.partSize~} sub padbytes differ {{invalid tar padding} archive.fail} when} when
  {~archive.left~} {~archive.partSize~} sub archive.left#
  {~archive.local~} 1 eq
    {{~tar.pax~~archive.part~} tar.pax@
     {~archive.left~} 0 eq
       {0 tar.consumed# tar.records. tar.valid not {{~tar.failure~} archive.fail} when} when}
    {{~archive.take~} 1 eq {{~archive.part~} archive.windows l} when} if } archive.data$
{ archive.valid not <-? //
  {~archive.extended~} 1 eq <-? //
  {~archive.available~} {~archive.at~} sub tar.block lt <-? //
  {~archive.buffer~} {~archive.at~} tar.block bytepart tar.header@
  {~archive.at~} tar.block add archive.at#
  {~archive.left~} 0 gt {archive.data.}
    {{~tar.header~} {~tar.zero~} same {archive.zeroBlocks;} {archive.header.} if} if
  archive.blocks.. } archive.blocks$
{ archive.valid not <-? //
  {~archive.extended~} 1 eq <-? //
  inflatechunk {archive.chunk@} {archive.fail} if
  archive.valid not <-? //
  {~archive.chunk~} {} same <-? //
  {~archive.carry~~archive.chunk~} archive.buffer@
  {~archive.buffer~} bytelen archive.available#
  0 archive.at# archive.blocks.
  {~archive.buffer~} {~archive.at~} {~archive.available~} {~archive.at~} sub bytepart archive.carry@
  archive.pump.. } archive.pump$
{ {tar.gz} archive.format@ {store} archive.method@
  {~archive.path~} {~archive.budget~} gzip.fileopen {drop} {archive.fail} if
  archive.valid not <-? //
  {} tar.failure@ 0 tar.payload# 0 tar.hasPath# {} tar.block padbytes tar.zero@
  0 archive.local# 0 archive.left# 0 archive.zeroBlocks# {} archive.carry@
  archive.pump. 1 inflate.done#
  {} archive.buffer@ {} archive.chunk@
  {~archive.extended~} 1 eq <-? //
  {~archive.carry~} {} differ {{invalid tar ending} archive.fail} when
  {~archive.local~} 1 eq {{invalid-pax} archive.fail} when
  {~archive.zeroBlocks~} 2 lt {{invalid tar ending} archive.fail} when } archive.compressed$

{ 0 archive.extent# {~archive.path~} byteextent {archive.extent#} {archive.fail} if
  archive.valid not <-? //
  {~archive.extent~} {~archive.budget~} gt {{archive input exceeds budget} archive.fail} when
  archive.valid not <-? //
  {Preserve an active public cursor.} //
  {~index.selected~} {} differ {archive.extendedFormat} when
  {~tar.current~} {} differ {archive.extendedFormat} when
  {~inflate.error~} {} same {{~inflate.done~} 0 eq {archive.extendedFormat} when} when
  {~archive.extended~} 1 eq <-? //
  {~archive.path~} 0 4 readbytes {archive.signature@} {archive.fail} if
  archive.valid not <-? //
  {~archive.signature~} 0 2 bytepart 1f8b same archive.compressed.? //
  {~archive.format~} {tar.gz} same <-? //
  0 archive.isZip#
  {~archive.signature~} 504b0304 same 1 archive.isZip#? //
  {~archive.signature~} 504b0506 same 1 archive.isZip#? //
  {~archive.isZip~} 1 eq {archive.zip.} {archive.tar.} if } archive.scan$

{ {The cursor uses 32-bit offsets. Preserve wider file budgets and
   leave their range and syntax checks to the extended reader.} //
  {~archive.budget~} le32 drop not {archive.extendedFormat} when
  {~archive.extended~} 1 eq <-? //
  {~archive.budget~} 0 gt {invalid archive budget} archive.fail! //
  archive.valid not <-? //
  {~archive.budget~} archive.remaining# archive.scan. clear
  {~archive.format~} {zip} same {{} index.selected@ 0 index.bytes@} when
  {~archive.format~} {tar} same {{} tar.current@ 0 tar.length#} when
  {~archive.format~} {tar.gz} same {{} tar.current@ 0 tar.length#} when } archive.check$

{ {~archive.lookup~} 1 eq
  {{~archive.path~} {~archive.wanted~} {~archive.budget~} archive.readExtended}
  {{~archive.path~} {~archive.budget~} archive.inspectExtended} if } archive.compatible$
{ archive.windows archive.value {} l/
  {~archive.found~} 1 eq {{~archive.value~} yes} {{member not found} no} if } archive.member$
{ archive.entries :entries {,} l/
  {"format":"~archive.format~","entries":[~:entries~]} quote yes } archive.manifest$
{4 frame archive.lookup@ archive.budget@ archive.wanted@ archive.path@
    {} archive.problem@ {} archive.value@ {} archive.format@
    0 archive.found# 0 archive.extended# 0 archive.namesSize# 0 archive.work#
    archive.entries l- archive.windows l- archive.names l-
    archive.check. clear
    archive.valid
      {{~archive.extended~} 1 eq {archive.compatible.}
        {{~archive.lookup~} 1 eq {archive.member.} {archive.manifest.} if} if}
      {{~archive.problem~} no} if
    0 frame archive.entries l- archive.windows l- archive.names l-
       {} archive.value@ {} archive.windowText@
    endframe
 endframe} 'archive.read' ><
{{} swap 0 archive.read} 'archivefilelimit' ><
{1 archive.read} 'readmemberlimit' ><
{archivebudget archivefilelimit} 'archivefile' ><
{archivebudget readmemberlimit} 'readmember' ><
