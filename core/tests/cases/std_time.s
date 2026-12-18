std/time.s.
0 utcparts >
0 isoutc >
-1 isoutc >
-62135596800 isoutc >
253402300799 isoutc >
1970 1 1 unixdate >
2000 2 29 12 34 56 unixtime dup isoutc >
1900 2 29 unixdate >
0 weekday -345600 weekday >
-1 frommillis -1001 frommillis 10 tomillis >
{foo} isoutc >
2000 leapyear 1900 leapyear 2024 leapyear >
2024 2 monthdays 2023 2 monthdays 2024 9 monthdays >
2023 4 31 unixdate >
2020 1 1 24 0 0 unixtime >
2020 1 1 23 59 60 unixtime >
2020 0 monthdays >
2024.5 leapyear >
-62135596801 utcparts >
253402300800 isoutc >
sentinel 1234567890 utcparts unixtime isoutc >
-1 daystart >
0 utcdate >
2000 12 31 unixdate yearday >
sentinel {2000-02-29T12:34:56Z} isoparse >
{1900-02-29T00:00:00Z} isoparse >
{1969-12-31T23:59:59Z} isoparse >
{2000-02-29 12:34:56Z} isoparse >
{1970-01-01T00:00:00Z} isoparse >
{12345678901234567890} isoparse >
{bad} isoparse >
