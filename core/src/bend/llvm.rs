//! Extract a pure expression graph after native type and liveness analysis.
//! Two embedded s programs lower the graph to SSA and write the LLVM module.
//! Both streams are internal. No user source fragments enter either stream.
use super::ir::*;
use crate::rt::{Out, Program, Rt, Status};
use std::collections::{HashMap, VecDeque};
use std::fmt::Write as _;
use std::sync::{Arc, Mutex};

#[derive(Default)]
pub struct Kernels {
    pub ir: String,
    pub count: usize,
    pub skipped: Vec<String>,
    pub(super) error: Option<String>,
}

type Node = usize;
type Env = HashMap<u32, Node>;
type Lower<T> = Result<T, &'static str>;

struct Lane<'a> {
    funs: &'a [Option<&'a Fun>],
    nodes: VecDeque<String>,
    budget: usize,
}

impl Lane<'_> {
    fn node(&mut self, row: String) -> Node {
        let id = self.nodes.len();
        self.nodes.push_back(row);
        id
    }

    // Keep the IR operation names. Even boxing and unboxing decisions are
    // deferred to lower.s. Row references preserve sharing across branches.
    fn expr(&mut self, ex: &Ex, env: &Env) -> Lower<Node> {
        self.budget = self.budget.checked_sub(1).ok_or("expression limit")?;
        match ex {
            Ex::Num(x) => Ok(self.node(format!("F 0x{:016X}", x.to_bits()))),
            Ex::Bool(b) => Ok(self.node(format!("B {b}"))),
            Ex::Var(v) => env.get(v).copied().ok_or("unavailable operand"),
            Ex::App(p, args) => {
                let mut row = format!("{p:?}");
                for arg in args {
                    write!(row, " {}", self.expr(arg, env)?).unwrap();
                }
                Ok(self.node(row))
            }
            _ => Err("text or list"),
        }
    }

    // Both sides of a select must pass this pure, terminating subset.
    // Inline small helper calls, including those produced by fork fusion.
    fn block(&mut self, block: &Block, mut env: Env, depth: usize) -> Lower<Vec<Node>> {
        if depth > 32 {
            return Err("nesting limit");
        }
        for stmt in &block.stmts {
            self.budget = self.budget.checked_sub(1).ok_or("statement limit")?;
            let (outs, values) = match stmt {
                Stmt::Let(v, _, ex) => {
                    let x = self.expr(ex, &env)?;
                    env.insert(*v, x);
                    continue;
                }
                Stmt::Call { f, args, outs } => {
                    let fun = self.funs[*f].ok_or("missing callee")?;
                    if fun.params.len() != args.len() {
                        return Err("call arity");
                    }
                    let mut inner = Env::new();
                    for ((v, _), arg) in fun.params.iter().zip(args) {
                        inner.insert(*v, self.expr(arg, &env)?);
                    }
                    (outs, self.block(&fun.body, inner, depth + 1)?)
                }
                Stmt::Branch { c, t, e, outs } => {
                    let c = self.expr(c, &env)?;
                    let a = self.block(t, env.clone(), depth + 1)?;
                    let b = self.block(e, env.clone(), depth + 1)?;
                    if a.len() != b.len() {
                        return Err("branch arity");
                    }
                    let values = a
                        .into_iter()
                        .zip(b)
                        .map(|(x, y)| self.node(format!("If {c} {x} {y}")))
                        .collect();
                    (outs, values)
                }
                _ => return Err("effect or nested fork"),
            };
            if values.len() != outs.len() {
                return Err("output arity");
            }
            for ((v, _), x) in outs.iter().zip(values) {
                env.insert(*v, x);
            }
        }
        match &block.end {
            End::Yield(xs) => xs.iter().map(|x| self.expr(x, &env)).collect(),
            _ => Err("nonlocal exit"),
        }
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

fn lower_graph(mut nodes: VecDeque<String>, root: Node) -> Result<VecDeque<String>, Failure> {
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
        let mut lane = Lane {
            funs,
            nodes: VecDeque::new(),
            budget: 4096,
        };
        let mut env = Env::new();
        env.insert(fun.params.last()?.0, lane.node("F %v0".into()));
        for (i, v) in captures.iter().enumerate() {
            env.insert(*v, lane.node(format!("F %a{i}")));
        }
        let name = format!("s3_map_{}", self.count);
        let compile = || {
            let values = lane
                .block(&fun.body, env, 0)
                .map_err(|e| Failure::Unsupported(e.into()))?;
            let root = values
                .get(output)
                .ok_or_else(|| Failure::Compiler("missing numeric result".into()))?;
            let mut rows = lower_graph(lane.nodes, *root)?;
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
