{Run from the program's working directory. Inspect a literal module
 and its literal using clauses without running any imported source.} //
std/path.s.
../core/src/bend/spans.s.
../core/src/bend/module-spans.s.

{ {~file~} {~problem~} > 2 <-- } fail$
{ {expected literal import} problem@ fail. } dynamicImport$
{ {~source~} n~ 1 bytepart levalue chars l } addByte$
{ chars start~ openingByte [l]
  openingByte~ openBrace~ ne dynamicImport.? //
  start~ inc inner# pos~ dec boundary#
  {~source~} inner~ boundary~ inner~ sub bytepart astext literal@ } quotation$

{Save a range for each using body. Skip ordinary text literals,
 including text that looks like an import.} //
{ inner~ starts l boundary~ ends l } schedule$
{ begins relative~ left [l] stops relative~ right [l]
  left~ start# right~ pos# quotation. } previous$
{ begins count #l count~ 3 lt dynamicImport.? //
  pos~ resume# start~ savedStart#
  -3 relative# previous. {~literal~} pathclean {paths l} {problem@ fail.} if
  -2 relative# previous. {~literal~} selections l
  -1 relative# previous. schedule.
  resume~ pos# savedStart~ start# } dependency$
{ nextspan. start~ length~ eq <-? //
  usingWord. matchedWord~ 1 eq dependency.? //
  start~ begins l pos~ stops l
  scanImports.. } scanImports$
{ starts pending #l pending~ 0 eq <-? //
  starts -l {~$~} pos# ends -l {~$~} length#
  begins l- stops l- scanImports.
  scanBodies.. } scanBodies$

{The parser sees exactly two quotations and the module marker.
 Keep the public list, and inspect only the second quotation.} //
{ {~file~} 0 0 readbytes {source@} {problem@ fail.} if
  {~source~} astext {drop} {problem@ fail.} if
  chars l- {~source~} bytelen length# length~ addByte &&&
  123 openBrace# importWords. 0 pos# moduleSpans.
  {~source~} exportsFrom~ exportsTo~ exportsFrom~ sub bytepart astext public@
  implementationFrom~ inner# implementationTo~ boundary# schedule.
  scanBodies. } declaration$

{A leave marker stays below the pending children of a module.
 Check every incoming selection, including edges to a cached file.} //
{ active n~ :ancestor [l]
  {~:ancestor~} {~file~} same {{cyclic import} problem@ fail.} when } ancestor$
{ known n~ :seen [l]
  {~:seen~} {~file~} same {n~ index#} when } cached$
{ {~file~} active l {} paths l {} selections l
  declaration.
  {~file~} known l {~public~} declarations l } enter$
{ active level #l level~ ancestor &&&
  known total #l -1 index# total~ cached &&&
  index~ 0 lt {enter.} {declarations index~ public [l]} if
  {~file~} checked l {~public~} advertised l {~selection~} requested l } visit$
{ paths pending #l pending~ 0 eq <-? //
  paths -l {~$~} file@ selections -l {~$~} selection@
  {~file~} {} same {active -l} {visit.} if
  walk.. } walk$

argc~ 1 ne {{expected a module file} > 2 <--} when
args 0 file [l] {~file~} pathclean {paths l} {problem@ fail.} if
{} selections l walk.

{Load the text library after scanning. Its chars word would otherwise
 shadow the scanner's byte list. Reuse the runtime's export checks.} //
std/modules.s.
{abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-.} module.symbols@
{ {~module.error~} {} differ {{~module.error~} problem@ fail.} when } verify$
{ checked n~ file [l] advertised n~ public [l] requested n~ selection [l]
  n~ reviewIndex# {} module.error@ {~public~} squish module.list verify.
  reviewIndex~ 0 ne {{~public~} squish {~selection~} {} module.select drop verify.} when } review$
checked reviewCount #l reviewCount~ review &&&
known total #l total~ {modules checked} >
