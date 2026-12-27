{Single-disk ZIP with UTF-8 names. Keep the first failure until zipnew.} //
std/entries.s.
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
zipnew
endframe
