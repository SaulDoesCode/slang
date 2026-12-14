{One input per 60 Hz tick. 0 hold, 1 up, 2 down, 3 center.} //
args 0 trace [l] {~trace~} inputs /l
0 duo# 8 rival# 0 returns# 0 faults#
24 width# 8 x# 0 y# 1 dx# 1 dy# 8 paddle# 0 hits# 0 misses# 0 tick#
{Optional save or load requires a store path. Slot v2 adds the second paddle and counters.} //
{slot-error > 2 <--} fail$
{play} mode`
{1 duo# 21 width# {~rivalLog~} other /l
 inputs #l =~ length# other #l =~ length~ != fail.? //} pair$
{args 1 mode [l] args 2 file [l]
 {~mode~} save {} load {} sync {} {fail..} match
 file~ store status db_open fail.! //} openstore$
{args 1 mode [l] {~mode~} {duo} {=} check {args 2 rivalLog [l] pair..} {openstore..} guard} three$
{args 3 rivalLog [l] pair.. openstore..} four$
{args 1 mode [l] {~mode~} arcade != fail.? // 21 width#} arcadegame$
{args 1 role [l] args 2 file [l] args 3 endpoint [l] args 4 loss [l]
 {~role~} host {1 hosting#} join {0 hosting#} {fail..} match
 {~loss~} clean {0 drop#} test {1 drop#} {fail..} match
 1 duo# 21 width# {network} mode`
 file~ store status db_open fail.! //} networkgame$
