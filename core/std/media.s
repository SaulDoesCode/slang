{std/media.s  In-memory P6 images and signed PCM16 WAVE files as hex.
 Encode first, then choose whether and where to publish the finished bytes.} //
0 \( _media.s~ 1 \= \) <-?
0 \( 1 _media.s#
std/bytes.s.
std/math.s.

{-1 1 clamp 32768 mul round 32767 min dup 0 lt {65536 add} when le16} 'pcm16' ><
{{media-size-error} no} '_medFail' ><
{{~_medWidth~} le16 _medTest@
 {{~_medTest~} levalue _medW# _medW~ 0 gt} when
 {{~_medHeight~} le16 _medTest@} when
 {{~_medTest~} levalue _medH# _medH~ 0 gt} when
 {{~_medData~} bytelen _medN@} when
 {{~_medN~} _medW~ _medH~ mul 3 mul eq} when
 {{~_medW~ ~_medH~} asbytes _medDim@
  {50360a~_medDim~0a3235350a~_medData~} _medOut@
  {~_medOut~} bytelen drop {{~_medOut~} yes} {_medFail} if}
 {_medFail} if} '_medImage' ><
{3 \( _medData@ _medHeight@ _medWidth@ _medImage \)} 'ppmbytes' ><

{_medC~ 2 mul _medAlign#
 {~_medLen~} 36 add le32 _medSize@ {~_medLen~} le32 _medBytes@
 _medAlign~ le16 _medBlock@ _medRate~ _medAlign~ mul le32 _medSpeed@
 {52494646~_medSize~57415645666d7420100000000100~_medChannels~~_medHz~~_medSpeed~~_medBlock~100064617461~_medBytes~~_medData~} yes} '_medWave' ><
{{~_medCh~} le16 _medChannels@
 {{~_medChannels~} levalue _medC# _medC~ 1 2 within} when
 {{~_medSample~} le32 _medHz@} when
 {{~_medHz~} levalue _medRate# _medRate~ 1 768000 within} when
 {{~_medData~} bytelen _medLen@} when
 {{~_medLen~} 16777172 le} when
 {{~_medLen~} _medC~ 2 mul mod 0 eq} when
 {_medWave} {_medFail} if} '_medSound' ><
{3 \( _medData@ _medCh@ _medSample@ _medSound \)} 'wavbytes' ><
\)
