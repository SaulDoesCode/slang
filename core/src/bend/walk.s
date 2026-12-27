{Plan byte classes and the order for inheriting fallback rows.
 The host passes 256 presence bits and one parent per state.} //
alphabet <_ links <_
{00 01 02 03 04 05 06 07 08 09 0a 0b 0c 0d 0e 0f
 10 11 12 13 14 15 16 17 18 19 1a 1b 1c 1d 1e 1f
 20 21 22 23 24 25 26 27 28 29 2a 2b 2c 2d 2e 2f
 30 31 32 33 34 35 36 37 38 39 3a 3b 3c 3d 3e 3f
 40 41 42 43 44 45 46 47 48 49 4a 4b 4c 4d 4e 4f
 50 51 52 53 54 55 56 57 58 59 5a 5b 5c 5d 5e 5f
 60 61 62 63 64 65 66 67 68 69 6a 6b 6c 6d 6e 6f
 70 71 72 73 74 75 76 77 78 79 7a 7b 7c 7d 7e 7f
 80 81 82 83 84 85 86 87 88 89 8a 8b 8c 8d 8e 8f
 90 91 92 93 94 95 96 97 98 99 9a 9b 9c 9d 9e 9f
 a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 aa ab ac ad ae af
 b0 b1 b2 b3 b4 b5 b6 b7 b8 b9 ba bb bc bd be bf
 c0 c1 c2 c3 c4 c5 c6 c7 c8 c9 ca cb cc cd ce cf
 d0 d1 d2 d3 d4 d5 d6 d7 d8 d9 da db dc dd de df
 e0 e1 e2 e3 e4 e5 e6 e7 e8 e9 ea eb ec ed ee ef
 f0 f1 f2 f3 f4 f5 f6 f7 f8 f9 fa fb fc fd fe ff} octets /l
{One replacement cell per target. Unit counts can use row offsets
 when the last row fits below the stop bit. Weighted scans need IDs.} //
{ n~ scale~ * =~ targetid#
  targetid~ 256 % =~ low#
  targetid~ low~ - =~ 256 / =~ high#
  stops n~ stop [l] stop~ 0 >> high~ 128 + =~ high#? //
  octets low~ lo [l] octets high~ hi [l]
  {~lo~~hi~} cell@ } packcell$
{ value~ 256 % =~ digit#
  octets digit~ byte [l] {~hex~~byte~} hex@
  value~ digit~ - =~ 256 / =~ value# } octet$
{ value~ 0 << value~ 4294967296 + =~ value#? //
  4 octet &&& } signedword$
{ lefts n~ first [l] rights n~ second [l] {} hex@
  first~ value# signedword. second~ value# signedword. {~hex~} > } pair$
{ packcell. {~cell~} > } replacement$
{ 1 scale# links~ stride#
  {~alphabet~} unit = <-! //
  count~ 1 - =~ links~ * =~ 32768 << links~ scale#? 0 stride#? // } choose$
{ mask <_ {~mask~} stops /l stops count #l choose. stride~ >
  count~ replacement &&&
  {~alphabet~} weighted = <-! //
  leftline <_ rightline <_ {~leftline~} lefts /l {~rightline~} rights /l
  count~ pair &&& } specialize$
{ {invalid fallback graph} > 2 <-- } bad$
{ used n~ flag [l] flag~ 0 == 1 width#? // } missing$
{ used n~ flag [l]
  flag~ 0 == 0 classes l? //
  flag~ 0 == 0 >? <-? //
  width~ classes l
  width~ > width; } classify$
{Build reverse links in flat lists. Root has no parent.} //
{ -1 heads l } init$
{ n~ 0 == <-? //
  parents n~ parent [l] parent~ count~ >>= bad.?
  heads parent~ head [l] head~ siblings l
  n~ heads parent~ l= } link$
{ child~ 0 << <-? //
  child~ queue l siblings child~ next [l] {~next~} child@ expand. } expand$
{ queue size #l n~ size~ >>= bad.?
  queue n~ state [l] state~ >
  heads state~ child [l] expand. } visit$
{Read one stop bit per state
 and one sparse row per line, each with a count and label/target pairs.} //
{ packcell. {~cell~} words l
  line <_ {~line~} sparse l {} rows l } prepare$
{ words 0 zero [l] {~zero~} row l } blank$
{Apply explicit transitions backwards so the first duplicate wins.} //
{ fields cursor~ target [l] cursor:
  fields cursor~ label [l] cursor:
  classes label~ column [l] words target~ word [l]
  {~word~} row column~ l= } edge$
{ queue n~ state [l] parents state~ parent [l]
  rows parent~ base [l] {~base~} row /l
  sparse state~ entries [l] {~entries~} fields /l
  fields 0 degree [l] degree~ 2 * =~ cursor#
  degree~ edge &&&
  row packed l/ {~packed~} rows state~ l= } inherit$
{ rows n~ packed [l] {~packed~} > } emit$
{ 1 scale#
  {~alphabet~} used /l {~links~} parents /l parents count #l
  0 width# 256 missing &&& 256 classify &&&
  width~ count~ * =~ 524288 >> bad.?
  width~ >
  count~ init &&&
  -1 siblings l
  count~ link &&&
  0 queue l count~ visit &&&
  bits <_
  {~bits~} stops /l
  count~ prepare &&&
  width~ blank &&& row root l/
  {~root~} rows 0 l= count~ inherit &&&
  count~ emit &&& } plan$
{Refine weighted states. First group by both signed deltas. Later
 passes split each group by the ordered classes of its successors.
 The caller has resolved failure edges and checked the stop bits.} //
{ r_line <_ {~r_line~} targets /l
  targets r_size #l r_size~ width~ == bad.! //
  {~r_line~} graph l -1 emptyheads l n~ identity l } readrow$
{ ids r_target~ group [l]
  group~ signature l
  hash~ 257 * =~ group~ + =~ count~ % =~ hash# } mix$
{ targets n~ r_target [l] mix. } successor$
{ prior r_state~ own [l] own~ hash# own~ signature l
  graph r_state~ r_line [l] {~r_line~} targets /l
  width~ successor &&&
  signature key l/ signature l- } refinekey$
{ lefts r_state~ a [l] rights r_state~ b [l]
  {~a~:~b~} key@
  a~ 257 * =~ b~ + =~ count~ % =~ count~ + =~ count~ % =~ hash# } weightkey$
{ r_head~ r_siblings l groups~ r_heads hash~ l=
  {~key~} keys l groups~ result l groups; } insertgroup$
{Each inserted group links to an older group or -1. The same lookup
 returns the matching group or the sentinel in the standalone reader.} //
{ probe~ 0 << <-? //
  0 candidate@ keys probe~ candidate [l]
  {~key~} {~candidate~} = <-? //
  -1 older@ r_siblings probe~ older [l] {~older~} probe# lookupgroup.. } lookupgroup$
{ n~ r_state#
  initial~ 1 == weightkey.? refinekey.! //
  r_heads hash~ r_head [l] r_head~ probe# lookupgroup.
  probe~ 0 << insertgroup.? probe~ result l! // } classifyrow$
{ emptyheads r_heads lcopy keys l- r_siblings l- result l-
  0 groups# count~ classifyrow &&& result ids lcopy } partition$
{If the refinement budget runs out, split by raw successors.
 Keeping the previous class preserves both deltas and every split.} //
{ ids prior lcopy identity ids lcopy partition. } exactrows$
{With one weight class every successor maps to that same class,
 so no ordered successor signature can split it.} //
{ groups~ 1 == <-? //
  groups~ count~ == <-? //
  groups~ previous# ids prior lcopy partition.
  groups~ previous~ == <-? //
  budget~ cells~ - =~ budget#
  budget~ cells~ << exactrows.? <-? //
  splitagain.. } splitagain$
{ ids n~ r_id [l] r_id~ > } emitid$
{ links~ width# leftline <_ rightline <_
  {~leftline~} lefts /l {~rightline~} rights /l lefts count #l
  count~ readrow &&& count~ width~ * =~ cells#
  1048576 budget# 1 initial# partition. 0 initial# splitagain.
  count~ emitid &&& } minimize$
{~alphabet~} refine = minimize.? //
{unit 1 weighted 1} {~alphabet~} 0 ?) 1 == specialize.? //
{unit 1 weighted 1 refine 1} {~alphabet~} 0 ?) 0 == plan.? //
