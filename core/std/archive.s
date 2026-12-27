{std/archive.s  Load archive and publication formats together.} //
std/tar.s.
std/epub.s.
{1 \( _bo \byte_archive {~_bo~} \)} 'archiveinfo' ><
{2 \( _bo \byte_member {~_bo~} \)} 'archiveget' ><
{0 0 readbytes {archiveinfo} when} 'archivefile' ><
{2 \( _member@ 0 0 readbytes {{~_member~} archiveget} when \)} 'readmember' ><
