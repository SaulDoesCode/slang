{Keep each coordinate within the sensor range, then return
 the squared distance and the sign of the horizontal offset.} //
std/math.s.

{-100 100 clamp}              'bounded' ><
{bounded sq swap bounded sq add} 'distance2' ><

horizontal <_
vertical <_
horizontal~ vertical~ distance2 >
horizontal~ sign >
