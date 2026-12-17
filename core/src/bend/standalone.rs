//! Closed scalar residue -> finite control tree -> Linux x86-64 ELF.
//! Only compiler values cross the assembler boundary. No source enters the image.
use super::{ir::*, llvm, opt, pe::Pe};
use crate::rt::fmt_num;
use std::collections::{HashMap, VecDeque};

#[derive(Clone, Copy, PartialEq, Eq)]
struct Condition(&'static str, u32); // inverse x86 condition, kernel argc (includes argv[0])
#[derive(Clone)]
enum Value {
    Count,
    Num(f64),
    Text(String),
    Bool(bool),
    Test(Condition),
    // Exact integer a * (argc mod 256) + b, bounded before exit conversion.
    Linear(i64, i64),
}
use Value::*;
enum Stop {
    Split(Condition),
    Error(String),
}
type R<T> = Result<T, Stop>;
fn reject<T>(msg: &str) -> R<T> {
    Err(Stop::Error(format!("standalone: {msg}")))
}

struct Path<'a> {
    known: &'a [(Condition, bool)],
    vars: HashMap<u32, Value>,
    output: String,
}
impl Path<'_> {
    fn expr(&self, ex: &Ex) -> R<Value> {
        match ex {
            Ex::Var(v) => self.vars.get(v).cloned().ok_or_else(|| {
                Stop::Error(format!(
                    "standalone: unavailable operand {v} (argument text is unsupported)"
                ))
            }),
            Ex::Str(s) => Ok(Text(s.to_string())),
            Ex::Num(n) => Ok(Num(*n)),
            Ex::Bool(b) => Ok(Bool(*b)),
            Ex::Strs(_) => reject("list operand"),
            Ex::App(op, args) => {
                let vs = args.iter().map(|a| self.expr(a)).collect::<R<Vec<_>>>()?;
                match (op, vs.as_slice()) {
                    (P::Fmt, [Num(n)]) => Ok(Text(fmt_num(*n))),
                    (P::Cat, [Text(a), Text(b)]) if a.len() + b.len() <= 4096 => {
                        Ok(Text(format!("{a}{b}")))
                    }
                    (P::Not, [x]) => Ok(Bool(!self.decide(x)?)),
                    (P::If, [c, a, b]) => Ok(if self.decide(c)? { a } else { b }.clone()),
                    (P::Add, [Num(x), Num(y)]) => Ok(Num(x + y)),
                    (P::Sub, [Num(x), Num(y)]) => Ok(Num(x - y)),
                    (P::Mul, [Num(x), Num(y)]) => Ok(Num(x * y)),
                    (P::Mod, [Count, Num(256.0)]) => Ok(Linear(1, 0)),
                    (P::Add | P::Mul | P::Sub, [Linear(a, b), Num(k)])
                        if k.fract() == 0. && k.abs() <= 65535. =>
                    {
                        let k = *k as i64;
                        let (a, b) = match op {
                            P::Add => (*a, b + k),
                            P::Sub => (*a, b - k),
                            _ => (a * k, b * k),
                        };
                        if a.abs() * 255 + b.abs() > i32::MAX as i64 {
                            return reject("unproven exit range");
                        }
                        Ok(Linear(a, b))
                    }
                    (_, [Count, Num(n)]) if n.fract() == 0. && (0.0..=2147483646.).contains(n) => {
                        let jump = match op {
                            P::NEq => "85",
                            P::Lt => "83",
                            P::Gt => "86",
                            P::Le => "87",
                            P::Ge => "82",
                            _ => return reject("unsupported argc operation"),
                        };
                        Ok(Test(Condition(jump, *n as u32 + 1)))
                    }
                    _ => reject(&format!("unsupported operands for {op:?}")),
                }
            }
        }
    }
    fn decide(&self, value: &Value) -> R<bool> {
        match value {
            Bool(b) => Ok(*b),
            Test(t) => self
                .known
                .iter()
                .find(|(k, _)| k == t)
                .map(|x| x.1)
                .ok_or(Stop::Split(*t)),
            _ => reject("expected a condition"),
        }
    }
    fn block(&mut self, block: &Block) -> R<Result<Vec<Value>, Value>> {
        for s in &block.stmts {
            match s {
                Stmt::Args(_, n) => {
                    self.vars.insert(*n, Count);
                }
                Stmt::Let(v, _, ex) => {
                    self.vars.insert(*v, self.expr(ex)?);
                }
                Stmt::Write(x) => {
                    let Text(text) = self.expr(x)? else {
                        return reject("dynamic output");
                    };
                    if self.output.len() + text.len() > 4096 {
                        return reject("output exceeds 4096 bytes");
                    }
                    self.output.push_str(&text);
                }
                Stmt::Branch { c, t, e, outs } => {
                    let arm = if self.decide(&self.expr(c)?)? { t } else { e };
                    let vals = match self.block(arm)? {
                        Ok(v) => v,
                        Err(exit) => return Ok(Err(exit)),
                    };
                    if outs.len() != vals.len() {
                        return reject("branch arity");
                    }
                    for ((v, _), val) in outs.iter().zip(vals) {
                        self.vars.insert(*v, val);
                    }
                }
                Stmt::Fx(name, ..) => return reject(&format!("effect {name}")),
                _ => {
                    return reject(
                        "requires a closed scalar program without residual calls, input or maps",
                    )
                }
            }
        }
        match &block.end {
            End::Yield(xs) => Ok(Ok(xs.iter().map(|x| self.expr(x)).collect::<R<_>>()?)),
            End::Exit(x) => Ok(Err(self.expr(x)?)),
            End::Fail(Ex::Str(msg)) => reject(msg),
            _ => reject("unresolved termination"),
        }
    }
    fn leaf(&mut self, block: &Block) -> R<String> {
        let rc = match self.block(block)? {
            Ok(v) if v.is_empty() => 0,
            Err(Num(n)) => n as i32 as u8,
            Err(Linear(a, b)) if self.output.is_empty() => {
                return Ok(format!("affine {} {}", a as u8, (b - a) as u8))
            }
            _ => return reject("unsupported exit value"),
        };
        let hex: String = self.output.bytes().map(|b| format!("{b:02x}")).collect();
        Ok(format!("leaf {rc} {} {hex}", self.output.len()))
    }
}

