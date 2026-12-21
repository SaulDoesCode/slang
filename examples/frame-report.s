{Read frame durations from CSV and print a CSV summary.
 The first row names the columns. Times are in milliseconds.} //
std/csv.s.
std/stats.s.
{scene,ms
"hall, east",12
vault,16
stairs,20} csvload
{csvnext nip statsadd} _frame$
csvnext clear
csvcount dec _frame &&&
{frames} {min_ms} {mean_ms} {max_ms} csvrow say
statssummary csvrow say
