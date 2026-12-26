{Build an asset bundle. Refuse to replace an existing archive.} //
std/zip.s.
zipnew
{info/title.txt} {Café at dawn} ziptext
{images/swatch.ppm} {50360a3220310a3235350aff8030102040} zipadd
{assets.zip} zipsave
{zipcount >} {ziperror > 1 <--} if
