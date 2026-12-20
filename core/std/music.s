{std/music.s  Equal temperament, timing, stereo and a gated linear envelope.
 All time inputs to one envelope use the same unit.} //
0 \( _music.s~ 1 \= \) <-?
0 \( 1 _music.s#
std/curve.s.

{12 div 2 swap pow} 'pitchratio' ><  {semitones → frequency multiplier} //
{69 sub pitchratio 440 mul} 'notehz' ><  {MIDI note → Hz} //
{20 div 10 swap pow} 'dbgain' ><  {decibels → amplitude multiplier} //
{dup 0 gt {60 swap div mul yes} {drop drop 0 no} if} 'beatseconds' ><  {beats bpm → seconds} //
{_musRate@ beatseconds {{~_musRate~} dup 0 gt {mul round yes} {drop drop 0 no} if} when}
 'beatframe' ><  {absolute beat bpm sampleRate → nearest frame} //
{1 add 0.5 mul saturate _musPan@ 1 {~_musPan~} sub sqrt {~_musPan~} sqrt}
 'pangains' ><  {pan from -1 to 1 → left and right equal-power gains} //

{_musT@ {~_musT~} {~_musA~} lt
 {{~_musT~} {~_musA~} div}
 {{~_musT~} {~_musA~} sub _musElapsed@
  {~_musElapsed~} {~_musD~} lt
  {1 {~_musS~} {~_musElapsed~} {~_musD~} div lerp}
  {{~_musS~}} if} if} '_musHeld' ><
{0 max _musR@ saturate _musS@ 0 max _musD@ 0 max _musA@ 0 max _musGate@ _musNow@
 {~_musNow~} 0 lt {0}
 {{~_musNow~} {~_musGate~} lt {{~_musNow~} _musHeld}
  {{~_musNow~} {~_musGate~} sub _musOff@
   {~_musOff~} {~_musR~} lt
   {{~_musGate~} _musHeld 1 {~_musOff~} {~_musR~} div sub mul} {0} if} if} if}
 'adsr' ><  {time gateDuration attack decay sustain release → level} //
\)
