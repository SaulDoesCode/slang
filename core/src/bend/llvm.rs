//! Encode pure IR after native type and liveness analysis. Three embedded s
//! stages resolve blocks, select SSA instructions and write LLVM. Streams
//! contain only compiler-generated names and operands.
use super::ir::*;
use crate::rt::{Out, Program, Rt, Status};
use std::collections::{HashMap, VecDeque};
use std::sync::{Arc, Mutex};

#[derive(Default)]
pub struct Kernels {
    pub ir: String,
    pub count: usize,
    pub skipped: Vec<String>,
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

enum Failure {
    // A deliberate rejection keeps the existing Rust path for this map.
    Unsupported(String),
    Compiler(String),
}

fn run_stage(src: &str, input: VecDeque<String>) -> Result<String, Failure> {
    static PROGRAM: Program = Program::with_lib(&[]);
    let buf = Arc::new(Mutex::new(Vec::new()));
    let mut rt = Rt::with_out(&PROGRAM, Out::Buf(buf.clone()));
    rt.input = Some(input);
    let status = rt.run_text(src);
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

fn lower_graph(tape: VecDeque<String>) -> Result<VecDeque<String>, Failure> {
    let graph = run_stage(include_str!("blocks.s"), tape)?;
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
    let output = run_stage(include_str!("lower.s"), nodes)?;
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
        let compile = || {
            let tape = Tape::build(fun, funs, captures, output)
                .map_err(|e| Failure::Unsupported(e.into()))?;
            let mut rows = lower_graph(tape)?;
            rows.push_front(format!("{name} {} {}", captures.len(), rows.len() - 1));
            run_stage(include_str!("llvm.s"), rows)
        };
        match compile() {
            Ok(ir) => {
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
