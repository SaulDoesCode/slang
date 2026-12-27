{std/archive.s  Load archive and publication formats together.} //
std/tar.s.
std/epub.s.
{1 frame :result \byte_archive {~:result~} endframe} 'archiveinfo' ><
{2 frame :result \byte_member {~:result~} endframe} 'archiveget' ><
{2 frame :result \fs_archive {~:result~} endframe} 'archivefilelimit' ><
{3 frame :result \fs_member {~:result~} endframe} 'readmemberlimit' ><
{archivebudget archivefilelimit} 'archivefile' ><
{archivebudget readmemberlimit} 'readmember' ><