fn tree(
    main: &Block,
    known: &mut Vec<(Condition, bool)>,
    budget: &mut usize,
) -> Result<VecDeque<String>, String> {
    if *budget == 0 || known.len() > 32 {
        return Err("standalone: decision budget exceeded".into());
    }
    *budget -= 1;
    let mut path = Path {
        known,
        vars: HashMap::new(),
        output: String::new(),
    };
    match path.leaf(main) {
        Ok(row) => Ok(VecDeque::from([row])),
        Err(Stop::Error(e)) => Err(e),
        Err(Stop::Split(t)) => {
            known.push((t, true));
            let mut yes = tree(main, known, budget)?;
            known.last_mut().unwrap().1 = false;
            let mut no = tree(main, known, budget)?;
            known.pop();
            if yes != no {
                yes.append(&mut no);
                yes.push_back(format!("branch {} {}", t.0, t.1));
            }
            Ok(yes)
        }
    }
}

pub fn build(src: &str, stages: Option<&std::path::Path>) -> Result<Vec<u8>, String> {
    let lib = crate::LIB
        .iter()
        .map(|(p, s)| (p.to_string(), s.to_string()))
        .collect();
    let mut pe = Pe::new(lib, src);
    pe.native = true;
    pe.scanner = stages.map(std::path::Path::to_path_buf);
    let result = pe.run_main(src);
    if let Some(error) = pe.scan_error.take() {
        return Err(error);
    }
    let mut main = result?;
    let mut owned = pe.funs.iter_mut().map(|f| f.fun.take()).collect();
    opt::run(&mut owned, &mut main, &mut pe.tys);
    let mut rows = tree(&main, &mut Vec::new(), &mut 127)?;
    rows.push_front(rows.len().to_string());
    let output = llvm::run_stage(stages, llvm::ELF, rows).map_err(|e| match e {
        llvm::Failure::Compiler(e) | llvm::Failure::Unsupported(e) => e,
    })?;
    let hex: String = output.split_whitespace().collect();
    if !hex.is_ascii() || hex.len() % 2 != 0 {
        return Err("invalid ELF stage output".into());
    }
    let bytes = (0..hex.len())
        .step_by(2)
        .map(|i| u8::from_str_radix(&hex[i..i + 2], 16))
        .collect::<Result<Vec<_>, _>>()
        .map_err(|e| e.to_string())?;
    if bytes.len() < 120
        || !bytes.starts_with(b"\x7fELF")
        || u64::from_le_bytes(bytes[96..104].try_into().unwrap()) != bytes.len() as u64
    {
        return Err("ELF stage length mismatch".into());
    }
    Ok(bytes)
}
