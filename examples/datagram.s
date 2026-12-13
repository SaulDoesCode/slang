{Use two ephemeral loopback ports. One packet can contain any bytes.} //
127.0.0.1:0 rx local udp_bind
127.0.0.1:0 tx sender udp_bind
tx local~ {00ff0041} sent udp_send
rx 1000 packet udp_recv
packet~ /peer source json_text  source~ sender~ = {same peer} >?
packet~ /hex payload json_text
packet~ /len size json_get  sent~ size~ payload~ >
tx local~ {} sent udp_send
rx 1000 packet udp_recv  packet~ /len size json_get  {empty packet} size~ >
rx 20 status udp_recv  status~ >!
rx status udp_close  tx status udp_close
