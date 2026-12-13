// Commands shared by the machine, a standalone build and generated native Rust.
use crate::flat::Store;
use crate::json::J;
use std::collections::{BTreeMap, HashMap};
use std::net::UdpSocket;
use std::time::Duration;

type Reply = Result<String, String>;

#[derive(Default)]
pub struct Data {
    sockets: HashMap<String, UdpSocket>,
    stores: HashMap<String, Store>,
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

impl Data {
    pub fn call(&mut self, word: &str, a: &[&str]) -> Reply {
        match word {
            "to_hex" => Ok(hex(a[0].as_bytes())),
            "from_hex" => String::from_utf8(bytes(a[0])?).map_err(|_| "invalid UTF-8".into()),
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
                let ms = a[1]
                    .parse::<u32>()
                    .ok()
                    .filter(|n| *n > 0)
                    .ok_or("expected positive timeout in ms")?;
                socket
                    .set_read_timeout(Some(Duration::from_millis(ms as u64)))
                    .map_err(io)?;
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
