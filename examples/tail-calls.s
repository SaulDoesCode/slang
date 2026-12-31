{Two couriers take turns until there are no deliveries left.} //
std/core.s.
{ remaining~ 0 le <-? //
  remaining~ dec remaining#
  west;
  eastward..
} westward$
{ remaining~ 0 le <-? //
  remaining~ dec remaining#
  east;
  remaining~ 0 gt westward..?
} eastward$

deliveries <_
deliveries~ remaining#
0 west# 0 east#
westward.
west~ east~ >
