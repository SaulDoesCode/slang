// Salvo owns HTTP. One bounded mailbox feeds an interpreter thread that shares
// parsed Slang scripts and gives each request its own set of bindings.
use s3_core::json::J;
use s3_core::rt::{Body, Code, Frame, Out, Program, Rt, Status, Val, MAIN_STACK, UNBOUND};
use salvo::conn::Acceptor;
use salvo::prelude::*;
use std::collections::HashSet;
use std::rc::Rc;
use std::sync::{Arc, Mutex};
use std::time::Duration;
use tokio::sync::{mpsc, oneshot, watch};
use tokio::time::timeout;

static PROGRAM: Program = Program::with_lib(s3_core::LIB);
const MAX_BODY: usize = 64 * 1024;
const MAX_REPLY: usize = 1024 * 1024;
const WAIT: Duration = Duration::from_secs(3);
type Reply = Result<(StatusCode, String), String>;

struct Job {
    route: usize,
    request: String,
    json: bool,
    reply: oneshot::Sender<Reply>,
}

struct Endpoint {
    route: usize,
    jobs: mpsc::Sender<Job>,
    mime: &'static str,
}

fn request_json(req: &Request, body: &str) -> String {
    let mut params = J::obj();
    for (k, v) in req.params().iter() {
        params.set(k, v.as_str().into());
    }
    let query = J::Obj(
        req.queries()
            .iter_all()
            .map(|(k, vs)| {
                (
                    k.clone(),
                    J::Arr(vs.iter().map(|v| v.as_str().into()).collect()),
                )
            })
            .collect(),
    );
    J::obj()
        .with("method", req.method().as_str().into())
        .with("path", req.uri().path().into())
        .with("params", params)
        .with("query", query)
        .with("body", body.into())
        .dump()
}

impl Endpoint {
    async fn dispatch(&self, req: &mut Request) -> Result<(StatusCode, String), StatusCode> {
        let bytes = timeout(WAIT, req.payload_with_max_size(MAX_BODY))
            .await
            .map_err(|_| StatusCode::REQUEST_TIMEOUT)?
            .map_err(|_| StatusCode::PAYLOAD_TOO_LARGE)?;
        let body = std::str::from_utf8(bytes)
            .map_err(|_| StatusCode::BAD_REQUEST)?
            .to_owned();
        let (reply, answer) = oneshot::channel();
        self.jobs
            .try_send(Job {
                route: self.route,
                request: request_json(req, &body),
                json: self.mime == "application/json",
                reply,
            })
            .map_err(|_| StatusCode::SERVICE_UNAVAILABLE)?;
        let (status, text) = timeout(WAIT, answer)
            .await
            .map_err(|_| StatusCode::GATEWAY_TIMEOUT)?
            .map_err(|_| StatusCode::SERVICE_UNAVAILABLE)?
            .map_err(|e| {
                eprintln!("Slang handler {} failed: {e}", self.route);
                StatusCode::INTERNAL_SERVER_ERROR
            })?;
        Ok((status, text))
    }
}

#[async_trait]
impl Handler for Endpoint {
    async fn handle(&self, req: &mut Request, _: &mut Depot, res: &mut Response, _: &mut FlowCtrl) {
        match self.dispatch(req).await {
            Ok((status, text)) => {
                res.status_code(status);
                res.add_header("content-type", self.mime, true).unwrap();
                res.add_header("x-content-type-options", "nosniff", true)
                    .unwrap();
                res.render(text);
            }
            Err(status) => {
                res.status_code(status);
            }
        }
    }
}

// This route explicitly publishes the whole state. Each subscriber holds
// one watch cursor. A slow reader skips intermediate snapshots.
struct Feed(watch::Receiver<String>);

#[async_trait]
impl Handler for Feed {
    async fn handle(&self, _: &mut Request, _: &mut Depot, res: &mut Response, _: &mut FlowCtrl) {
        res.add_header("content-type", "text/event-stream", true)
            .unwrap();
        res.add_header("cache-control", "no-store", true).unwrap();
        let mut body = res.channel();
        let mut updates = self.0.clone();
        tokio::spawn(async move {
            let mut changed = true;
            loop {
                let frame = if changed {
                    format!("data: {}\n\n", *updates.borrow_and_update())
                } else {
                    ": keepalive\n\n".to_string()
                };
                if !matches!(timeout(WAIT, body.send_data(frame)).await, Ok(Ok(()))) {
                    break;
                }
                changed = match timeout(Duration::from_secs(15), updates.changed()).await {
                    Ok(Ok(())) => true,
                    Ok(Err(_)) => break,
                    Err(_) => false,
                };
            }
        });
    }
}

