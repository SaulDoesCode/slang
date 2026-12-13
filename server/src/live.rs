// Live pictures: a program run with a frame socket (S_FRAMES), its frames kept as one canvas
// with the version each row last changed at, and a WebSocket that sends a viewer the rows it
// has not seen, as fast as the viewer takes them, with the program's output and its end.
use crate::room::{dirs, make, s3_exe};
use s3_core::json::J;
use salvo::prelude::*;
use salvo::websocket::{Message, WebSocketUpgrade};
use std::collections::HashMap;
use std::io::{Read, Write};
use std::os::unix::net::{UnixListener, UnixStream};
use std::path::PathBuf;
use std::process::{Child, Command, Stdio};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Mutex, OnceLock};
use std::time::{Duration, Instant};

pub const CMDS: &[&str] = &["live", "livestop"];

#[derive(Default)]
pub struct Frame {
    pub w: usize,
    pub h: usize,
    pub px: Vec<u8>,
    pub ver: u64,
    pub rows: Vec<u64>,
    pub frames: u64,
    pub work_ms: f32,
    pub out: String,
    pub outver: u64,
    pub end: Option<J>,
}

pub struct Session {
    pub state: Mutex<Frame>,
    pub tx: tokio::sync::watch::Sender<u64>,
    pub input: Mutex<Option<UnixStream>>,
    pub child: Mutex<Option<Child>>,
    pub sock: PathBuf,
}

impl Session {
    fn bump(&self) {
        self.tx.send_modify(|v| *v += 1);
    }
    fn say(&self, line: &str) {
        if let Some(s) = self.input.lock().unwrap().as_mut() {
            let _ = s.write_all(line.as_bytes());
            let _ = s.write_all(b"\n");
        }
    }
    fn stop(&self) {
        self.say("stop");
        if let Some(mut c) = self.child.lock().unwrap().take() {
            std::thread::sleep(Duration::from_millis(30));
            let _ = c.kill();
            let _ = c.wait();
        }
        let _ = std::fs::remove_file(&self.sock);
    }
}

static SESSIONS: OnceLock<Mutex<HashMap<u64, Arc<Session>>>> = OnceLock::new();
static NEXT: AtomicU64 = AtomicU64::new(1);

fn sessions() -> &'static Mutex<HashMap<u64, Arc<Session>>> {
    SESSIONS.get_or_init(|| Mutex::new(HashMap::new()))
}

fn err(m: impl Into<String>) -> J {
    J::obj().with("error", J::Str(m.into()))
}

pub fn handle(cmd: &str, req: &J) -> J {
    match cmd {
        "live" => start(req).unwrap_or_else(|e| e),
        "livestop" => {
            let id = req.get("id").f(0.0) as u64;
            if let Some(s) = sessions().lock().unwrap().remove(&id) {
                s.stop();
            }
            J::obj()
        }
        _ => err("unknown live command"),
    }
}

