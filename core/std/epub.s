{std/epub.s  Reflowable EPUB 3 books. Chapters accept plain UTF-8 text.
 Build the container on demand and restore any unrelated ZIP builder.} //
0 \( _epub.s~ 1 \= \) <-?
0 \( 1 _epub.s#
std/zip.s.
std/text.s.
{1 \( {&} {&amp;} subst {<} {&lt;} subst {>} {&gt;} subst
 {"} {&quot;} subst {'} {&apos;} subst \)} 'xmlescape' ><
{0 \( {~_eerr~} \)} 'epuberror' ><
{0 \( _en~ \)} 'epubcount' ><
{{~_eerr~} {} same} '_eok' ><
{4 \( xmlescape _eauthor@ xmlescape _etitle@ xmlescape _elang@ xmlescape _eid@
 {} _eerr@ 0 _en# _echapters \l- _etoc \l- _eitems \l- _espine \l-
 {} _ecover@ {} _estyle@ {} _ecitem@ {} _esitem@
 {~_eid~} {} same {{missing-id} _eerr@} when
 {~_elang~} {} same {{missing-language} _eerr@} when
 {~_etitle~} {} same {{missing-title} _eerr@} when _eok \)} 'epubnew' ><
{1 \( _estyle@ _eok \)} 'epubstyle' ><
{1 \( _ecover@ _eok
 {{~_ecover~} 0 8 bytepart {89504e470d0a1a0a} same
 {} {{expected-png} _eerr@} if} when _eok \)} 'epubcover' ><
{2 \( xmlescape {~_nl~} {</p><p>} subst _ebody@ xmlescape _eheading@
 _eok {{~_eheading~} {} same {{missing-heading} _eerr@} when} when
 _eok {_en;
 {<section><h1>~_eheading~</h1><p>~_ebody~</p></section>} _echapters \l
 {<li><a href="ch~_en~.xhtml">~_eheading~</a></li>} _etoc \l
 {<item id="ch~_en~" href="ch~_en~.xhtml" media-type="application/xhtml+xml"/>} _eitems \l
 {<itemref idref="ch~_en~"/>} _espine \l} when {} _ebody@ _eok \)} 'epubchapter' ><
{zip.names _eoldnames \lcopy zip.records _eoldlocal \lcopy zip.directory _eoldcentral \lcopy
 {~zip.failure~} _eolderr@ zip.entries~ _eoldn# zip.offset~ _eoldoff# zip.directorySize~ _eoldsize#
 zip.compress~ _eoldmode# zipnew} '_epush' ><
{_eoldnames zip.names \lcopy _eoldlocal zip.records \lcopy _eoldcentral zip.directory \lcopy
 _eoldnames \l- _eoldlocal \l- _eoldcentral \l-
 {~_eolderr~} zip.failure@ _eoldn~ zip.entries# _eoldoff~ zip.offset# _eoldsize~ zip.directorySize#
 _eoldmode~ zip.compress#} '_epop' ><
{_echapters n~ _ech \[l] n~ inc _eindex#
 {EPUB/ch~_eindex~.xhtml}
 {~_ehead~<title>~_etitle~ — ~_eindex~</title></head><body>~_ech~</body></html>} ziptext} _eputchapter$
{_epush
 {mimetype} {application/epub+zip} ziptext zipcompress
 {META-INF/container.xml}
 {<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="EPUB/book.opf" media-type="application/oebps-package+xml"/></rootfiles></container>} ziptext
 {} _elink@ {} _esitem@ {} _ecitem@
 {~_estyle~} {} differ
 {{EPUB/style.css} {~_estyle~} ziptext
  {<link rel="stylesheet" href="style.css" type="text/css"/>} _elink@
  {<item id="style" href="style.css" media-type="text/css"/>} _esitem@} when
 {~_ecover~} {} differ
 {{EPUB/cover.png} {~_ecover~} zipadd
  {<item id="cover" href="cover.png" media-type="image/png" properties="cover-image"/>} _ecitem@} when
 {<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" lang="~_elang~" xml:lang="~_elang~"><head>~_elink~} _ehead@
 _en~ _eputchapter \&&&
 _etoc _enav {} \l/ _eitems _emanifest {} \l/ _espine _erefs {} \l/
 {EPUB/nav.xhtml}
 {~_ehead~<title>~_etitle~</title></head><body><nav epub:type="toc"><h1>~_etitle~</h1><ol>~_enav~</ol></nav></body></html>} ziptext
 {EPUB/book.opf}
 {<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="bookid">
<metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
<dc:identifier id="bookid">~_eid~</dc:identifier><dc:language>~_elang~</dc:language>
<dc:title>~_etitle~</dc:title><dc:creator>~_eauthor~</dc:creator>
<meta property="dcterms:modified">2000-01-01T00:00:00Z</meta></metadata>
<manifest><item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>~_ecitem~~_esitem~~_emanifest~</manifest>
<spine>~_erefs~</spine></package>} ziptext
 zipbytes _ebook@ ziperror _eerr@ _epop} '_epack' ><
{0 \( _eok {_en~ 0 eq {{empty-book} _eerr@} when} when
 _eok {_epack {~_ebook~} {} _ebook@} {{}} if _eok \)} 'epubbytes' ><
{1 \( _edest@ epubbytes {_efile@ {~_edest~} {-} {~_efile~} publishbytes
 {drop} {_eerr@} if {} _efile@} {drop} if _eok \)} 'epubsave' ><
{call-epubnew} _eerr@ 0 _en#
\)
