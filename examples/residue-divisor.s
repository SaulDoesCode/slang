{Use a seven-position cycle centered on zero. A shift multiplied
 by its successor cannot be negative at any integer position.} //
std/core.s.

position <_
position~ 7 mod 3 sub shift#
shift~ inc shift~ mul inc width#
position~ width~ mod >
