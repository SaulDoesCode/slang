{One input per 60 Hz tick. 0 hold, 1 up, 2 down, 3 center.} //
args 0 trace [l] {~trace~} inputs /l
24 width# 8 x# 0 y# 1 dx# 1 dy# 8 paddle# 0 hits# 0 misses# 0 tick#
{Optional save or load requires a store path. Slot v1 holds the tick and seven simulation values.} //
{slot-error > 2 <--} fail$
{play} mode`
{args 1 mode [l] args 2 file [l]
 {~mode~} save {} load {} {fail..} match
 file~ store status db_open fail.! //} openstore$
{argc~ 3 != fail.? // openstore..} path$
{args 1 mode [l] {~mode~} arcade != fail.? // 21 width#} arcadegame$
argc~ 0 == fail.? //
argc~ 2 == arcadegame.? //
argc~ 2 >> path.? //
{store court state db_get fail.! //
 state~ {} kind json_type fail.! // kind~ array != fail.? //
 state~ /9 kind json_type fail.? //
 state~ /0 field json_get fail.! //
 field~ 1 != fail.? //
 state~ /1 kind json_type fail.! // kind~ number != fail.? //
 state~ /1 field json_get fail.! // field~ 0 + =~ tick#
 state~ /2 kind json_type fail.! // kind~ number != fail.? //
 state~ /2 field json_get fail.! // field~ 0 + =~ x#
 state~ /3 kind json_type fail.! // kind~ number != fail.? //
 state~ /3 field json_get fail.! // field~ 0 + =~ y#
 state~ /4 kind json_type fail.! // kind~ number != fail.? //
 state~ /4 field json_get fail.! // field~ 0 + =~ dx#
 state~ /5 kind json_type fail.! // kind~ number != fail.? //
 state~ /5 field json_get fail.! // field~ 0 + =~ dy#
 state~ /6 kind json_type fail.! // kind~ number != fail.? //
 state~ /6 field json_get fail.! // field~ 0 + =~ paddle#
 state~ /7 kind json_type fail.! // kind~ number != fail.? //
 state~ /7 field json_get fail.! // field~ 0 + =~ hits#
 state~ /8 kind json_type fail.! // kind~ number != fail.? //
 state~ /8 field json_get fail.! // field~ 0 + =~ misses#
 x~ 0 << fail.? // x~ 24 >> fail.? // y~ 0 << fail.? // y~ 16 >> fail.? //
 paddle~ 2 << fail.? // paddle~ 14 >> fail.? //
 dx~ dx~ * =~ 1 != fail.? // dy~ dy~ * =~ 1 != fail.? //
 tick~ 0 << fail.? // hits~ 0 << fail.? // misses~ 0 << fail.? //
 hits~ misses~ + =~ tick~ >> fail.? //
 tick~ 1 % =~ 0 != fail.? // hits~ 1 % =~ 0 != fail.? // misses~ 1 % =~ 0 != fail.? //
 x~ 1 % =~ 0 != fail.? // y~ 1 % =~ 0 != fail.? // paddle~ 1 % =~ 0 != fail.? //
 x~ dx~ + =~ nextx# nextx~ 0 << fail.? // nextx~ 24 >> fail.? //
 y~ dy~ + =~ nexty# nexty~ 0 << fail.? // nexty~ 16 >> fail.? //
 store status db_close fail.! //} restore$
{~mode~} load = restore.? //
{paddle~ 2 {>>} check {paddle:} {} guard} up$
{paddle~ 14 {<<} check {paddle;} {} guard} down$
{0 dy~ - =~ dy# {wall} event`} wall$
{0 dx~ - =~ dx# {~event~ right} event`} rightwall$
{paddle~ 2 - =~ low# paddle~ 2 + =~ high#
 y~ low~ {<<} check y~ high~ {>>} check + =~ outside#
 outside~ {misses; {~event~ miss} event`} {hits; {~event~ hit} event`} guard
 1 dx#} contact$
{tick; {move} event`
 inputs n~ key [l] {~key~} 1 {up..} 2 {down..} 3 {8 paddle#} {} match
 x~ dx~ + =~ x# y~ dy~ + =~ y#
 y~ 0 {=} check y~ 16 {=} check + =~ {wall..} {} guard
 x~ width~ {=} check {rightwall..} {} guard
 x~ 0 {=} check {contact..} {} guard
 tick~ x~ y~ dx~ dy~ paddle~ hits~ misses~ {~event~} >} step$
inputs #l =~ step &&&
{store status db_begin fail.! //
 store court {[1,~tick~,~x~,~y~,~dx~,~dy~,~paddle~,~hits~,~misses~]} status db_put fail.! //
 store status db_commit fail.! //
 store status db_close fail.! //} snapshot$
{~mode~} save = snapshot.? //
