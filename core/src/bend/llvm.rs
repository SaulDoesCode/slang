//! Encode pure IR after native type and liveness analysis. Three embedded s
//! stages resolve blocks, select SSA instructions and write LLVM. Streams
//! contain only compiler-generated names and operands.
use super::ir::*;
use crate::rt::{Out, Program, Rt, Status};
use std::collections::{HashMap, VecDeque};
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex};

/// One emitted site after liveness, specialization and fusion. Offsets
/// count Unicode scalar values in the main source, like the fork tracer.
pub struct MapSite {
    pub function: usize,
    pub at: Option<u32>,
    pub backend: &'static str,
    pub fallback: Option<String>,
}

#[derive(Default)]
pub struct Kernels {
    pub sites: Vec<MapSite>,
    pub fusions: usize,
    pub uses_data: bool,
    pub auto_rebuild: bool,
    pub ir: String,
    pub count: usize,
    pub skipped: Vec<String>,
    pub(super) lane_js: bool,
    pub(super) wgsl: bool,
    pub(super) pixel_js: Option<String>,
    pub(super) stages: Option<PathBuf>,
    pub(super) error: Option<String>,
}

type Lower<T> = Result<T, &'static str>;

/// Encode each reachable function once. Only blocks.s follows calls, resolves
/// variables and joins branch results. Addresses exclude the length header.
#[derive(Default)]
struct Tape {
    rows: VecDeque<String>,
    calls: Vec<(usize, usize)>,
}

impl Tape {
    fn put(&mut self, row: String) -> Lower<()> {
        if self.rows.len() >= 16384 {
            return Err("tape limit");
        }
        self.rows.push_back(row);
        Ok(())
    }

    fn expr(&mut self, ex: &Ex) -> Lower<()> {
        match ex {
            Ex::Num(x) => self.put(format!("Leaf F 0x{:016X}", x.to_bits())),
            Ex::Bool(b) => self.put(format!("Leaf B {b}")),
            Ex::Var(v) => self.put(format!("Read {v}")),
            Ex::App(p, args) => {
                for arg in args {
                    self.expr(arg)?;
                }
                self.put(format!("Apply {p:?} {}", args.len()))
            }
            _ => Err("text or list"),
        }
    }

    fn bind(&mut self, vars: &[(u32, Ty)]) -> Lower<()> {
        for (v, _) in vars.iter().rev() {
            self.put(format!("Bind {v}"))?;
        }
        Ok(())
    }

    fn encode(
        &mut self,
        b: &Block,
        arity: usize,
        funs: &[Option<&Fun>],
        depth: usize,
    ) -> Lower<()> {
        if depth > 32 {
            return Err("nesting limit");
        }
        for stmt in &b.stmts {
            match stmt {
                Stmt::Let(v, _, ex) => {
                    self.expr(ex)?;
                    self.put(format!("Bind {v}"))?;
                }
                Stmt::Call { f, args, outs } => {
                    let fun = funs[*f].ok_or("missing callee")?;
                    if fun.params.len() != args.len() || fun.outs.len() != outs.len() {
                        return Err("call arity");
                    }
                    for arg in args {
                        self.expr(arg)?;
                    }
                    self.calls.push((self.rows.len(), *f));
                    self.put(String::new())?;
                    self.bind(outs)?;
                }
                Stmt::Branch { c, t, e, outs } => {
                    self.expr(c)?;
                    self.put("Then".into())?;
                    self.encode(t, outs.len(), funs, depth + 1)?;
                    self.put("Else".into())?;
                    self.encode(e, outs.len(), funs, depth + 1)?;
                    self.put(format!("Merge {}", outs.len()))?;
                    self.bind(outs)?;
                }
                _ => return Err("effect or nested fork"),
            }
        }
        let End::Yield(xs) = &b.end else {
            return Err("nonlocal exit");
        };
        if xs.len() != arity {
            return Err("output arity");
        }
        for x in xs {
            self.expr(x)?;
        }
        Ok(())
    }

