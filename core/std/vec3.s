{std/vec3.s  right-handed spatial vectors, three adjacent values x y z} //
0 \( _vec3.s~ 1 \= \) <-?
0 \( 1 _vec3.s#
std/math.s.

{_wz@ _wy@ _wx@ {~_wx~} {~_wy~} {~_wz~} {~_wx~} {~_wy~} {~_wz~}} 'v3dup' ><   {a → a a} //
{_wc@ _wb@ _wa@ _wz@ _wy@ {~_wa~} add {~_wy~} {~_wb~} add {~_wz~} {~_wc~} add} 'v3add' ><   {a b → a+b} //
{_wc@ _wb@ _wa@ _wz@ _wy@ {~_wa~} sub {~_wy~} {~_wb~} sub {~_wz~} {~_wc~} sub} 'v3sub' ><   {a b → a-b} //
{_wk@ _wz@ _wy@ {~_wk~} mul {~_wy~} {~_wk~} mul {~_wz~} {~_wk~} mul} 'v3scale' ><   {a k → k a} //
{_wc@ _wb@ _wa@ _wz@ _wy@ {~_wa~} mul {~_wy~} {~_wb~} mul add {~_wz~} {~_wc~} mul add} 'v3dot' ><   {a b → dot product} //
{_wc@ _wb@ _wa@ _wz@ _wy@ _wx@
 {~_wy~} {~_wc~} mul {~_wz~} {~_wb~} mul sub
 {~_wz~} {~_wa~} mul {~_wx~} {~_wc~} mul sub
 {~_wx~} {~_wb~} mul {~_wy~} {~_wa~} mul sub} 'v3cross' ><   {a b → a cross b} //
{sq swap sq add swap sq add} 'v3len2' ><   {a → squared length} //
{v3len2 sqrt} 'v3len' ><   {a → length} //
{v3sub v3len2} 'v3dist2' ><   {a b → squared distance} //
{v3dist2 sqrt} 'v3dist' ><   {a b → distance} //
{v3dup v3len dup 0 eq inc? 1 swap div v3scale} 'v3unit' ><   {a → unit direction or zero} //
{_wt@ _wqz@ _wqy@ _wqx@ v3dup _wpz@ _wpy@ _wpx@
 {~_wqx~} {~_wqy~} {~_wqz~} {~_wpx~} {~_wpy~} {~_wpz~} v3sub {~_wt~} v3scale v3add} 'v3lerp' ><   {a b t → point at fraction t} //

{_wnz@ _wny@ _wnx@ {~_wnx~} {~_wny~} {~_wnz~} v3dot
 {~_wnx~} {~_wny~} {~_wnz~} v3len2 dup 0 eq inc? div _wp@
 {~_wnx~} {~_wny~} {~_wnz~} {~_wp~} v3scale} 'v3project' ><   {a direction → parallel component} //
{_whz@ _why@ _whx@ v3dup {~_whx~} {~_why~} {~_whz~} v3project v3sub} 'v3slide' ><   {velocity normal → tangential velocity} //
{_whz@ _why@ _whx@ v3dup {~_whx~} {~_why~} {~_whz~} v3project 2 v3scale v3sub} 'v3reflect' ><   {velocity normal → reflected velocity} //
{_wez@ _wey@ _wex@ _wsz@ _wsy@ _wsx@
 {~_wsx~} {~_wsy~} {~_wsz~} v3sub
 {~_wex~} {~_wey~} {~_wez~} {~_wsx~} {~_wsy~} {~_wsz~} v3sub v3dup _wdz@ _wdy@ _wdx@ v3dot
 {~_wdx~} {~_wdy~} {~_wdz~} v3len2 dup 0 eq inc? div 0 1 clamp _wu@
 {~_wdx~} {~_wdy~} {~_wdz~} {~_wu~} v3scale {~_wsx~} {~_wsy~} {~_wsz~} v3add} 'v3closest' ><   {point start end → nearest point on segment} //
\)
