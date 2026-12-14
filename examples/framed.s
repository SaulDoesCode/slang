{A listener can be reused after a timed accept. The frame limit counts UTF-8 bytes.} //
127.0.0.1:0 listener address tcp_listen
listener server 10 status tcp_accept status~ >!
address~ client 1000 peer tcp_connect
listener server 1000 peer tcp_accept
listener status tcp_close
client {hi λ} 1000 sent tcp_send
client {} 1000 status tcp_send
server 5 1000 text tcp_recv sent~ text~ >
server 0 1000 blank tcp_recv {empty frame} >?
server {pong} 1000 status tcp_send
client 3 1000 status tcp_recv status~ >!
client status tcp_close status~ >!
server status tcp_close
