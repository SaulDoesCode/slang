{std/path.s  Lexical slash paths and deterministic recursive file search.} //
0 \( _path.s~ 1 \= \) <-?
0 \( 1 _path.s#
std/core.s.
{1 \( _bo \path_clean {~_bo~} \)} 'pathclean' ><
{2 \( _bo \path_join {~_bo~} \)} 'pathjoin' ><
{2 \( _bo \path_relative {~_bo~} \)} 'pathrelative' ><
{1 \( _bo \path_parent {~_bo~} \)} 'pathparent' ><
{1 \( _bo \path_base {~_bo~} \)} 'pathbase' ><
{1 \( _bo \path_ext {~_bo~} \)} 'pathext' ><
{1 \( _bo \path_stem {~_bo~} \)} 'pathstem' ><
{2 \( _bo \path_match {~_bo~} \)} 'pathmatch' ><
{2 \( _bo \fs_walk {~_bo~} \)} 'walkfiles' ><
\)
