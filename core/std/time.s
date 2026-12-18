{std/time.s  UTC, proleptic Gregorian years 1 through 9999.
 Timestamps are integral Unix seconds. No local time or leap seconds.
 Invalid inputs give time-error. Calendar arithmetic uses 400-year eras
 starting in March so the leap day ends the year.} //
0 \( _time.s~ 1 \= \) <-?
0 \( 1 _time.s#
std/sys.s.
std/math.s.
std/text.s.

{div floor} '_tquot' ><
{0 \( 1 _tvalid# \)} '_tstart' ><
{0 \( 0 _tvalid# \)} '_tbad' ><
{_thi@ _tlo@ _tnum@
 {~_tnum~} {~_tnum~} floor same _tbad!
 {~_tnum~} {~_tlo~} {~_thi~} within _tbad!} '_tcheck' ><
{_tvalid~ 1 eq} '_tok' ><
{dup {time-error} differ} 'timeok' ><  {result → result, ow signals success} //

{_tyear@ {~_tyear~} 4 mod 0 eq 1 0 drop? nip!
 {~_tyear~} 100 mod 0 ne 1 0 drop? nip!
 {~_tyear~} 400 mod 0 eq 1 0 drop? nip! add 1 min mul} '_tleap' ><
{_tstart dup 1 9999 _tcheck _tok {_tleap} {drop {time-error}} if} 'leapyear' ><  {year → 1 or 0} //
{{~_tm~} 2 eq {28 {~_ty~} _tleap add}
 {30 {~_tm~} {~_tm~} 8 _tquot add 2 mod add} if} '_tmonth' ><
{{~_ty~} 1 9999 _tcheck {~_tm~} 1 12 _tcheck} '_tym' ><
{_tm@ _ty@ _tstart _tym _tok {_tmonth} {{time-error}} if} 'monthdays' ><

{_ts@ _tmin@ _th@ _td@ _tm@ _ty@} '_ttake' ><
{{~_ty~} {~_tm~} 3 lt 1 0 drop? nip! sub _ty0@
 {~_tm~} {~_tm~} 3 lt 9 -3 drop? nip! add _tmp@
 {~_ty0~} 365 mul {~_ty0~} 4 _tquot add {~_ty0~} 100 _tquot sub {~_ty0~} 400 _tquot add
 {~_tmp~} 153 mul 2 add 5 _tquot add {~_td~} add 719469 sub
 86400 mul {~_th~} 3600 mul add {~_tmin~} 60 mul add {~_ts~} add} '_tseconds' ><
{{~_td~} 1 _tmonth _tcheck} '_tdaycheck' ><
{_ttake _tstart _tym _tok _tdaycheck?
 {~_th~} 0 23 _tcheck {~_tmin~} 0 59 _tcheck {~_ts~} 0 59 _tcheck
 _tok {_tseconds} {{time-error}} if} 'unixtime' ><  {year month day hour minute second → seconds} //
{0 0 0 unixtime} 'unixdate' ><  {year month day → seconds at midnight} //

{_tstart dup -62135596800 253402300799 _tcheck _tok} '_tstamp' ><
{_tsec@ {~_tsec~} 86400 _tquot 719468 add _tz@
 {~_tz~} 146097 _tquot _tera@ {~_tz~} 146097 mod _tdoe@
 {~_tdoe~} {~_tdoe~} 1460 _tquot sub {~_tdoe~} 36524 _tquot add
 {~_tdoe~} 146096 _tquot sub 365 _tquot _tyoe@
 {~_tdoe~} {~_tyoe~} 365 mul sub {~_tyoe~} 4 _tquot sub {~_tyoe~} 100 _tquot add _tdoy@
 {~_tdoy~} 5 mul 2 add 153 _tquot _tmp@
 {~_tyoe~} {~_tera~} 400 mul add {~_tmp~} 10 ge 1 0 drop? nip! add
 {~_tmp~} {~_tmp~} 10 ge -9 3 drop? nip! add
 {~_tdoy~} {~_tmp~} 153 mul 2 add 5 _tquot sub inc
 {~_tsec~} 3600 _tquot 24 mod {~_tsec~} 60 _tquot 60 mod {~_tsec~} 60 mod} '_tparts' ><
{_tstamp {_tparts} {drop {time-error}} if} 'utcparts' ><  {seconds → year month day hour minute second} //
{_tstamp {86400 _tquot 3 add 7 mod inc} {drop {time-error}} if} 'weekday' ><  {seconds → Monday 1 through Sunday 7} //
{dup 10 lt {0} {} drop? nip! swap cat} '_tpad' ><
{dup 100 _tquot _tpad swap 100 mod _tpad cat} '_ty4' ><
{_tparts _ttake {~_ty~} _ty4 {-} cat {~_tm~} _tpad cat {-} cat {~_td~} _tpad cat
 {T} cat {~_th~} _tpad cat {:} cat {~_tmin~} _tpad cat {:} cat {~_ts~} _tpad cat {Z} cat} '_tiso' ><
{_tstamp {_tiso} {drop {time-error}} if} 'isoutc' ><  {seconds → YYYY-MM-DDTHH:MM:SSZ} //
{unixnow isoutc} 'utcnow' ><
{_tstamp {1000 mul} {drop {time-error}} if} 'tomillis' ><
{_tstart dup -62135596800000 253402300799999 _tcheck _tok {1000 _tquot} {drop {time-error}} if} 'frommillis' ><

{_tstamp {86400 _tquot 86400 mul} {drop {time-error}} if} 'daystart' ><  {seconds → midnight UTC} //
{_tstamp {_tparts _ttake {~_ty~} _ty4 {-} cat {~_tm~} _tpad cat {-} cat {~_td~} _tpad cat}
 {drop {time-error}} if} 'utcdate' ><  {seconds → YYYY-MM-DD} //
{_tstamp {dup daystart swap _tparts _ttake {~_ty~} 1 1 unixdate sub 86400 div inc}
 {drop {time-error}} if} 'yearday' ><  {seconds → 1 through 366} //

{Parse only the canonical UTC form. Compare the complete rendering to
 reject alternate separators, implicit numeric conversions and overflow.} //
{0 \( {~_torig~} {-} { } subst {T} { } subst {:} { } subst {Z} {} subst _tflds \/l
 _tflds 0 _tyi \[l] _tflds 1 _tmi \[l] _tflds 2 _tdi \[l]
 _tflds 3 _thi0 \[l] _tflds 4 _tni \[l] _tflds 5 _tsi \[l] _tflds \l- \)
 {~_tyi~} 0 add {~_tmi~} 0 add {~_tdi~} 0 add
 {~_thi0~} 0 add {~_tni~} 0 add {~_tsi~} 0 add
 unixtime dup isoutc {~_torig~} same {time-error} drop? nip!} '_tparse' ><
{{time-error}} '_terror' ><
{1 \( _torig@ {~_torig~} len 20 eq _terror! _tparse? \)} 'isoparse' ><  {YYYY-MM-DDTHH:MM:SSZ → seconds} //
\)
