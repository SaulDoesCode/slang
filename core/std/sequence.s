{std/sequence.s  Modular rhythms and scale degrees. Steps start at zero.} //
0 \( _sequence.s~ 1 \= \) <-?
0 \( 1 _sequence.s#
std/math.s.

{4 \( floor _seqShift@ floor 1 max _seqN@ floor 0 _seqN~ clamp _seqK@
 floor _seqShift~ sub _seqN~ mod _seqK~ mul _seqN~ mod _seqK~ lt
 {1} {0} if \)} 'pulseat' ><  {step pulses steps rotation → 1 for a hit, else 0} //
{3 \( floor _seqBy@ floor 1 max _seqSize@
 floor _seqBy~ mul _seqSize~ mod \)} 'cyclestep' ><  {step size stride → wrapped index} //
{3 \( -1 1 clamp _seqSwing@ 0 max _seqSpan@ floor _seqIndex@
 _seqIndex~ 2 mod _seqSwing~ mul _seqIndex~ add _seqSpan~ mul \)} 'swingbeat' ><
{step beatsPerStep swing → absolute beat, odd steps delayed by positive swing} //
{3 \( _seqNotes@ _seqRoot@ floor _seqDegree@
 {~_seqNotes~} _seqLen \#l
 _seqLen~ 0 gt
 {{~_seqNotes~} _seqDegree~ _seqLen~ mod _seqOffset \[l]
  _seqDegree~ _seqLen~ div floor 12 mul _seqRoot~ add _seqOffset~ add yes}
 {0 no} if \)} 'scalenote' ><  {degree root list → MIDI note, ow clear for an empty scale} //
\)
