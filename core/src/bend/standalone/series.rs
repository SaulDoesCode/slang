//! One source, one accumulator. Preserve the exact-integer subset of Slang's
//! double arithmetic. Prove every intermediate before combining adjacent maps.
use super::{reject, Path, Value, R};
use crate::bend::ir::{Block, End, Ex, Fun, Stmt, P};
use std::fmt::Write;
use std::rc::Rc;

const MAX_EXACT: u64 = 1 << 53;
const MAX_COUNT: u64 = i32::MAX as u64;

#[derive(Clone)]
enum Source {
    Values(Vec<i32>),
    Indices(Option<u32>), // None means the actual argument count
}

#[derive(Clone)]
pub(super) struct Series {
    source: Source,
    bound: u64,
    ops: Vec<(P, Option<i32>)>, // None selects argc
    steps: usize,
}

fn integer(x: f64) -> R<i32> {
    if x.fract() == 0. && x >= i32::MIN as f64 && x <= i32::MAX as f64 {
        Ok(x as i32)
    } else {
        reject("array literals and coefficients must be signed 32-bit integers")
    }
}

impl Series {
    pub(super) fn empty() -> Self {
        Self {
            source: Source::Values(Vec::new()),
            bound: 0,
            ops: Vec::new(),
            steps: 0,
        }
    }

    pub(super) fn push(&mut self, x: f64) -> R<()> {
        let Source::Values(xs) = &mut self.source else {
            return reject("append to generated range");
        };
        if !self.ops.is_empty() || xs.len() >= 4096 {
            return reject("unsupported list append or literal list too large");
        }
        let x = integer(x)?;
        self.bound = self.bound.max(x.unsigned_abs() as u64);
        xs.push(x);
        Ok(())
    }

    pub(super) fn apply(&mut self, op: P, rhs: &Value) -> R<()> {
        let arg = match rhs {
            Value::Num(x) => Some(integer(*x)?),
            Value::Count => None,
            _ => return reject("expected a literal or argc as the right operand of a lane"),
        };
        let magnitude = arg.map_or(MAX_COUNT, |k| k.unsigned_abs() as u64);
        self.bound = match op {
            P::Add | P::Sub => self.bound.saturating_add(magnitude),
            P::Mul => self.bound.saturating_mul(magnitude),
            _ => return reject("unsupported lane operation"),
        };
        self.steps += 1;
        if self.bound > MAX_EXACT || self.steps > 128 {
            return reject("lane exceeds exact integer range or 128 operations");
        }
        // Compress constants only after proving the original operations exact.
        let (mut op, mut arg) = match (op, arg) {
            (P::Sub, Some(k)) if k != i32::MIN => (P::Add, Some(-k)),
            pair => pair,
        };
        if let (Some(&(prev, Some(x))), Some(y)) = (self.ops.last(), arg) {
            let merged = match (prev, op) {
                (P::Add, P::Add) => x.checked_add(y),
                (P::Mul, P::Mul) => x.checked_mul(y),
                _ => None,
            };
            if let Some(k) = merged {
                self.ops.pop();
                op = prev;
                arg = Some(k);
            }
        }
        if !matches!((op, arg), (P::Add, Some(0)) | (P::Mul, Some(1))) {
            self.ops.push((op, arg));
        }
        Ok(())
    }

    pub(super) fn row(&self) -> String {
        let (len, data) = match &self.source {
            Source::Indices(len) => (
                len.map_or("argc".into(), |n| n.to_string()),
                "range".to_string(),
            ),
            Source::Values(xs) => {
                let mut data = String::new();
                if xs.iter().enumerate().all(|(i, x)| i as i32 == *x) {
                    data.push_str("range");
                } else {
                    for x in xs {
                        for b in x.to_le_bytes() {
                            write!(data, "{b:02x}").unwrap();
                        }
                    }
                }
                (xs.len().to_string(), data)
            }
        };
        let mut body = String::new();
        let mut ops = self.ops.iter().copied().peekable();
        let mut count = 0;
        while let Some((op, arg)) = ops.next() {
            count += 1;
            if let (P::Mul, Some(k @ (2 | 3 | 5 | 9))) = (op, arg) {
                let offset = match ops.peek().copied() {
                    Some((P::Add, Some(b))) if i8::try_from(b).is_ok() => {
                        ops.next();
                        b
                    }
                    _ => 0,
                };
                write!(body, " scale{k} {offset}").unwrap();
                continue;
            }
            let kind = match op {
                P::Add => "add",
                P::Sub => "sub",
                P::Mul => "mul",
                _ => unreachable!(),
            };
            write!(
                body,
                " {kind} {}",
                arg.map_or("argc".into(), |k| k.to_string())
            )
            .unwrap();
        }
        format!("loop {len} {data} {count}{body}")
    }
}

