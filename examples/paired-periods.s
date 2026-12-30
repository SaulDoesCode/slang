{Both positions come from the same sample. Their six and four
 steps repeat together every twelve inputs. The offset is always
 negative and its remainder is never zero on this shared cycle.} //
std/core.s.

sample <_
sample~ 6 mod 7 sub offset#
sample~ 4 mod 4 add stride#
offset~ stride~ mod width#
37 width~ mod >