fn execute(rt: &mut Rt, code: Rc<Code>, cancelled: impl Fn() -> bool) -> Result<(), String> {
    rt.fs.push(Frame {
        body: Body::Ops(code),
        pc: 0,
        bound: UNBOUND,
    });
    for _ in 0..100 {
        if cancelled() {
            return Err("request cancelled".into());
        }
        if let Out::Limited(buf, limit) = &rt.out {
            if buf.lock().unwrap().len() > *limit {
                return Err("output too large".into());
            }
        }
        match rt.run(1000) {
            Status::Done => return Ok(()),
            Status::Error(e) => return Err(e),
            Status::Ran => continue,
            _ => return Err("script stopped without completing".into()),
        }
    }
    Err("instruction budget exhausted".into())
}

fn output(buf: &Mutex<Vec<u8>>) -> Result<String, String> {
    let bytes = std::mem::take(&mut *buf.lock().unwrap());
    if bytes.len() > MAX_REPLY {
        return Err("output too large".into());
    }
    String::from_utf8(bytes).map_err(|_| "invalid UTF-8 output".into())
}

fn snapshot(raw: &str) -> Result<String, String> {
    if raw.len() > MAX_BODY {
        return Err("appState exceeds 64 KiB".into());
    }
    let value = J::strict(raw).map_err(|_| "invalid appState JSON")?.dump();
    if value.len() > MAX_BODY {
        return Err("appState exceeds 64 KiB".into());
    }
    Ok(value)
}

fn invoke(
    app: &Rt,
    code: Rc<Code>,
    job: &mut Job,
    state: Option<&watch::Sender<String>>,
) -> Result<((StatusCode, String), Option<String>), String> {
    let buf = Arc::new(Mutex::new(Vec::new()));
    let mut rt = app.fork_bindings(Out::Limited(buf.clone(), MAX_REPLY));
    rt.stdin = false;
    let key = rt.it.sym("appState");
    if let Some(state) = state {
        rt.mset(key, Val::of(state.borrow().clone()));
    }
    rt.set_argv(vec![std::mem::take(&mut job.request)]);
    execute(&mut rt, code, || job.reply.is_closed())?;
    let next = rt.take_mem(key);
    let key = rt.it.sym("replyStatus");
    let status = match rt.take_mem(key) {
        None => StatusCode::OK,
        Some(s) => StatusCode::from_bytes(s.as_bytes())
            .ok()
            .filter(|n| (200..600).contains(&n.as_u16()))
            .ok_or("invalid replyStatus")?,
    };
    let text = output(&buf)?;
    if job.json && J::strict(&text).is_err() {
        return Err("invalid JSON response".into());
    }
    let update = match (state, next) {
        (Some(current), Some(raw)) if status.is_success() && raw != *current.borrow() => {
            let value = snapshot(&raw)?;
            (value != *current.borrow()).then_some(value)
        }
        (None, Some(_)) => return Err("initialize appState at startup".into()),
        _ => None,
    };
    Ok(((status, text), update))
}

