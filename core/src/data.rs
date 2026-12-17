// Commands shared by the machine, a standalone build and generated native Rust.
use crate::flat::Store;
use crate::json::J;
use std::collections::{BTreeMap, HashMap};
use std::io::{ErrorKind, Read, Write};
use std::net::{SocketAddr, TcpListener, TcpStream, UdpSocket};
use std::time::{Duration, Instant};

type Reply = Result<String, String>;

#[derive(Default)]
pub struct Data {
    tcp: HashMap<String, Endpoint>,
    sockets: HashMap<String, UdpSocket>,
    stores: HashMap<String, Store>,
    pub(crate) query: Option<Store>,
}

fn io(e: std::io::Error) -> String {
    e.to_string()
}

fn hex(bytes: &[u8]) -> String {
    use std::fmt::Write;
    let mut out = String::with_capacity(bytes.len() * 2);
    for x in bytes {
        write!(out, "{x:02x}").unwrap()
    }
    out
}

fn bytes(s: &str) -> Result<Vec<u8>, String> {
    if s.len() % 2 != 0 || !s.bytes().all(|c| c.is_ascii_hexdigit()) {
        return Err("invalid hex".into());
    }
    (0..s.len())
        .step_by(2)
        .map(|i| u8::from_str_radix(&s[i..i + 2], 16).map_err(|_| "invalid hex".into()))
        .collect()
}

const MAX_FRAME: usize = 1 << 20;

fn timeout(ms: &str) -> Result<Duration, String> {
    ms.parse::<u32>()
        .ok()
        .filter(|&n| n > 0)
        .map(|n| Duration::from_millis(n.into()))
        .ok_or_else(|| "expected positive timeout in ms".into())
}

fn remaining(end: Instant) -> Result<Duration, String> {
    end.checked_duration_since(Instant::now())
        .filter(|d| !d.is_zero())
        .ok_or_else(|| "timeout".into())
}

fn net_error(err: std::io::Error) -> String {
    match err.kind() {
        ErrorKind::TimedOut | ErrorKind::WouldBlock => "timeout".into(),
        _ => io(err),
    }
}

// A single absolute deadline covers the length prefix and the payload, even
// if the sender keeps making partial progress.
fn receive(s: &mut TcpStream, end: Instant, mut buf: &mut [u8]) -> Result<(), String> {
    while !buf.is_empty() {
        s.set_read_timeout(Some(remaining(end)?)).map_err(io)?;
        match s.read(buf) {
            Ok(0) => return Err("eof".into()),
            Ok(n) => buf = &mut buf[n..],
            Err(e) if e.kind() == ErrorKind::Interrupted => continue,
            Err(e) => return Err(net_error(e)),
        }
    }
    Ok(())
}

fn read_frame(s: &mut TcpStream, end: Instant, limit: usize) -> Reply {
    let mut size = [0; 4];
    receive(s, end, &mut size)?;
    let len = u32::from_be_bytes(size) as usize;
    if len > limit {
        return Err("frame too large".into());
    }
    let mut body = vec![0; len];
    receive(s, end, &mut body)?;
    String::from_utf8(body).map_err(|_| "invalid UTF-8".into())
}

fn write_frame(s: &mut TcpStream, end: Instant, text: &str) -> Reply {
    let mut frame = Vec::with_capacity(4 + text.len());
    frame.extend_from_slice(&(text.len() as u32).to_be_bytes());
    frame.extend_from_slice(text.as_bytes());
    let mut rest = &frame[..];
    while !rest.is_empty() {
        s.set_write_timeout(Some(remaining(end)?)).map_err(io)?;
        match s.write(rest) {
            Ok(0) => return Err("closed".into()),
            Ok(n) => rest = &rest[n..],
            Err(e) if e.kind() == ErrorKind::Interrupted => continue,
            Err(e) => return Err(net_error(e)),
        }
    }
    Ok(text.len().to_string())
}

enum Endpoint {
    Listener(TcpListener),
    Stream(TcpStream),
}

