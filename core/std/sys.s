{std/sys.s  System queries preserve the line and append one number.
 Compare monotonic readings only by subtraction. Its origin is platform specific.} //
0 \( _sys.s~ 1 \= \) <-?
0 \( 1 _sys.s#
std/core.s.

{0 \( \sys_unix =~ \)}       'unixnow' ><   {→ Unix seconds, rounded down} //
{0 \( \sys_unix_ms =~ \)}    'unixms' ><    {→ Unix milliseconds, rounded down} //
{0 \( \sys_mono_ms =~ \)}    'monoms' ><    {→ monotonic milliseconds} //
{0 \( \sys_pid =~ \)}        'processid' >< {→ process ID, zero in a browser} //
{1 \( \>_ \)}                 'syswrite' ><  {text → write without framing} //
{0 \( \<_ {~_~} \)}           'sysread' ><   {→ one input line, eof~ holds status} //
{1 \( _sysfile \r {~_sysfile~} \)} 'sysload' ><   {path → text} //
{2 \( \w \)}                  'sysstore' ><  {path text → write or replace a file} //
{2 \( \+w \)}                 'sysappend' >< {path text → append to a file} //
{2 \( \mv \)}                 'sysmove' ><   {source destination → move a file} //
{1 \( \<-- \)}                'sysexit' ><   {status → terminate} //
\)
