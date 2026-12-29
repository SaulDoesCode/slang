{Single-disk ZIP with UTF-8 names. Keep the first failure until zipnew.} //
std/entries.s.
std/streams.s.
0 frame _zip.s~ 1 = endframe <-?
0 frame 1 _zip.s#

{30} 'zip.localHeader' ><
{46} 'zip.directoryHeader' ><
{22} 'zip.endRecord' ><
{65535} 'zip.nameLimit' ><
{65534} 'zip.entryLimit' ><   {all ones signals ZIP64} //

{1 zip.compress#} 'zipcompress' ><
{0 zip.compress#} 'zipstore' ><
{0 frame
    {} zip.failure@  0 zip.entries#  0 zip.offset#  0 zip.directorySize#
    zip.names l-  zip.records l-  zip.directory l-  zipstore yes
 endframe} 'zipnew' ><
{0 frame {~zip.entries~} endframe}    'zipcount' ><
{0 frame {~zip.failure~} endframe} 'ziperror' ><
{ziperror {} same}                 'zip.ready' ><

{zip.names n~ :previous [l]
 {~:previous~} {~zip.name~} entrycheck {drop} {zip.failure@} if} zip.compare$

{{~zip.filename~} entryname
 {zip.name@ {~zip.name~} bytelen zip.nameSize#
  {~zip.nameSize~} zip.nameLimit gt
  {{invalid-name} zip.failure@} when
  zip.ready {{~zip.entries~} zip.compare &&&} when}
 {zip.failure@} if} 'zip.validate' ><

{Keep stored bytes when compression fails or expands the payload.} //
{:candidate@ {~:candidate~} bytelen :size#
 {~:candidate~} :size~ :size~ {~zip.size~} lt
 {1 frame zip.packedSize# endframe zip.body@ {0800} zip.method@} {drop drop} if} 'zip.choose' ><

{{0000} zip.method@ {~zip.data~} zip.body@ {~zip.size~} zip.packedSize#
 zip.compress~ 1 eq
 {{~zip.data~} deflatebytes {zip.choose} {drop} if} when} 'zip.pack' ><

{Both records use version 2.0, UTF-8, and midnight on January 1, 1980.} //
{0 frame
    {~zip.data~} crc32 le32 :checksum@
    {~zip.packedSize~}    le32 :packed@
    {~zip.size~}          le32 :original@
    {~zip.nameSize~}      le16 :length@
    {~zip.offset~}        le32 :offset@
    {14000008~zip.method~00002100~:checksum~~:packed~~:original~~:length~0000} :fields@
    {504b0304~:fields~~zip.name~~zip.body~}                      zip.records l
    {504b01021400~:fields~00000000000000000000~:offset~~zip.name~} zip.directory l
    {~zip.name~} zip.names l  zip.entries;
    zip.nextOffset~ zip.offset#  zip.nextSize~ zip.directorySize#
 endframe} 'zip.record' ><

{zip.pack
 {~zip.offset~} zip.localHeader add {~zip.nameSize~} add {~zip.packedSize~} add zip.nextOffset#
 {~zip.directorySize~} zip.directoryHeader add {~zip.nameSize~} add zip.nextSize#
 zip.nextOffset~ zip.nextSize~ add zip.endRecord add bytecapacity gt
 {{archive-too-large} zip.failure@} {zip.record} if} 'zip.append' ><

{2 frame zip.data@ zip.filename@
    zip.ready
    {{~zip.entries~} zip.entryLimit ge
     {{too-many-files} zip.failure@} {zip.validate} if} when
    zip.ready
    {{~zip.data~} bytelen zip.size@ {zip.append} {{invalid-hex} zip.failure@} if} when
    {} zip.body@ {} zip.data@ zip.ready
 endframe} 'zipadd' ><
{asbytes zipadd} 'ziptext' ><

{0 frame
    zip.records   :files   {} l/
    zip.directory :index   {} l/
    {~zip.entries~}       le16 :count@
    {~zip.offset~}        le32 :start@
    {~zip.directorySize~} le32 :length@
    {~:files~~:index~504b050600000000~:count~~:count~~:length~~:start~0000} yes
 endframe} 'zip.finish' ><
{0 frame zip.ready {zip.finish} {{} no} if endframe} 'zipbytes' ><

{2 frame zip.ready
    {0 0 readbytes {zipadd} {zip.failure@ drop} if} {drop drop} if
    zip.ready
 endframe} 'zipfile' ><
{1 frame zip.ready
    {{-} zipbytes publishbytes {drop} {zip.failure@} if} {drop} if
    zip.ready
 endframe} 'zipsave' ><

{The index and writer have independent lifetimes. Only metadata is
 retained. Reopen the same unchanged file for each payload window.} //
{{~index.failure~} {} same} 'index.valid' ><
{2 frame :count@ :start@
    {~index.path~} {~:start~} {~:count~} readbytes
 endframe} 'index.read' ><
{2 frame :count@ :start@
    {~index.record~} {~:start~} {~:count~} bytepart
 endframe} 'index.field' ><
{2 index.field levalue} 'index.short' ><
{4 index.field levalue} 'index.long' ><
{index.read {index.record@} {index.failure@} if} 'index.load' ><

{The final record contains the disk numbers, two counts, directory
 extent and comment length. Reject a signature inside a filename.} //
{4 index.long 0 ne {{multi-disk} index.failure@} when
 10 index.short index.entries#
 8 index.short {~index.entries~} ne {{entry-count} index.failure@} when
 {~index.entries~} zip.entryLimit gt {{zip64} index.failure@} when
 16 index.long index.directory#
 12 index.long bytecapacity gt {{directory-too-large} index.failure@} when
 12 index.long {~index.directory~} add index.end#
 {~index.end~} {~index.marker~} ne {{directory-offset} index.failure@} when
 {~index.end~} zip.endRecord add 20 index.short add {~index.length~} ne
 {{directory-size} index.failure@} when} 'index.footer' ><

{{~index.length~} zip.endRecord sub index.final#
 {~index.final~} zip.endRecord index.load
 index.valid
 {0 4 index.field 504b0506 same
  {{~index.final~} index.marker# index.footer}
  {{~index.length~} zip.nameLimit zip.endRecord add min index.tail#
   {~index.length~} {~index.tail~} sub index.base#
   {~index.base~} {~index.tail~} index.read
   {reversebytes {06054b50} findbytes index.back#
    {~index.back~} zip.endRecord 4 sub lt
    {{missing-directory} index.failure@}
    {{~index.length~} {~index.back~} sub 4 sub index.marker# {~index.marker~} zip.endRecord index.load
     index.valid {index.footer} when} if}
   {index.failure@} if} if} when} 'index.locate' ><

{Writers on a pipe may defer the CRC and lengths until after the
 compressed data. Try all twelve bytes first. The CRC itself may be
 identical to the optional four-byte marker.} //
{12} 'index.descriptorSize' ><
{4}  'index.markerSize' ><

{{~index.stop~} index.descriptorSize add index.after#
 {~index.after~} {~index.directory~} gt
 {{short-descriptor} index.failure@}
 {{~index.stop~} index.descriptorSize index.load} if
 index.valid
 {{~index.record~} {~index.lengths~} differ
  {0 index.markerSize index.field {504b0708} differ
   {{descriptor-mismatch} index.failure@}
   {{~index.after~} index.markerSize add index.after#
    {~index.after~} {~index.directory~} gt
    {{short-descriptor} index.failure@}
    {{~index.stop~} index.markerSize add index.descriptorSize index.read
     {{~index.lengths~} differ {{descriptor-mismatch} index.failure@} when}
     {index.failure@} if} if} if} when} when
 {~index.after~} index.stop#} 'index.descriptor' ><

{The local record has either the final fields or placeholders.} //
{14 12 index.field {~index.lengths~} differ
 {{~index.deferred~} 0 eq
  {{local-sizes} index.failure@}
  {14 12 index.field {} index.descriptorSize padbytes differ
   {{local-sizes} index.failure@} when} if} when} 'index.localSizes' ><

{Local header fields start two bytes earlier than their central copies.
 Compare flags, method, CRC, both sizes and the exact UTF-8 name.} //
{{~index.local~} zip.localHeader index.load
 index.valid
 {0 4 index.field 504b0304 differ {{local-signature} index.failure@} when
  6 4 index.field {~index.options~} differ {{local-options} index.failure@} when
  index.localSizes
  26 index.short {~index.width~} ne {{local-name} index.failure@} when
  {~index.local~} zip.localHeader add index.nameStart#
  {~index.nameStart~} {~index.width~} add 28 index.short add index.payload#
  {~index.payload~} {~index.packed~} add index.stop#
  {~index.stop~} {~index.directory~} gt {{outside-archive} index.failure@} when} when
 index.valid
 {{~index.nameStart~} {~index.width~} index.read
  {{~index.name~} differ {{local-name} index.failure@} when}
  {index.failure@} if} when
 index.valid {{~index.deferred~} 1 eq {index.descriptor} when} when} 'index.agree' ><

{index.valid not <-?
 index.names n~ :prior [l]
 {~:prior~} {~index.name~} entrycheck {drop} {index.failure@} if} index.compare$

{{~index.position~} zip.directoryHeader add {~index.width~} index.read
 {index.name@ 0 index.folder# {~index.name~} entry.directory {1 index.folder#} when
  {~index.folder~} 1 eq {{~index.size~} 0 ne {{invalid member size} index.failure@} when} when
  {~index.name~} {~index.folder~} entry.validate {drop} {index.failure@} if}
 {index.failure@} if
 {Charge both names of each pair before comparing them.} //
 {~index.work~} {~index.nameBytes~} add {~index.width~} {~index.used~} mul add index.work#
 {~index.nameBytes~} {~index.width~} add index.nameBytes#
 {~index.work~} bytecapacity gt {{name-work-limit} index.failure@} when
 index.valid {{~index.used~} index.compare &&&} when} 'index.checkName' ><

{0 4 index.field 504b0102 differ {{directory-signature} index.failure@} when
 34 index.short 0 ne {{multi-disk} index.failure@} when
 8 4 index.field index.options@
 5 1 index.field levalue 3 eq
 {41 1 index.field levalue index.mode#
  {Unix file types are the upper four bits. Accept an unspecified
   type, a directory or a regular file.} //
  {~index.mode~} 16 mod index.permissions#
  {~index.mode~} {~index.permissions~} sub index.type#
  {~index.type~} 0 ne {{~index.type~} 64 ne {{~index.type~} 128 ne
    {{unsupported-type} index.failure@} when} when} when} when
 {Allow the UTF-8 flag and the data descriptor flag independently.} //
 8 index.short 2048 mod index.flags#
 8 index.short 4096 ge {{unsupported-flags} index.failure@} when
 {~index.flags~} 8 mod 0 ne {{unsupported-flags} index.failure@} when
 {~index.flags~} 8 gt {{unsupported-flags} index.failure@} when
 {~index.flags~} 8 div index.deferred#
 10 index.short index.method#
 {~index.method~} 0 ne {{~index.method~} 8 ne {{unsupported-method} index.failure@} when} when
 16 12 index.field index.lengths@
 16 4 index.field index.crc@
 20 index.long index.packed# 24 index.long index.size#
 {~index.method~} 0 eq {{~index.packed~} {~index.size~} ne {{stored-size} index.failure@} when} when
 28 index.short index.width#
 {~index.width~} 0 eq {{invalid-name} index.failure@} when
 {~index.position~} zip.directoryHeader add {~index.width~} add
 30 index.short add 32 index.short add index.next#
 {~index.next~} {~index.end~} gt {{directory-size} index.failure@} when
 42 index.long index.local#
 {~index.local~} zip.localHeader add {~index.directory~} gt {{outside-archive} index.failure@} when
 {~index.local~} {~index.stop~} lt {{overlapping-records} index.failure@} when} 'index.central' ><

{index.valid not <-?
 {~index.position~} zip.directoryHeader index.load
 index.valid {index.central} when
 index.valid {index.checkName} when
 index.valid {index.agree} when
 index.valid
 {{~index.name~} index.names l  {~index.payload~} index.offsets l
  {~index.size~} index.sizes l     {~index.packed~} index.lengthList l
  {~index.method~} index.methods l {~index.crc~} index.checks l
  {~index.next~} index.position# index.used;} when} index.entry$

{0 frame
    index.valid
    {{~index.cursor~} {~index.used~} lt
     {index.names {~index.cursor~} index.selected [l]
      index.offsets {~index.cursor~} index.start [l]
      index.sizes {~index.cursor~} index.bytes [l]
      index.lengthList {~index.cursor~} index.stored [l]
      index.methods {~index.cursor~} index.encoding [l]
      index.checks {~index.cursor~} index.expected [l]
      {~index.selected~} astext}
     {{} index.selected@ 0 index.bytes@ {} yes} if}
    {{~index.failure~} no} if
 endframe} 'index.select' ><

{1 frame index.path@
    {} index.failure@ {} index.selected@ 0 index.bytes@
    index.names l- index.offsets l- index.sizes l-
    index.lengthList l- index.methods l- index.checks l-
    {~index.path~} byteextent {index.length#} {index.failure@} if
    index.valid {{~index.length~} 4294967295 eq {{zip64} index.failure@} when} when
    index.valid {{~index.length~} zip.endRecord lt
      {{missing-directory} index.failure@} {index.locate} if} when
    0 index.work# 0 index.nameBytes# 0 index.stop# 0 index.used# 0 index.cursor#
    index.valid {{~index.directory~} index.position# {~index.entries~} index.entry &&&} when
    index.valid {{~index.position~} {~index.end~} ne {{directory-size} index.failure@} when} when
    index.select
 endframe} 'zipopen' ><
{0 frame {~index.cursor~} {~index.used~} lt {index.cursor;} when index.select endframe} 'zipnext' ><
{0 frame {~index.bytes~} endframe} 'zipsize' ><

{index.names n~ :item [l]
 {~:item~} {~index.wanted~} same {n~ index.cursor#} when} index.match$
{1 frame asbytes index.wanted@
    {~index.used~} index.cursor#
    index.valid {{~index.used~} index.match &&&} when
    index.select {dup {} same {drop {missing-member} no} {yes} if} when
 endframe} 'zipseek' ><

{1 frame inflate.budget@
    {~index.path~} {~index.start~} {~index.stored~} {~inflate.budget~} inflate.open
    {zip} inflate.mode@
    {~index.selected~} {} same {{no-current-member} inflate.stop} when
    {~index.bytes~} inflate.left~ gt {{expansion-limit} inflate.stop} when
    {~index.bytes~} inflate.left# {~index.bytes~} inflate.expectedSize#
    {~index.expected~} inflate.expectedCRC@
    {~index.encoding~} 0 eq
      {1 inflate.active# 1 inflate.final# 0 inflate.kind# {~index.stored~} inflate.remaining#} when
    inflate.status
 endframe} 'zipstream' ><

{zipstream {drop inflateall} when} 'zipreadlimit' ><
{archivebudget zipreadlimit}       'zipread' ><

{2 frame index.take@ index.from@
    {~index.selected~} {} same {{no-current-member} no}
    {{~index.encoding~} 0 ne {{compressed-member} no}
     {{~index.from~} le32 drop {{~index.take~} le32 drop} when
      {{~index.from~} {~index.take~} add {~index.bytes~} le
       {{~index.take~} 0 eq {{} yes}
        {{~index.start~} {~index.from~} add {~index.take~} index.read} if}
       {{outside-member} no} if}
      {{invalid-range} no} if} if} if
 endframe} 'zippart' ><
{call-zipopen} index.failure@ {} index.selected@ 0 index.bytes@ 0 index.used# 0 index.cursor#
zipnew
endframe