impl Data {
    fn framed(&mut self, word: &str, a: &[&str]) -> Reply {
        match word {
            "tcp_close" => self
                .tcp
                .remove(a[0])
                .map(|_| String::new())
                .ok_or_else(|| "unknown endpoint".into()),
            "tcp_send" | "tcp_recv" => {
                let end = Instant::now() + timeout(a[2])?;
                let Some(Endpoint::Stream(s)) = self.tcp.get_mut(a[0]) else {
                    return Err("unknown stream".into());
                };
                let result = if word == "tcp_send" {
                    if a[1].len() > MAX_FRAME {
                        return Err("frame too large".into());
                    }
                    write_frame(s, end, a[1])
                } else {
                    let limit = a[1]
                        .parse::<usize>()
                        .ok()
                        .filter(|&n| n <= MAX_FRAME)
                        .ok_or("expected frame limit from 0 to 1048576")?;
                    read_frame(s, end, limit)
                };
                // A partial transfer cannot be retried at a known frame boundary.
                if result.is_err() {
                    self.tcp.remove(a[0]);
                }
                result
            }
            _ => {
                if self.tcp.contains_key(a[1]) {
                    return Err("endpoint already open".into());
                }
                if word == "tcp_listen" {
                    let addr = a[0].parse::<SocketAddr>().map_err(|_| "expected IP:port")?;
                    let listener = TcpListener::bind(addr).map_err(io)?;
                    listener.set_nonblocking(true).map_err(io)?;
                    let local = listener.local_addr().map_err(io)?;
                    self.tcp.insert(a[1].into(), Endpoint::Listener(listener));
                    return Ok(local.to_string());
                }
                let wait = timeout(a[2])?;
                let stream = if word == "tcp_connect" {
                    let addr = a[0].parse::<SocketAddr>().map_err(|_| "expected IP:port")?;
                    TcpStream::connect_timeout(&addr, wait).map_err(net_error)?
                } else {
                    let Some(Endpoint::Listener(l)) = self.tcp.get(a[0]) else {
                        return Err("unknown listener".into());
                    };
                    let end = Instant::now() + wait;
                    loop {
                        remaining(end)?;
                        match l.accept() {
                            Ok((s, _)) => break s,
                            Err(e) if e.kind() == ErrorKind::WouldBlock => {
                                std::thread::sleep(remaining(end)?.min(Duration::from_millis(1)));
                            }
                            Err(e) if e.kind() == ErrorKind::Interrupted => continue,
                            Err(e) => return Err(io(e)),
                        }
                    }
                };
                stream.set_nonblocking(false).map_err(io)?;
                stream.set_nodelay(true).map_err(io)?;
                let peer = stream.peer_addr().map_err(io)?;
                self.tcp.insert(a[1].into(), Endpoint::Stream(stream));
                Ok(peer.to_string())
            }
        }
    }
}

impl Data {
    pub fn call(&mut self, word: &str, a: &[&str]) -> Reply {
        match word {
            "to_hex" => Ok(hex(a[0].as_bytes())),
            "from_hex" => String::from_utf8(bytes(a[0])?).map_err(|_| "invalid UTF-8".into()),
            "tcp_listen" | "tcp_connect" | "tcp_accept" | "tcp_send" | "tcp_recv" | "tcp_close" => {
                self.framed(word, a)
            }
            "udp_bind" => {
                if self.sockets.contains_key(a[1]) {
                    return Err("socket already open".into());
                }
                let s = UdpSocket::bind(a[0]).map_err(io)?;
                let addr = s.local_addr().map_err(io)?.to_string();
                self.sockets.insert(a[1].to_owned(), s);
                Ok(addr)
            }
            "udp_close" => self
                .sockets
                .remove(a[0])
                .map(|_| String::new())
                .ok_or_else(|| "unknown socket".into()),
            "udp_send" | "udp_recv" => {
                let socket = self.sockets.get(a[0]).ok_or("unknown socket")?;
                if word == "udp_send" {
                    let data = bytes(a[2])?;
                    return socket
                        .send_to(&data, a[1])
                        .map(|n| n.to_string())
                        .map_err(io);
                }
                socket.set_read_timeout(Some(timeout(a[1])?)).map_err(io)?;
                // Read one whole datagram, including zero-length messages.
                let mut buf = vec![0; 65535];
                let (n, peer) = socket.recv_from(&mut buf).map_err(|e| match e.kind() {
                    std::io::ErrorKind::WouldBlock | std::io::ErrorKind::TimedOut => {
                        "timeout".to_string()
                    }
                    _ => io(e),
                })?;
                Ok(J::obj()
                    .with("peer", peer.to_string().into())
                    .with("len", n.into())
                    .with("hex", hex(&buf[..n]).into())
                    .dump())
            }
            "db_open" => {
                if self.stores.contains_key(a[1]) {
                    return Err("store already open".into());
                }
                let db = Store::open(a[0])?;
                self.stores.insert(a[1].into(), db);
                Ok(String::new())
            }
            "db_close" => self
                .stores
                .remove(a[0])
                .map(|_| String::new())
                .ok_or_else(|| "unknown store".into()),
            w if w.starts_with("db_") => self
                .stores
                .get_mut(a[0])
                .ok_or("unknown store")?
                .call(w, &a[1..]),
            _ => json(word, a),
        }
    }
}

fn pointer(p: &str) -> Result<Vec<String>, String> {
    if p.is_empty() {
        return Ok(Vec::new());
    }
    p.strip_prefix('/')
        .ok_or("invalid pointer")?
        .split('/')
        .map(|token| {
            let mut s = String::new();
            let mut chars = token.chars();
            while let Some(c) = chars.next() {
                s.push(if c == '~' {
                    match chars.next() {
                        Some('0') => '~',
                        Some('1') => '/',
                        _ => return Err("invalid pointer".into()),
                    }
                } else {
                    c
                });
            }
            Ok(s)
        })
        .collect()
}

fn index(key: &str) -> Result<usize, String> {
    if key.is_empty()
        || !key.bytes().all(|x| x.is_ascii_digit())
        || (key.starts_with('0') && key.len() > 1)
    {
        return Err("invalid index".into());
    }
    key.parse().map_err(|_| "missing".into())
}