    fn build(
        fun: &Fun,
        funs: &[Option<&Fun>],
        captures: &[u32],
        output: usize,
    ) -> Lower<VecDeque<String>> {
        let mut tape = Self::default();
        tape.put("Leaf F %v0".into())?;
        tape.put(format!(
            "Bind {}",
            fun.params.last().ok_or("missing input")?.0
        ))?;
        for (i, v) in captures.iter().enumerate() {
            tape.put(format!("Leaf F %a{i}"))?;
            tape.put(format!("Bind {v}"))?;
        }
        tape.encode(&fun.body, fun.outs.len(), funs, 0)?;
        tape.put(format!("Done {output}"))?;
        let mut addresses = HashMap::new();
        while let Some((site, f)) = tape.calls.pop() {
            let addr = match addresses.get(&f) {
                Some(&addr) => addr,
                None => {
                    let addr = tape.rows.len();
                    addresses.insert(f, addr);
                    let callee = funs[f].ok_or("missing callee")?;
                    tape.bind(&callee.params)?;
                    tape.encode(&callee.body, callee.outs.len(), funs, 0)?;
                    tape.put("Return".into())?;
                    addr
                }
            };
            tape.rows[site] = format!("Call {addr}");
        }
        tape.rows.push_front(tape.rows.len().to_string());
        Ok(tape.rows)
    }
}

pub(super) enum Failure {
    // A deliberate rejection keeps the existing Rust path for this map.
    Unsupported(String),
    Compiler(String),
}

/// Stage names are also the executable names in a compiled stage directory.
#[derive(Clone, Copy)]
pub struct Stage {
    pub name: &'static str,
    pub source: &'static str,
}
const SCAN: Stage = Stage {
    name: "scan",
    source: concat!(
        include_str!("../../../tools/core-prelude.s"),
        include_str!("spans.s"),
        include_str!("scan-output.s"),
    ),
};
const BLOCKS: Stage = Stage {
    name: "blocks",
    source: include_str!("blocks.s"),
};
const LOWER: Stage = Stage {
    name: "lower",
    source: include_str!("lower.s"),
};
const WRITER: Stage = Stage {
    name: "writer",
    source: include_str!("llvm.s"),
};
pub const WALK: Stage = Stage {
    name: "walk",
    source: concat!(include_str!("walk-order.s"), "1 orderEmbedded#\n", include_str!("walk.s")),
};
pub const ELF: Stage = Stage { name: "elf", source: include_str!("elf.s") };
pub const STAGES: [Stage; 4] = [SCAN, BLOCKS, LOWER, WRITER];

fn compiled_stage(dir: &Path, stage: Stage, input: VecDeque<String>) -> Result<String, Failure> {
    use std::io::Write;
    use std::process::{Command, Stdio};
    let exe = dir.join(format!("{}{}", stage.name, std::env::consts::EXE_SUFFIX));
    let problem = |e: std::io::Error| Failure::Compiler(format!("{}: {e}", exe.display()));
    let mut child = Command::new(&exe)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .map_err(problem)?;
    let mut pipe = child.stdin.take().unwrap();
    // A stage can produce more than a pipeful of output before reading
    // all its input. Drain both output streams while sending the rows.
    let (sent, output) = std::thread::scope(|scope| {
        let feeder = scope.spawn(move || -> std::io::Result<()> {
            let mut buf = std::io::BufWriter::new(&mut pipe);
            for row in input {
                writeln!(buf, "{row}")?;
            }
            buf.flush()
        });
        let result = child.wait_with_output();
        (feeder.join().unwrap(), result)
    });
    let output = output.map_err(problem)?;
    let text = String::from_utf8(output.stdout)
        .map_err(|_| Failure::Compiler(format!("{} emitted invalid UTF-8", stage.name)))?;
    if output.status.success() {
        sent.map_err(problem)?;
        return Ok(text);
    }
    let reason = text.lines().last().unwrap_or("").trim();
    if output.status.code() == Some(2)
        && output.stderr.is_empty()
        && !reason.is_empty()
        && stage.name != "writer"
    {
        return Err(Failure::Unsupported(reason.to_owned()));
    }
    Err(Failure::Compiler(format!(
        "{} failed ({}): {}",
        exe.display(),
        output.status,
        String::from_utf8_lossy(&output.stderr).trim()
    )))
}

