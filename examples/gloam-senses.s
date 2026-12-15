{16 light levels per stance, standing first. Sight in hundredths of a tile,
 suspicion per 30 Hz tick, footstep radius in hundredths of a tile.} //
{n~ 16 % =~ light#
 light~ 40 * =~ 150 + =~ range#
 light~ 2 * =~ 8 + =~ rise#
 340 noise#
 range~ 3 * =~ 5 / =~ low# rise~ 2 / =~ slow#
 n~ 15 >> low~ range#? //
 n~ 15 >> slow~ rise#? //
 n~ 15 >> 65 noise#? //
 range~ rise~ noise~ >} sense$
32 sense &&&