/// Builds the program the way asked (run: the machine, s3 run; machine: s3 build; native:
/// s3 native) and starts it with a frame socket.
fn start(req: &J) -> Result<J, J> {
    let rel = req.get("path").s("");
    let text = req.get("text").s("");
    let way = req.get("way").s("native");
    let (dir, cache) = dirs(&rel)?;
    let id = NEXT.fetch_add(1, Ordering::SeqCst);
    let t = Instant::now();
    let (mut cmd, how, built_ms) = if way == "run" {
        let src = cache.join(format!("live-{}.s", id));
        std::fs::write(&src, &text).map_err(|e| err(e.to_string()))?;
        let mut c = Command::new(s3_exe()?);
        c.arg("run").arg(&src);
        (c, "s3 run".to_string(), 0.0)
    } else {
        let m = make(req)?;
        let how = if m.fresh { format!("{} · built in {:.1} s", m.how, m.built_ms / 1000.0) } else { format!("{} · built before", m.how) };
        (Command::new(&m.bin), how, m.built_ms)
    };
    let sock = cache.join(format!("live-{}.sock", id));
    let _ = std::fs::remove_file(&sock);
    let listener = UnixListener::bind(&sock).map_err(|e| err(format!("{}: {}", sock.display(), e)))?;
    let args: Vec<String> = req.get("args").arr().iter().map(|a| a.s("")).collect();
    let input = req.get("stdin").s("");
    let mut child = cmd
        .args(&args)
        .current_dir(&dir)
        .env("S_FRAMES", &sock)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .map_err(|e| err(e.to_string()))?;
    if let Some(mut si) = child.stdin.take() {
        std::thread::spawn(move || {
            let _ = si.write_all(input.as_bytes());
        });
    }
    let so = child.stdout.take();
    let se = child.stderr.take();
    let (tx, _) = tokio::sync::watch::channel(0u64);
    let s = Arc::new(Session { state: Mutex::new(Frame::default()), tx, input: Mutex::new(None), child: Mutex::new(Some(child)), sock: sock.clone() });
    // the program's output, as it comes
    for (pipe, is_err) in [(so.map(|p| Box::new(p) as Box<dyn Read + Send>), false), (se.map(|p| Box::new(p) as Box<dyn Read + Send>), true)] {
        let Some(mut pipe) = pipe else { continue };
        let s2 = s.clone();
        std::thread::spawn(move || {
            let mut b = [0u8; 8192];
            let mut errt = String::new();
            loop {
                match pipe.read(&mut b) {
                    Ok(0) | Err(_) => break,
                    Ok(n) => {
                        let t = String::from_utf8_lossy(&b[..n]).into_owned();
                        if is_err {
                            errt.push_str(&t);
                        } else {
                            let mut f = s2.state.lock().unwrap();
                            f.out.push_str(&t);
                            f.outver += 1;
                            drop(f);
                            s2.bump();
                        }
                    }
                }
            }
            if is_err && !errt.is_empty() {
                let mut f = s2.state.lock().unwrap();
                for l in errt.lines() {
                    if let Some(m) = l.strip_prefix("s: ") {
                        f.end = Some(J::obj().with("error", m.to_string().into()));
                    } else if !l.starts_with("s-fork") && !l.trim().is_empty() {
                        f.out.push_str(l);
                        f.out.push('\n');
                        f.outver += 1;
                    }
                }
                drop(f);
                s2.bump();
            }
        });
    }
    // frames: accepted once, then read until the program closes the socket
    let s3 = s.clone();
    std::thread::spawn(move || {
        let _ = listener.set_nonblocking(true);
        let deadline = Instant::now() + Duration::from_secs(600);
        let conn = loop {
            match listener.accept() {
                Ok((c, _)) => break Some(c),
                Err(_) => {
                    let done = s3.child.lock().unwrap().as_mut().map_or(true, |c| matches!(c.try_wait(), Ok(Some(_))));
                    if done || Instant::now() > deadline {
                        break None;
                    }
                    std::thread::sleep(Duration::from_millis(5));
                }
            }
        };
        if let Some(mut c) = conn {
            let _ = c.set_nonblocking(false);
            *s3.input.lock().unwrap() = c.try_clone().ok();
            let mut len = [0u8; 4];
            let mut m = Vec::new();
            while c.read_exact(&mut len).is_ok() {
                let n = u32::from_le_bytes(len) as usize;
                m.resize(n, 0);
                if c.read_exact(&mut m).is_err() || n < 20 {
                    break;
                }
                let u = |i: usize| u32::from_le_bytes([m[i], m[i + 1], m[i + 2], m[i + 3]]) as usize;
                let (w, h, y0, k) = (u(0), u(4), u(8), u(12));
                let work = f32::from_le_bytes([m[16], m[17], m[18], m[19]]);
                let mut f = s3.state.lock().unwrap();
                f.ver += 1;
                let ver = f.ver;
                if f.w != w || f.h != h {
                    f.w = w;
                    f.h = h;
                    f.px = vec![0; w * h * 3];
                    f.rows = vec![ver; h];
                }
                let st = w * 3;
                if y0 + k <= h && m.len() >= 20 + k * st {
                    f.px[y0 * st..(y0 + k) * st].copy_from_slice(&m[20..20 + k * st]);
                    for r in &mut f.rows[y0..y0 + k] {
                        *r = ver;
                    }
                }
                f.frames += 1;
                f.work_ms = work;
                drop(f);
                s3.bump();
            }
        }
        // the end: the exit code, once the program is gone
        let code = loop {
            let mut ch = s3.child.lock().unwrap();
            match ch.as_mut() {
                None => break None,
                Some(c) => match c.try_wait() {
                    Ok(Some(st)) => break st.code(),
                    Ok(None) => {}
                    Err(_) => break None,
                },
            }
            drop(ch);
            std::thread::sleep(Duration::from_millis(10));
        };
        std::thread::sleep(Duration::from_millis(50));
        let mut f = s3.state.lock().unwrap();
        let mut e = f.end.take().unwrap_or_else(J::obj);
        e.set("exit", code.map(|c| J::Num(c as f64)).unwrap_or(J::Null));
        f.end = Some(e);
        drop(f);
        s3.bump();
        let _ = std::fs::remove_file(&s3.sock);
    });
    sessions().lock().unwrap().insert(id, s);
    Ok(J::obj().with("id", J::Num(id as f64)).with("how", how.into()).with("build_ms", J::Num(built_ms)).with("ms", J::Num(t.elapsed().as_secs_f64() * 1000.0)))
}

