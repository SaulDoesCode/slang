{Build a book and package a reading note alongside it for distribution.} //
std/archive.s.
{urn:example:tidelines} {en} {Tidelines} {M. Reed} epubnew
{The quay} {At six, the fish market clock chimed twice.
By seven the steps had disappeared under the tide.} epubchapter
{The chart} {Someone had penciled a second shoreline on the chart.} epubchapter
epubbytes {book@} {epuberror > 1 <--} if
tarnew {tidelines.epub} {~book~} taradd
{README.txt} {Open tidelines.epub in an EPUB 3 reader.} tartext
{tidelines.tar.gz} tgzsave {tarcount >} {tarerror > 1 <--} if