argc~ 1 {} 2 {arcadegame..} 3 {three..} 4 {four..} 5 {networkgame..} {fail..} match
{state~ /12 kind json_type fail.? //
 state~ /9 kind json_type fail.! // kind~ number != fail.? //
 state~ /9 field json_get fail.! // field~ 0 + =~ rival#
 state~ /10 kind json_type fail.! // kind~ number != fail.? //
 state~ /10 field json_get fail.! // field~ 0 + =~ returns#
 state~ /11 kind json_type fail.! // kind~ number != fail.? //
 state~ /11 field json_get fail.! // field~ 0 + =~ faults#
 rival~ 2 << fail.? // rival~ 14 >> fail.? // rival~ 1 % =~ 0 != fail.? //
 returns~ 0 << fail.? // faults~ 0 << fail.? //
 returns~ 1 % =~ 0 != fail.? // faults~ 1 % =~ 0 != fail.? //
 returns~ faults~ + =~ tick~ >> fail.? //} restorepair$
{state~ {} kind json_type fail.! // kind~ array != fail.? //
 state~ /0 kind json_type fail.! // kind~ number != fail.? //
 state~ /0 field json_get fail.! //
 duo~ {field~ 2 != fail.? //} {field~ 1 != fail.? // state~ /9 kind json_type fail.? //} guard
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
 x~ 0 << fail.? // x~ width~ >> fail.? // y~ 0 << fail.? // y~ 16 >> fail.? //
 paddle~ 2 << fail.? // paddle~ 14 >> fail.? //
 dx~ dx~ * =~ 1 != fail.? // dy~ dy~ * =~ 1 != fail.? //
 tick~ 0 << fail.? // hits~ 0 << fail.? // misses~ 0 << fail.? //
 hits~ misses~ + =~ tick~ >> fail.? //
 tick~ 1 % =~ 0 != fail.? // hits~ 1 % =~ 0 != fail.? // misses~ 1 % =~ 0 != fail.? //
 x~ 1 % =~ 0 != fail.? // y~ 1 % =~ 0 != fail.? // paddle~ 1 % =~ 0 != fail.? //
 x~ dx~ + =~ nextx# nextx~ 0 << fail.? // nextx~ width~ >> fail.? //
 y~ dy~ + =~ nexty# nexty~ 0 << fail.? // nexty~ 16 >> fail.? //
 duo~ {restorepair..} {} guard} decode$
{store court state db_get fail.! // decode..
 {~mode~} load {=} check {store status db_close fail.! //} {} guard} restore$
{~mode~} load = restore.? //
{~mode~} sync = restore.? //
{paddle~ 2 {>>} check {paddle:} {} guard} up$
{paddle~ 14 {<<} check {paddle;} {} guard} down$
{0 dy~ - =~ dy# {wall} event`} wall$
{0 dx~ - =~ dx# {~event~ right} event`} rightwall$
{paddle~ 2 - =~ low# paddle~ 2 + =~ high#
 y~ low~ {<<} check y~ high~ {>>} check + =~ outside#
 outside~ {misses; {~event~ miss} event`} {hits; {~event~ hit} event`} guard
 1 dx#} contact$
{{~action~} 1 {rival~ 2 {>>} check {rival:} {} guard} 2 {rival~ 14 {<<} check {rival;} {} guard} 3 {8 rival#} {} match} moveother$
{rival~ 2 - =~ low# rival~ 2 + =~ high#
 y~ low~ {<<} check y~ high~ {>>} check + =~ outside#
 outside~ {faults; {~event~ miss} event`} {returns; {~event~ hit} event`} guard} returnball$
{tick; {move} event`
 {~key~} 1 {up..} 2 {down..} 3 {8 paddle#} {} match
 duo~ {moveother..} {} guard
 x~ dx~ + =~ x# y~ dy~ + =~ y#
 y~ 0 {=} check y~ 16 {=} check + =~ {wall..} {} guard
 x~ width~ {=} check {rightwall.. duo~ {returnball..} {} guard} {} guard
 x~ 0 {=} check {contact..} {} guard
 duo~ {tick~ x~ y~ dx~ dy~ paddle~ hits~ misses~ rival~ returns~ faults~ {~event~} >}
 {tick~ x~ y~ dx~ dy~ paddle~ hits~ misses~ {~event~} >} guard} advance$
{inputs n~ key [l] duo~ {other n~ action [l]} {} guard advance..} step$
{~mode~} network {!=} check {inputs #l =~ step &&&} {} guard
{duo~ {{[2,~tick~,~x~,~y~,~dx~,~dy~,~paddle~,~hits~,~misses~,~rival~,~returns~,~faults~]} payload`}
 {{[1,~tick~,~x~,~y~,~dx~,~dy~,~paddle~,~hits~,~misses~]} payload`} guard} encode$
{store status db_begin fail.! // encode..
 store court payload~ status db_put fail.! //
 store status db_commit fail.! //
 store status db_close fail.! //} snapshot$
{~mode~} save = snapshot.? //
{~mode~} sync = snapshot.? //

{Persistent loopback peers. Only the host needs an existing v2 slot.} //
{peer-error > 3 <--} abortpeer$
{link 4096 2000 line tcp_recv abortpeer.! //} readpeer$
{restore.. 127.0.0.1:0 listener address tcp_listen abortpeer.! //
 endpoint~ address~ w
 listener link 15000 peer tcp_accept abortpeer.! //
 listener status tcp_close abortpeer.! //
 link state~ 2000 status tcp_send abortpeer.! //} listenpeer$
{endpoint~ link 2000 peer tcp_connect abortpeer.! //
 readpeer.. {~line~} state` decode..} joinpeer$
{link local~ 2000 status tcp_send abortpeer.! // readpeer.. {~line~} remote`
 link {court2 ~count~ ~tick~} 2000 status tcp_send abortpeer.! // readpeer..
 {~line~} {court2 ~count~ ~tick~} != abortpeer.? //} hello$
{message~ tohex to_hex abortpeer.! //
 sock remote~ tohex~ sent udp_send abortpeer.! //} transmit$
{1 valid# {~incoming~} {~turn~:0} {{0} theirs`} {~turn~:1} {{1} theirs`}
 {~turn~:2} {{2} theirs`} {~turn~:3} {{3} theirs`} {0 valid#} match} unpack$
{unpack.. valid~ {{ok} request` 0 waiting#} {} guard} parsepacket$
{packet~ /peer sender json_text abortpeer.! //
 {~sender~} {~remote~} {=} check {
 packet~ /hex encoded json_text abortpeer.! //
 encoded~ incoming from_hex parsepacket.? //} {} guard} received$
{sock 4 packet udp_recv received.? //
 {~packet~} timeout {=} check {0 waiting#} {} guard} pollpeer$
{waiting~ {pollpeer..} {} guard} attempt$
{link request~ 2000 status tcp_send abortpeer.! // readpeer..
 {~line~} retry {link message~ 2000 status tcp_send abortpeer.! //} ok {} {abortpeer..} match
 {~request~} retry {=} check {readpeer.. {~line~} incoming` unpack.. valid~ 0 = abortpeer.? // repairs;} {} guard} repair$
{inputs n~ mine [l]
 {~mine~} 0 {} 1 {} 2 {} 3 {} {abortpeer..} match
 tick~ 1 + =~ turn# {~turn~:~mine~} message`
 drop~ {turn~ 7 % =~ rem# rem~ 0 {!=} check {
 transmit.. turn~ 5 % =~ rem# rem~ 0 {=} check {transmit..} {} guard} {} guard} {transmit..} guard
 {retry} request` 1 waiting# 4 attempt &&&
 repair..
 hosting~ {{~mine~} key` {~theirs~} action`} {{~theirs~} key` {~mine~} action`} guard
 advance..} playturn$
{127.0.0.1:0 sock local udp_bind abortpeer.! //
 inputs #l =~ count# 0 repairs#
 hosting~ {listenpeer..} {joinpeer..} guard
 hello.. count~ playturn &&&
 encode.. link payload~ 2000 status tcp_send abortpeer.! // readpeer.. {~line~} {~payload~} != abortpeer.? //
 link status tcp_close abortpeer.! // sock status udp_close abortpeer.! //
 snapshot.. {repairs ~repairs~} >} session$
{~mode~} network = session.? //
