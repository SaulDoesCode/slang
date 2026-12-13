//! Select numeric maps after native type and liveness analysis. The s writer
//! receives only compiler-generated, typed operands, never source fragments.
use super::ir::*;
use crate::rt::{Out, Program, Rt, Status};
use std::collections::HashMap;
use std::sync::{Arc, Mutex};

#[derive(Default)]
pub struct Kernels {
    pub ir: String,
    pub count: usize,
    pub skipped: Vec<String>,
    pub(super) error: Option<String>,
}

#[derive(Clone)]
struct Value(Ty, String);
type Env = HashMap<u32, Value>;
type Lower<T> = Result<T, &'static str>;

struct Lane<'a> {
    funs: &'a [Option<&'a Fun>],
    records: Vec<String>,
    budget: usize,
}

fn number(x: f64) -> Value {
    Value(Ty::F, format!("0x{:016X}", x.to_bits()))
}

impl Lane<'_> {
    fn emit(&mut self, ty: Ty, op: &str, args: &[&Value]) -> Value {
        let dest = format!("%v{}", self.records.len() + 1);
        let mut record = format!("{op} {dest}");
        for arg in args {
            record.push(' ');
            record.push_str(&arg.1);
        }
        self.records.push(record);
        Value(ty, dest)
    }

    fn select(&mut self, c: &Value, x: &Value, y: &Value) -> Lower<Value> {
        if c.0 != Ty::B || x.0 != y.0 {
            return Err("mixed selection");
        }
        Ok(self.emit(x.0, if x.0 == Ty::B { "bit" } else { "pick" }, &[c, x, y]))
    }

    fn expr(&mut self, ex: &Ex, env: &Env) -> Lower<Value> {
        self.budget = self.budget.checked_sub(1).ok_or("expression limit")?;
        let (op, args) = match ex {
            Ex::Num(x) => return Ok(number(*x)),
            Ex::Bool(b) => return Ok(Value(Ty::B, b.to_string())),
            Ex::Var(v) => return env.get(v).cloned().ok_or("unavailable operand"),
            Ex::App(p, args) => (p, args),
            _ => return Err("text or list"),
        };
        let args = args
            .iter()
            .map(|x| self.expr(x, env))
            .collect::<Lower<Vec<_>>>()?;
        match (op, args.as_slice()) {
            (P::VN | P::VNum, [x]) if x.0 == Ty::F => Ok(x.clone()),
            (P::If, [c, x, y]) => self.select(c, x, y),
            (P::Not, [x]) if x.0 == Ty::B => {
                Ok(self.emit(Ty::B, "xor", &[x, &Value(Ty::B, "true".into())]))
            }
            (P::And, [x, y]) if x.0 == Ty::B && y.0 == Ty::B => {
                Ok(self.emit(Ty::B, "and", &[x, y]))
            }
            (p, [x, y]) if x.0 == Ty::F && y.0 == Ty::F => {
                let (ty, op) = match p {
                    P::Add => (Ty::F, "add"),
                    P::Sub => (Ty::F, "sub"),
                    P::Mul => (Ty::F, "mul"),
                    P::Div => (Ty::F, "div"),
                    P::Lt => (Ty::B, "lt"),
                    P::Gt => (Ty::B, "gt"),
                    P::Le => (Ty::B, "le"),
                    P::Ge => (Ty::B, "ge"),
                    P::NEq => (Ty::B, "eq"),
                    P::Mod => {
                        // Rust rem_euclid preserves the dividend's signed zero.
                        let r = self.emit(Ty::F, "rem", &[x, y]);
                        let neg = self.emit(Ty::B, "lt", &[&r, &number(0.)]);
                        let yn = self.emit(Ty::B, "lt", &[y, &number(0.)]);
                        let minus_y = self.emit(Ty::F, "sub", &[&number(-0.), y]);
                        let abs = self.select(&yn, &minus_y, y)?;
                        let corrected = self.emit(Ty::F, "add", &[&r, &abs]);
                        return self.select(&neg, &corrected, &r);
                    }
                    _ => return Err("unsupported numeric operation"),
                };
                Ok(self.emit(ty, op, &[x, y]))
            }
            _ => Err("unsupported expression"),
        }
    }

    // Both sides of a select must pass this pure, terminating subset.
    // Inline small helper calls, including those produced by fork fusion.
    fn block(&mut self, block: &Block, mut env: Env, depth: usize) -> Lower<Vec<Value>> {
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
                        .iter()
                        .zip(&b)
                        .map(|(x, y)| self.select(&c, x, y))
                        .collect::<Lower<Vec<_>>>()?;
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

impl Kernels {
    pub(super) fn lower(
        &mut self,
        funs: &[Option<&Fun>],
        f: usize,
        output: usize,
        captures: &[u32],
    ) -> Option<String> {
        let fun = funs[f]?;
        let mut env = Env::new();
        env.insert(fun.params.last()?.0, Value(Ty::F, "%v0".into()));
        for (i, v) in captures.iter().enumerate() {
            env.insert(*v, Value(Ty::F, format!("%a{i}")));
        }
        let mut lane = Lane {
            funs,
            records: Vec::new(),
            budget: 4096,
        };
        let result = match lane.block(&fun.body, env, 0) {
            Ok(values) if matches!(values.get(output), Some(Value(Ty::F, _))) => {
                values[output].1.clone()
            }
            Ok(_) => {
                self.skipped.push(format!("f{f}: nonnumeric result"));
                return None;
            }
            Err(reason) => {
                self.skipped.push(format!("f{f}: {reason}"));
                return None;
            }
        };
        let name = format!("s3_map_{}", self.count);
        let header = format!("{name} {} {}", captures.len(), lane.records.len());
        let lines = std::iter::once(header).chain(lane.records).chain([result]);
        static WRITER: Program = Program::with_lib(&[]);
        let buf = Arc::new(Mutex::new(Vec::new()));
        let mut rt = Rt::with_out(&WRITER, Out::Buf(buf.clone()));
        rt.input = Some(lines.collect());
        match rt.run_text(include_str!("llvm.s")) {
            Status::Done => (),
            Status::Error(e) => {
                self.error = Some(e);
                return None;
            }
            _ => {
                self.error = Some("LLVM writer stopped early".into());
                return None;
            }
        }
        rt.flush();
        self.ir
            .push_str(&String::from_utf8_lossy(&buf.lock().unwrap()));
        self.ir.push('\n');
        self.count += 1;
        Some(name)
    }
}
