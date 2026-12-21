{std/stats.s  Streaming numeric summaries using Welford's update.
 Keep a scaled sum of squares for RMS. No sample history is retained.} //
0 \( _stats.s~ 1 \= \) <-?
0 \( 1 _stats.s#
std/math.s.

{0 \( 0 _statn# 0 _statlo# 0 _stathi# 0 _statmean# 0 _statm2#
 0 _statpeak# 0 _statsq# \)} 'statsreset' ><
statsreset
{_statx~ abs _statmag#
 _statmag~ _statpeak~ gt
 {_statpeak~ _statmag~ div sq _statsq~ mul inc _statsq# _statmag~ _statpeak#}
 {_statmag~ 0 gt {_statmag~ _statpeak~ div sq _statsq~ add _statsq#} when} if} '_statpower' ><
{_statn~ 0 eq {_statx~ _statlo# _statx~ _stathi#}
 {_statx~ _statlo~ lt {_statx~ _statlo#} when
  _statx~ _stathi~ gt {_statx~ _stathi#} when} if
 _statn; _statx~ _statmean~ sub _statdelta#
 _statdelta~ _statn~ div _statmean~ add _statmean#
 _statx~ _statmean~ sub _statdelta~ mul _statm2~ add _statm2#
 _statpower} '_statupdate' ><
{1 \( _statx# _statupdate \)} 'statsadd' ><
{{~_statlist~} n~ _statv \[l] _statv~ _statx# _statupdate} _statstep$
{1 \( _statlist@ {~_statlist~} _statlen \#l _statlen~ _statstep \&&& \)} 'statsappend' ><
{_statn~} 'statscount' ><
{0 \( _statn~ _statlo~ _statmean~ _stathi~ _statn~ 0 gt \)} 'statssummary' ><
{statsreset statsappend statssummary} 'lstats' ><
{_statline gather _statline lstats 0 \( _statline \l- \)} 'stats' ><
{0 \( _statn~ 0 gt {_statm2~ _statn~ div} {0} if _statn~ 0 gt \)} 'variance' ><
{0 \( _statn~ 1 gt {_statm2~ _statn~ dec div} {0} if _statn~ 1 gt \)} 'samplevariance' ><
{0 \( variance 0 max sqrt _statn~ 0 gt \)} 'stddev' ><
{0 \( _statn~ 0 gt {_statsq~ _statn~ div sqrt _statpeak~ mul} {0} if _statn~ 0 gt \)} 'rms' ><
{0 \( _statpeak~ _statn~ 0 gt \)} 'peak' ><
\)