// Match the complete tail-recursive residue of {n~ xs l} fill$ ... fill &&&.
// A prefix of indices may have been unrolled. Other live values must be
// returned unchanged on both paths, including captures for later lanes.
fn yields(block: &Block, expected: &[(u32, crate::bend::ir::Ty)]) -> bool {
    matches!(&block.end, End::Yield(v) if v.len()==expected.len() &&
        v.iter().zip(expected).all(|(x,(id,_))|matches!(x,Ex::Var(k) if k==id)))
}

fn indices(f: &Fun, id: usize, actual: &[Value]) -> Option<Vec<Value>> {
    use Stmt::*;
    let [Let(test, _, Ex::App(P::Lt, cmp)), Branch {
        c: Ex::Var(flag),
        t,
        e,
        outs,
    }] = f.body.stmts.as_slice()
    else {
        return None;
    };
    if test != flag || !yields(&f.body, outs) || !e.stmts.is_empty() || outs.len() != f.outs.len() {
        return None;
    }
    let [Ex::Var(i), bound] = cmp.as_slice() else {
        return None;
    };
    let [Let(next, _, Ex::App(P::Add, add)), Let(copy, _, Ex::Var(old)), Let(push, _, Ex::App(P::LPush, append)), Call {
        f: again,
        args,
        outs: tail,
    }] = t.stmts.as_slice()
    else {
        return None;
    };
    if old != i
        || !matches!(add.as_slice(),[Ex::Var(v),Ex::Num(1.)] if v==i)
        || *again != id
        || !yields(t, tail)
        || tail.len() != outs.len()
    {
        return None;
    }
    let [Ex::Var(list), Ex::App(P::VN, item)] = append.as_slice() else {
        return None;
    };
    if !matches!(item.as_slice(),[Ex::Var(v)] if v==copy)
        || f.params.len() != args.len()
        || actual.len() != args.len()
    {
        return None;
    }
    let param = |v: &u32| f.params.iter().position(|(p, _)| p == v);
    for ((p, _), arg) in f.params.iter().zip(args) {
        let expected = if p == i {
            next
        } else if p == list {
            push
        } else {
            p
        };
        if !matches!(arg,Ex::Var(v) if v==expected) {
            return None;
        }
    }
    let Value::Array(initial) = &actual[param(list)?] else {
        return None;
    };
    let Source::Values(prefix) = &initial.source else {
        return None;
    };
    if !initial.ops.is_empty()
        || !prefix.iter().enumerate().all(|(j, &v)| j as i32 == v)
        || !matches!(actual[param(i)?],Value::Num(n) if n==prefix.len() as f64)
    {
        return None;
    }
    let len = match bound {
        Ex::Var(v)
            if v != i
                && v != list
                && matches!(actual[param(v)?], Value::Count)
                && prefix.is_empty() =>
        {
            None
        }
        Ex::Num(n) if *n >= prefix.len() as f64 => Some(integer(*n).ok()? as u32),
        _ => return None,
    };
    let End::Yield(base) = &e.end else {
        return None;
    };
    if base.len() != outs.len() {
        return None;
    }
    base.iter()
        .map(|x| match x {
            Ex::Var(v) if v == list => Some(Value::Array(Rc::new(Series {
                source: Source::Indices(len),
                bound: len.map_or(MAX_COUNT, |n| n.saturating_sub(1) as u64),
                ops: Vec::new(),
                steps: 0,
            }))),
            Ex::Var(v) if v != i => Some(actual[param(v)?].clone()),
            _ => None,
        })
        .collect()
}

impl Path<'_> {
    pub(super) fn fill(&self, f: usize, args: &[Ex]) -> R<Vec<Value>> {
        let actual = args.iter().map(|x| self.expr(x)).collect::<R<Vec<_>>>()?;
        match self
            .funs
            .get(f)
            .and_then(Option::as_ref)
            .and_then(|fun| indices(fun, f, &actual))
        {
            Some(v) => Ok(v),
            None => reject("unrecognized loop or residual call"),
        }
    }

    pub(super) fn map(&self, f: usize, xs: &Ex, args: &[Ex]) -> R<Value> {
        let Value::Array(input) = self.expr(xs)? else {
            return reject("map needs numeric input");
        };
        let Some(Some(fun)) = self.funs.get(f) else {
            return reject("missing lane");
        };
        if fun.params.len() != args.len() + 1 || fun.outs.len() != 1 {
            return reject("expected one lane result");
        }
        let mut child = Path {
            known: self.known,
            funs: &[],
            vars: Default::default(),
            output: String::new(),
            series: None,
        };
        for ((id, _), arg) in fun.params.iter().zip(args) {
            child.vars.insert(*id, self.expr(arg)?);
        }
        child
            .vars
            .insert(fun.params.last().unwrap().0, Value::Item(input));
        let Ok(mut result) = child.block(&fun.body)? else {
            return reject("exit inside map");
        };
        if !child.output.is_empty() || child.series.is_some() || result.len() != 1 {
            return reject("expected a pure numeric lane");
        }
        match result.pop() {
            Some(Value::Item(xs)) => Ok(Value::Array(xs)),
            _ => reject("expected arithmetic on the input lane"),
        }
    }
}