fn at<'a>(mut j: &'a mut J, path: &[String]) -> Result<&'a mut J, String> {
    for k in path {
        j = match j {
            J::Arr(a) => a.get_mut(index(k)?),
            J::Obj(m) => m.iter_mut().find(|(key, _)| key == k).map(|(_, v)| v),
            _ => None,
        }
        .ok_or("missing")?;
    }
    Ok(j)
}

// Objects use the last value for a repeated key. Sort once for deterministic output.
fn normalize(j: &mut J) {
    match j {
        J::Obj(m) => {
            *m = std::mem::take(m)
                .into_iter()
                .collect::<BTreeMap<_, _>>()
                .into_iter()
                .collect();
            for (_, v) in m {
                normalize(v)
            }
        }
        J::Arr(a) => a.iter_mut().for_each(normalize),
        _ => {}
    }
}

fn parse(t: &str) -> Result<J, String> {
    let mut j = J::strict(t).map_err(|_| "invalid JSON")?;
    normalize(&mut j);
    Ok(j)
}

fn json(word: &str, a: &[&str]) -> Reply {
    if word == "json_quote" {
        return Ok(J::from(a[0]).dump());
    }
    let mut j = parse(a[0])?;
    let path = pointer(a[1])?;
    if word == "json_set" {
        let value = parse(a[2])?;
        if let Some((key, parent)) = path.split_last() {
            match at(&mut j, parent)? {
                J::Arr(v) if key == "-" => v.push(value),
                J::Arr(v) => *v.get_mut(index(key)?).ok_or("missing")? = value,
                obj @ J::Obj(_) => obj.set(key, value),
                _ => return Err("missing".into()),
            }
            normalize(&mut j);
            let text = j.dump();
            J::strict(&text).map_err(|_| "invalid JSON")?;
            return Ok(text);
        }
        return Ok(value.dump());
    }
    let v = at(&mut j, &path)?;
    match word {
        "json_get" => Ok(v.dump()),
        "json_text" => v
            .str()
            .map(str::to_owned)
            .ok_or_else(|| "expected string".into()),
        "json_keys" => match v {
            J::Obj(m) => Ok(J::Arr(m.iter().map(|(k, _)| J::from(k.clone())).collect()).dump()),
            _ => Err("expected object".into()),
        },
        "json_type" => Ok(match v {
            J::Str(_) => "string",
            J::Obj(_) => "object",
            J::Arr(_) => "array",
            J::Bool(_) => "boolean",
            J::Num(_) => "number",
            J::Null => "null",
        }
        .into()),
        _ => Err("unknown command".into()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn pair() -> (TcpStream, TcpStream) {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let sender = TcpStream::connect(listener.local_addr().unwrap()).unwrap();
        (sender, listener.accept().unwrap().0)
    }

    #[test]
    fn framed_errors_and_reuse() {
        let mut data = Data::default();
        let addr = data.call("tcp_listen", &["127.0.0.1:0", "srv"]).unwrap();
        assert_eq!(
            data.call("tcp_accept", &["srv", "rx", "5"]).unwrap_err(),
            "timeout"
        );
        assert!(data.call("tcp_connect", &[&addr, "tx", "0"]).is_err());
        data.call("tcp_connect", &[&addr, "tx", "500"]).unwrap();
        data.call("tcp_accept", &["srv", "rx", "500"]).unwrap();
        assert!(data.call("tcp_recv", &["rx", "1048577", "500"]).is_err());
        assert_eq!(
            data.call("tcp_recv", &["rx", "10", "10"]).unwrap_err(),
            "timeout"
        );
        assert!(!data.tcp.contains_key("rx"));
        assert!(data.tcp.contains_key("srv"));
    }

    #[test]
    fn incomplete_oversized_and_invalid_frames() {
        for (wire, error) in [
            (&b"\0\0"[..], "eof"),
            (b"\0\0\0\x02x", "eof"),
            (b"\0\0\0\x01\xff", "invalid UTF-8"),
            (b"\xff\xff\xff\xff", "frame too large"),
        ] {
            let (mut tx, mut rx) = pair();
            tx.write_all(wire).unwrap();
            drop(tx);
            assert_eq!(
                read_frame(&mut rx, Instant::now() + Duration::from_secs(1), 8).unwrap_err(),
                error
            );
        }
    }

    #[test]
    fn trickle_does_not_restart_the_deadline() {
        let (mut tx, mut rx) = pair();
        tx.write_all(&12u32.to_be_bytes()).unwrap();
        let writer = std::thread::spawn(move || {
            for _ in 0..12 {
                std::thread::sleep(Duration::from_millis(15));
                if tx.write_all(b"x").is_err() {
                    break;
                }
            }
        });
        let end = Instant::now() + Duration::from_millis(75);
        assert_eq!(read_frame(&mut rx, end, 12).unwrap_err(), "timeout");
        drop(rx);
        writer.join().unwrap();
    }
}
