{std/quat.s  Right-handed rotations. Vector part first, scalar last.} //
0 \( _quat.s~ 1 \= \) <-?
0 \( 1 _quat.s#
std/vec3.s.
std/curve.s.

{0 0 0 1} 'qidentity' ><
{_qrw@ _qrz@ _qry@ _qrx@} '_qread' ><
{{~_qrx~} {~_qry~} {~_qrz~}} '_qxyz' ><
{_qxyz {~_qrw~}} '_qget' ><
{_qread _qget _qget} 'qdup' ><
{_qread _qxyz -1 v3scale {~_qrw~}} 'qconj' ><
{_qread _qxyz v3len2 {~_qrw~} sq add sqrt _qlen@
 {~_qlen~} 0 eq {qidentity}
 {_qxyz 1 {~_qlen~} div v3scale {~_qrw~} {~_qlen~} div} if} 'qunit' ><

{Compose a b by applying b first.} //
{_qbw@ _qbz@ _qby@ _qbx@} '_qbload' ><
{{~_qbx~} {~_qby~} {~_qbz~}} '_qbvec' ><
{_qbload _qread _qxyz _qbvec v3dot {~_qrw~} {~_qbw~} mul add} 'qdot' ><
{_qbload _qread _qxyz _qbvec v3cross
 _qxyz {~_qbw~} v3scale v3add _qbvec {~_qrw~} v3scale v3add
 {~_qrw~} {~_qbw~} mul _qxyz _qbvec v3dot sub} 'qmul' ><

{Half angle in radians after wrapping to one turn. Evaluate sine and
 cosine on the reduced interval by Horner's rule.} //
{2.8114572543455206e-15
 {~_qt2~} mul -7.647163731819816e-13 add
 {~_qt2~} mul 1.6059043836821613e-10 add
 {~_qt2~} mul -2.505210838544172e-08 add
 {~_qt2~} mul 2.7557319223985893e-06 add
 {~_qt2~} mul -0.0001984126984126984 add
 {~_qt2~} mul 0.008333333333333333 add
 {~_qt2~} mul -0.16666666666666666 add
 {~_qt2~} mul 1.0 add {~_qtheta~} mul} '_qsin' ><
{4.779477332387385e-14
 {~_qt2~} mul -1.1470745597729725e-11 add
 {~_qt2~} mul 2.08767569878681e-09 add
 {~_qt2~} mul -2.755731922398589e-07 add
 {~_qt2~} mul 2.48015873015873e-05 add
 {~_qt2~} mul -0.001388888888888889 add
 {~_qt2~} mul 0.041666666666666664 add
 {~_qt2~} mul -0.5 add
 {~_qt2~} mul 1.0 add} '_qcos' ><
{wrapturn pi mul _qtheta@ {~_qtheta~} sq _qt2@
 v3unit v3dup v3len2 0 eq {drop drop drop qidentity}
 {_qsin v3scale _qcos qunit} if} 'qturn' ><

{Shortest rotation between directions. At opposite poles choose a
 perpendicular by crossing with a basis away from the input axis.} //
{{~_qax~} {~_qay~} {~_qaz~}} '_qavec' ><
{v3unit _qbz@ _qby@ _qbx@ v3unit _qaz@ _qay@ _qax@
 _qavec _qbvec v3cross _qavec _qbvec v3dot inc _qscalar@
 {~_qscalar~} 0.5 lt {_qavec _qbvec v3add v3len2 0.5 mul _qscalar@} when
 v3dup v3len2 0 eq {{~_qscalar~} 0.5 lt} when
 {drop drop drop _qavec {~_qax~} sq 0.5 lt {1 0 0} {0 1 0} if v3cross 0}
 {{~_qscalar~}} if qunit} 'qbetween' ><

{Normalized linear blend on the shorter arc.} //
{0 1 clamp _qmix@ qunit _qbload qunit _qread
 _qxyz _qbvec v3dot {~_qrw~} {~_qbw~} mul add 0 lt
 {{~_qmix~} neg} {{~_qmix~}} if _qright@
 1 {~_qmix~} sub _qleft@
 _qxyz {~_qleft~} v3scale _qbvec {~_qright~} v3scale v3add
 {~_qrw~} {~_qleft~} mul {~_qbw~} {~_qright~} mul add qunit} 'qnlerp' ><

{point quaternion → rotated point. qrotateunit assumes unit length.} //
{_qread v3dup _qxyz v3cross -2 v3scale v3dup _qxyz v3cross -1 v3scale
 _qcz@ _qcy@ _qcx@ {~_qrw~} v3scale v3add
 {~_qcx~} {~_qcy~} {~_qcz~} v3add} 'qrotateunit' ><
{qunit qrotateunit} 'qrotate' ><
{point translation quaternion → point in the destination frame.} //
{_qread _qtz@ _qty@ _qtx@ _qget qrotate
 {~_qtx~} {~_qty~} {~_qtz~} v3add} 'qtransform' ><
{_qread v3sub _qget qconj qrotate} 'quntransform' ><
\)
