{std/vec.s  planar geometry. Each vector occupies two adjacent values x y.} //
0 \( _vec.s~ 1 \= \) <-?
0 \(  1 _vec.s#
std/math.s.

{_vy@ _vx@ {~_vx~} {~_vy~} {~_vx~} {~_vy~}}                  'vdup' ><     {a → a a} //
{_vb@ _va@ _vy@ _vx@ {~_vx~} {~_va~} add {~_vy~} {~_vb~} add} 'vadd' ><     {a b → a+b} //
{_vb@ _va@ _vy@ _vx@ {~_vx~} {~_va~} sub {~_vy~} {~_vb~} sub} 'vsub' ><     {a b → a-b} //
{_vk@ _vy@ {~_vk~} mul {~_vy~} {~_vk~} mul}                   'vscale' ><   {a k → k a} //
{neg swap}                                                     'vperp' ><    {x y → -y x} //
{_vb@ _va@ _vy@ {~_va~} mul {~_vy~} {~_vb~} mul add}           'vdot' ><     {a b → dot product} //
{_vb@ _va@ _vy@ {~_vb~} mul {~_vy~} {~_va~} mul sub}           'vcross' ><   {a b → signed area} //
{sq swap sq add}                                               'vlen2' ><    {a → squared length} //
{vlen2 sqrt}                                                   'vlen' ><     {a → length} //
{vsub vlen}                                                    'vdist' ><    {a b → distance} //
{vdup vlen dup 0 eq inc? 1 swap div vscale}                    'vunit' ><    {a → unit direction or zero} //
{_vt@ _vqy@ _vqx@ vdup _vpy@ _vpx@ {~_vqx~} {~_vqy~} {~_vpx~} {~_vpy~} vsub {~_vt~} vscale vadd} 'vlerp' ><  {a b t → point at fraction t} //

{Projection onto a direction of any length. A zero direction contributes zero.} //
{_vny@ _vnx@ {~_vnx~} {~_vny~} vdot {~_vnx~} {~_vny~} vlen2 dup 0 eq inc? div _vp@ {~_vnx~} {~_vny~} {~_vp~} vscale} 'vproject' ><
{_vhy@ _vhx@ vdup {~_vhx~} {~_vhy~} vproject vsub}            'vslide' ><   {velocity normal → tangential velocity} //
{_vhy@ _vhx@ vdup {~_vhx~} {~_vhy~} vproject 2 vscale vsub}   'vreflect' >< {velocity normal → reflected velocity} //

{Nearest point on a segment. Coincident endpoints return the endpoint.} //
{_vey@ _vex@ _vsy@ _vsx@
 {~_vsx~} {~_vsy~} vsub
 {~_vex~} {~_vey~} {~_vsx~} {~_vsy~} vsub vdup _vdy@ _vdx@ vdot
 {~_vdx~} {~_vdy~} vlen2 dup 0 eq inc? div 0 1 clamp _vu@
 {~_vdx~} {~_vdy~} {~_vu~} vscale {~_vsx~} {~_vsy~} vadd}     'vclosest' >< {point start end → closest point} //
\)
