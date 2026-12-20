{A door handle two units from the hinge. Rotate around world up,
 then translate by the hinge position. Return to local coordinates.} //
std/quat.s.
{round zround@ round yround@ round {~yround~} {~zround~}} 'round3' ><
{0 1 0 0.25 qturn} 'swing' ><
2 0 0 10 0 5 swing qtransform round3 >
10 0 3 10 0 5 swing quntransform round3 >
{Aim the local forward vector at a target directly behind it.} //
0 0 1 0 0 1 0 0 -1 qbetween qrotate round3 >