/// The rows a viewer has not seen, as one message: w h y0 n (u32), the program's ms between
/// its last two frames (f32), its frame count (u32), 1 when the rows are deflated, the rows.
fn frame_msg(f: &Frame, seen: u64, z: bool) -> Option<Vec<u8>> {
    if f.w == 0 || f.ver <= seen {
        return None;
    }
    let y0 = f.rows.iter().position(|&v| v > seen)?;
    let y1 = f.rows.iter().rposition(|&v| v > seen)? + 1;
    let rows = &f.px[y0 * f.w * 3..y1 * f.w * 3];
    let mut m = Vec::with_capacity(25 + rows.len());
    for x in [f.w as u32, f.h as u32, y0 as u32, (y1 - y0) as u32] {
        m.extend_from_slice(&x.to_le_bytes());
    }
    m.extend_from_slice(&f.work_ms.to_le_bytes());
    m.extend_from_slice(&(f.frames as u32).to_le_bytes());
    if z {
        m.push(1);
        let mut e = flate2::write::ZlibEncoder::new(m, flate2::Compression::fast());
        let _ = e.write_all(rows);
        e.finish().ok()
    } else {
        m.push(0);
        m.extend_from_slice(rows);
        Some(m)
    }
}

#[handler]
pub async fn live_ws(req: &mut Request, res: &mut Response) -> Result<(), StatusError> {
    let id: u64 = req.query::<u64>("id").unwrap_or(0);
    let z = req.query::<u8>("z").unwrap_or(0) == 1;
    let Some(s) = sessions().lock().unwrap().get(&id).cloned() else {
        return Err(StatusError::not_found());
    };
    WebSocketUpgrade::new()
        .max_message_size(1 << 20)
        .upgrade(req, res, move |mut ws| async move {
            let mut rx = s.tx.subscribe();
            let (mut seen, mut outseen, mut ended) = (0u64, 0usize, false);
            loop {
                // what changed since the last message, sent in one go
                let (frame, out, end) = {
                    let f = s.state.lock().unwrap();
                    let out = if f.out.len() > outseen { Some(f.out[outseen..].to_string()) } else { None };
                    outseen = f.out.len();
                    let fm = frame_msg(&f, seen, z);
                    seen = f.ver;
                    (fm, out, if ended { None } else { f.end.clone() })
                };
                if let Some(t) = out {
                    if ws.send(Message::text(J::obj().with("out", t.into()).dump())).await.is_err() {
                        break;
                    }
                }
                if let Some(m) = frame {
                    if ws.send(Message::binary(m)).await.is_err() {
                        break;
                    }
                }
                if let Some(e) = end {
                    ended = true;
                    let _ = ws.send(Message::text(J::obj().with("end", e).dump())).await;
                }
                tokio::select! {
                    r = rx.changed() => { if r.is_err() { break } }
                    m = ws.recv() => match m {
                        Some(Ok(m)) if m.is_text() => {
                            if let Ok(t) = m.as_str() {
                                s.say(t);
                            }
                        }
                        Some(Ok(m)) if m.is_close() => break,
                        Some(Ok(_)) => {}
                        _ => break,
                    },
                }
            }
            // the viewer left: the program stops
            if let Some(s) = sessions().lock().unwrap().remove(&id) {
                s.stop();
            }
        })
        .await
}