pub(super) fn run_stage(dir: Option<&Path>, stage: Stage, input: VecDeque<String>) -> Result<String, Failure> {
    if let Some(dir) = dir {
        return compiled_stage(dir, stage, input);
    }
    static PROGRAM: Program = Program::with_lib(&[]);
    let buf = Arc::new(Mutex::new(Vec::new()));
    let mut rt = Rt::with_out(&PROGRAM, Out::Buf(buf.clone()));
    rt.input = Some(input);
    let status = rt.run_text(stage.source);
    rt.flush();
    let text = String::from_utf8_lossy(&buf.lock().unwrap()).into_owned();
    match status {
        Status::Done => Ok(text),
        Status::Exit(2) => Err(Failure::Unsupported(
            text.lines()
                .last()
                .unwrap_or("unsupported expression")
                .trim()
                .into(),
        )),
        Status::Error(e) => Err(Failure::Compiler(e)),
        _ => Err(Failure::Compiler("s compiler stage stopped early".into())),
    }
}

/// The compiled scanner sees Unicode scalar numbers, never executable source.
/// Bead syntax still uses the existing parser, including its mark lookahead.
pub(super) fn scan_plain(
    dir: &Path,
    src: &str,
    it: &mut crate::rt::Interner,
    entry: bool,
) -> Result<crate::rt::Code, Failure> {
    use std::fmt::Write;
    let mut line = String::new();
    for c in src.chars() {
        write!(line, "{} ", c as u32).unwrap();
    }
    let output = run_stage(Some(dir), SCAN, VecDeque::from([line])).map_err(|e| match e {
        Failure::Compiler(e) => Failure::Compiler(e),
        Failure::Unsupported(reason) => Failure::Unsupported(format!(
            "parse: {}",
            match reason.as_str() {
                "unclosed brace" => "unclosed {",
                "unclosed angle" => "unclosed ⟨",
                "unclosed quote" => "unclosed '",
                _ => &reason,
            }
        )),
    })?;
    crate::rt::parse_scanned(src, it, &output, entry).map_err(|e| {
        match e.as_str() {
            "invalid scan index" | "invalid scan span" | "invalid brace span" | "truncated scan" => Failure::Compiler(e),
            _ => Failure::Unsupported(format!("parse: {e}")),
        }
    })
}

fn lower_graph(dir: Option<&Path>, tape: VecDeque<String>) -> Result<VecDeque<String>, Failure> {
    let graph = run_stage(dir, BLOCKS, tape)?;
    let mut nodes: VecDeque<_> = graph
        .lines()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(str::to_owned)
        .collect();
    let root = nodes
        .pop_back()
        .and_then(|s| s.parse::<usize>().ok())
        .filter(|&i| i < nodes.len())
        .ok_or_else(|| Failure::Compiler("invalid block result".into()))?;
    nodes.push_front(format!("{} {root}", nodes.len()));
    let output = run_stage(dir, LOWER, nodes)?;
    let rows: VecDeque<_> = output
        .lines()
        .map(str::trim)
        .filter(|line| !line.is_empty())
        .map(str::to_owned)
        .collect();
    if rows.is_empty() {
        return Err(Failure::Compiler(
            "numeric lowerer omitted the result".into(),
        ));
    }
    Ok(rows)
}

impl Kernels {
    pub(super) fn lower(
        &mut self,
        funs: &[Option<&Fun>],
        f: usize,
        output: usize,
        captures: &[u32],
    ) -> Option<String> {
        let fun = funs[f]?;
        let name = format!("s3_map_{}", self.count);
        let mut compile = || {
            let tape = Tape::build(fun, funs, captures, output)
                .map_err(|e| Failure::Unsupported(e.into()))?;
            let mut rows = lower_graph(self.stages.as_deref(), tape)?;
            if self.lane_js {
                return super::emit_wgsl::lane_js(rows, captures.len());
            }
            if self.wgsl {
                return super::emit_wgsl::emit(rows, captures.len(), self.pixel_js.as_mut());
            }
            rows.push_front(format!("{name} {} {}", captures.len(), rows.len() - 1));
            run_stage(self.stages.as_deref(), WRITER, rows)
        };
        match compile() {
            Ok(ir) => {
                if ir.contains("@llvm.trunc.f64(") && !self.ir.contains("declare double @llvm.trunc.f64(") {
                    self.ir.push_str("declare double @llvm.trunc.f64(double)\ndeclare double @llvm.copysign.f64(double, double)\n");
                }
                self.ir.push_str(&ir);
                self.ir.push('\n');
                self.count += 1;
                Some(name)
            }
            Err(Failure::Unsupported(reason)) => {
                self.skipped.push(format!("f{f}: {reason}"));
                None
            }
            Err(Failure::Compiler(reason)) => {
                self.error = Some(reason);
                None
            }
        }
    }
}
