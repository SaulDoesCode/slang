{A surface channel. Contrast is percent, offset combines brightness,
 tint and grain in byte units. Clamp once at the output boundary.} //
args 0 rawcontrast [l] {~rawcontrast~} 0 + =~ contrast#
args 1 rawoffset [l] {~rawoffset~} 0 + =~ offset#
{n~ samples l} fill$ 256 fill &&&
{value#
 value~ 128 - =~ contrast~ * =~ 100 / =~ 128 + =~ offset~ + =~ shaded#
 shaded~ 0 {<<} check {0} {shaded~} guard positive#
 positive~ 255 {>>} check {255} {positive~} guard output#
 output~ 0 + =~
} finish$
⟪samples…⟫ finish.. ⨝ result into
result line l/ line~ >
