std/csv.s.
{x,y,"hello, ""you"""
"a
b",,z
1,2,} csvload {valid} {bad} if csvcount >
csvnext csvrow >
2 csvat csvrow >
csvnext csvrow >
csvnext csvrow >
csvnext {bad} {end} if >
csvrewind csvnext csvrow >
{abc} csvat {bad} {invalid} if >
{a"b} csvload csverror csvcount >
{"a"b} csvload csverror >
{good
"bad} csvload csverror csvcount >
{} csvload csvcount >
{é} {東京} { a } {} csvrow csvload csvnext csvrow >
{a~_csvcr~~_nl~b~_csvcr~c~_nl~} csvload csvcount >