// Only startup output supplies the handler names. Request bytes enter via argv.
fn routes(
    app: &mut Rt,
    declarations: &str,
    jobs: mpsc::Sender<Job>,
    state: Option<&watch::Sender<String>>,
) -> Result<(Router, Vec<Rc<Code>>), String> {
    let mut router = Router::new();
    let mut seen = HashSet::new();
    let mut scripts = Vec::new();
    for line in declarations
        .lines()
        .map(str::trim)
        .filter(|s| !s.is_empty())
    {
        let parts: Vec<_> = line.split_whitespace().collect();
        let [method, path, format, names @ ..] = parts.as_slice() else {
            return Err(format!("invalid route: {line}"));
        };
        if !path.starts_with('/') || !seen.insert((*method, *path)) {
            return Err(format!("invalid or duplicate route: {line}"));
        }
        if *format == "events" && *method == "GET" && names.is_empty() {
            let rx = state
                .ok_or("events requires appState at startup")?
                .subscribe();
            router = router.push(Router::try_with_path(*path)?.get(Feed(rx)));
            continue;
        }
        if names.is_empty() {
            return Err(format!("missing handler: {line}"));
        }
        let mut code = String::new();
        for name in names {
            let sym = app.it.sym(name);
            if !name.bytes().all(|c| c.is_ascii_alphanumeric() || c == b'_')
                || app.script_text(sym).is_none()
            {
                return Err(format!("unknown handler: {name}"));
            }
            code.push_str(name);
            code.push_str(".. ");
        }
        let mime = match *format {
            "text" => "text/plain; charset=utf-8",
            "html" => "text/html; charset=utf-8",
            "json" => "application/json",
            _ => return Err(format!("unknown response type: {format}")),
        };
        let endpoint = Endpoint {
            route: scripts.len(),
            jobs: jobs.clone(),
            mime,
        };
        let route = Router::try_with_path(*path)?;
        router = router.push(match *method {
            "GET" => route.get(endpoint),
            "POST" => route.post(endpoint),
            "PUT" => route.put(endpoint),
            "PATCH" => route.patch(endpoint),
            "DELETE" => route.delete(endpoint),
            _ => return Err(format!("unknown method: {method}")),
        });
        scripts.push(app.code_of(&code)?);
    }
    if scripts.is_empty() {
        return Err("no routes declared".into());
    }
    Ok((router, scripts))
}

fn start(source: String) -> Result<Router, String> {
    let (ready, init) = std::sync::mpsc::sync_channel(1);
    std::thread::Builder::new()
        .name("slang-http".into())
        .stack_size(MAIN_STACK)
        .spawn(move || {
            let buf = Arc::new(Mutex::new(Vec::new()));
            let mut app = Rt::with_out(&PROGRAM, Out::Limited(buf.clone(), MAX_REPLY));
            app.stdin = false;
            let (jobs, mut inbox) = mpsc::channel(64);
            let mut state = None;
            let loaded = app
                .code_of(&source)
                .and_then(|code| execute(&mut app, code, || false))
                .and_then(|_| output(&buf))
                .and_then(|table| {
                    let key = app.it.sym("appState");
                    if let Some(raw) = app.take_mem(key) {
                        state = Some(watch::channel(snapshot(&raw)?).0);
                    }
                    routes(&mut app, &table, jobs, state.as_ref())
                });
            match loaded {
                Err(e) => {
                    let _ = ready.send(Err(e));
                }
                Ok((router, scripts)) => {
                    if ready.send(Ok(router)).is_err() {
                        return;
                    }
                    while let Some(mut job) = inbox.blocking_recv() {
                        if job.reply.is_closed() {
                            continue;
                        }
                        match invoke(&app, scripts[job.route].clone(), &mut job, state.as_ref()) {
                            Ok((response, update)) => {
                                // Commit before taking the next job, only if the HTTP task
                                // still accepts the validated reply.
                                if job.reply.send(Ok(response)).is_ok() {
                                    if let (Some(state), Some(value)) = (&state, update) {
                                        state.send_replace(value);
                                    }
                                }
                            }
                            Err(e) => {
                                let _ = job.reply.send(Err(e));
                            }
                        }
                    }
                }
            }
        })
        .map_err(|e| e.to_string())?;
    init.recv_timeout(WAIT)
        .map_err(|e| format!("app startup failed: {e}"))?
}

#[tokio::main]
async fn main() -> Result<(), String> {
    let mut args = std::env::args().skip(1);
    let usage = "usage: s3-web APP.s [PORT]";
    let file = args.next().ok_or(usage)?;
    if file == "--help" || file == "-h" {
        println!("{usage}");
        return Ok(());
    }
    let port = args
        .next()
        .unwrap_or_else(|| "8080".into())
        .parse::<u16>()
        .map_err(|_| usage)?;
    if args.next().is_some() {
        return Err(usage.into());
    }
    let router = start(std::fs::read_to_string(&file).map_err(|e| format!("{file}: {e}"))?)?;
    let acceptor = TcpListener::new(format!("127.0.0.1:{port}"))
        .try_bind()
        .await
        .map_err(|e| e.to_string())?;
    let bound = acceptor.holdings()[0]
        .local_addr
        .port()
        .ok_or("no local port")?;
    println!("http://127.0.0.1:{bound}");
    Server::new(acceptor).serve(router).await;
    Ok(())
}
