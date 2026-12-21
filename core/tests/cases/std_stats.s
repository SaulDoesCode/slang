std/stats.s.
2 4 4 4 5 5 7 9 stats >
variance stddev peak >
statsreset
variance {ok} {empty} if >
1 statsadd samplevariance {ok} {few} if >
2 statsadd 3 statsadd statssummary samplevariance >
-2 2 -2 2 levels \l
levels lstats rms peak >
1000000001 1000000002 1000000003 stats samplevariance >
statsreset levels statsappend 0 statsadd statssummary >
levels spill >
