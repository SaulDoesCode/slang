{std/archive.s  Load archive and publication formats together.} //
std/tar.s.
std/epub.s.
{1 \( _bo \byte_archive {~_bo~} \)} 'archiveinfo' ><
{2 \( _bo \byte_member {~_bo~} \)} 'archiveget' ><
{2 \( _bo \fs_archive {~_bo~} \)} 'archivefilelimit' ><
{3 \( _bo \fs_member {~_bo~} \)} 'readmemberlimit' ><
{67108864 archivefilelimit} 'archivefile' ><
{67108864 readmemberlimit} 'readmember' ><
