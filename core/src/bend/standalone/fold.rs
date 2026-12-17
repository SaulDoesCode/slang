//! Prove the residual counted fold by evaluating its SSA body symbolically.
//! The only permitted predicates are first-index, in-bounds, and item order.
//! Check every case, including the tail call and the returned accumulator.
use super::{series::Series, Value};
use crate::bend::ir::{End, Ex, Fun, Stmt, P};
use std::{cmp::Ordering, collections::HashMap, rc::Rc};

#[derive(Clone, Copy, PartialEq, Eq)]
pub(super) enum Fold {
    Sum,
    Product,
    Min,
    Max,
}

#[derive(Clone, Copy, PartialEq, Eq)]
enum Fact {
    Acc,
    List,
    Index,
    Length,
    Next,
    Item,
    Previous,
    Bit(bool),
    Sum,
    Product,
}
use Fact::*;

struct Case {
    vars: HashMap<u32, Fact>,
    first: bool,
    order: Ordering,
}
impl Case {
    fn expr(&self, e: &Ex) -> Option<Fact> {
        if let Ex::Var(v) = e {
            return self.vars.get(v).copied();
        }
        let Ex::App(op, args) = e else { return None };
        Some(match (op, args.as_slice()) {
            (P::If, [c, t, e]) => match self.expr(c)? {
                Bit(b) => self.expr(if b { t } else { e })?,
                // Reading the old slot is immaterial only as a fallback for
                // the in-bounds list lookup. Never use its value as an item.
                Previous => Previous,
                _ => return None,
            },
            (P::IsX, [x]) => match self.expr(x)? {
                Previous => Previous,
                Item => Bit(false),
                _ => return None,
            },
            (P::LHas | P::LGet, [l, i]) if self.expr(l)? == List && self.expr(i)? == Index => {
                if *op == P::LHas {
                    Bit(true)
                } else {
                    Item
                }
            }
            (P::VNum, [x]) if self.expr(x)? == Item => Item,
            (P::Add, [i, Ex::Num(1.)]) if self.expr(i)? == Index => Next,
            (P::NEq, [i, Ex::Num(0.)]) if self.expr(i)? == Index => Bit(self.first),
            (P::Add | P::Mul, [a, x]) if self.expr(a)? == Acc && self.expr(x)? == Item => {
                if *op == P::Add {
                    Sum
                } else {
                    Product
                }
            }
            (P::Lt | P::Gt, [x, a]) if self.expr(x)? == Item && self.expr(a)? == Acc => {
                Bit(if *op == P::Lt {
                    self.order.is_lt()
                } else {
                    self.order.is_gt()
                })
            }
            _ => return None,
        })
    }
    fn run(&mut self, stmts: &[Stmt]) -> Option<()> {
        for stmt in stmts {
            match stmt {
                Stmt::Let(v, _, e) => {
                    self.vars.insert(*v, self.expr(e)?);
                }
                Stmt::Branch { c, t, e, outs } => {
                    let Bit(b) = self.expr(c)? else { return None };
                    let arm = if b { t } else { e };
                    self.run(&arm.stmts)?;
                    let End::Yield(vals) = &arm.end else {
                        return None;
                    };
                    if vals.len() != outs.len() {
                        return None;
                    }
                    for ((v, _), val) in outs.iter().zip(vals) {
                        self.vars.insert(*v, self.expr(val)?);
                    }
                }
                _ => return None,
            }
        }
        Some(())
    }
}

// The last item slot is private scratch. It can only serve as the
// overwritten "previous" value in another verified fold.
pub(super) fn recognize(
    f: &Fun,
    id: usize,
    actual: &[Value],
) -> Option<(Rc<Series>, Fold, Vec<Option<Value>>)> {
    if actual.len() != f.params.len() {
        return None;
    }
    let [Stmt::Let(test, _, Ex::App(P::Lt, cmp)), Stmt::Branch {
        c: Ex::Var(flag),
        t,
        e,
        outs,
    }] = f.body.stmts.as_slice()
    else {
        return None;
    };
    let [Ex::Var(i), Ex::Var(n)] = cmp.as_slice() else {
        return None;
    };
    if test != flag || !e.stmts.is_empty() || !super::series::yields(&f.body, outs) {
        return None;
    }
    let (
        Stmt::Call {
            f: again,
            args,
            outs: tail,
        },
        body,
    ) = t.stmts.split_last()?
    else {
        return None;
    };
    if *again != id || tail.len() != outs.len() || !super::series::yields(t, tail) {
        return None;
    }
    let End::Yield(base) = &e.end else {
        return None;
    };
    if args.len() != actual.len() || base.len() != outs.len() {
        return None;
    }
    let index = |v: &u32| f.params.iter().position(|(p, _)| p == v);
    let Value::Length(xs) = &actual[index(n)?] else {
        return None;
    };
    if !matches!(actual[index(i)?], Value::Num(0.)) {
        return None;
    }
    // Keep the five loop variables, proving that every other live input
    // (earlier reductions, argc, other lists) passes through untouched.
    let unchanged = |j: usize| matches!(&args[j],Ex::Var(v) if *v==f.params[j].0);
    let keep = |j: usize| {
        !unchanged(j)
            || f.params[j].0 == *n
            || matches!(&actual[j],Value::Array(a) if Rc::ptr_eq(a,xs))
    };
    let slots: Vec<_> = (0..actual.len()).filter(|&j| keep(j)).collect();
    let &[prev, acc, list, idx, len] = slots.as_slice() else {
        return None;
    };
    if !matches!(actual[prev], Value::Unset | Value::Scratch)
        || !matches!(&actual[list],Value::Array(a) if Rc::ptr_eq(a,xs))
        || f.params[idx].0 != *i
        || f.params[len].0 != *n
    {
        return None;
    }
    let Value::Num(seed) = &actual[acc] else {
        return None;
    };
    let params: Vec<_> = slots.iter().map(|&j| f.params[j]).collect();
    let mut results = Vec::new();
    for ex in base {
        let Ex::Var(v) = ex else { return None };
        let j = index(v)?;
        results.push(if j == acc {
            None
        } else if j == prev {
            Some(Value::Scratch)
        } else if unchanged(j) {
            Some(actual[j].clone())
        } else {
            return None;
        });
    }
    if !results.iter().any(Option::is_none) {
        return None;
    }
    let mut candidates = vec![Fold::Sum, Fold::Product, Fold::Min, Fold::Max];
    for first in [true, false] {
        for order in [Ordering::Less, Ordering::Equal, Ordering::Greater] {
            let vars = params
                .iter()
                .map(|p| p.0)
                .zip([Previous, Acc, List, Index, Length])
                .collect();
            let mut case = Case { vars, first, order };
            case.run(body)?;
            let next = args
                .iter()
                .enumerate()
                .filter(|(j, _)| keep(*j))
                .map(|(_, e)| case.expr(e))
                .collect::<Option<Vec<_>>>()?;
            let [Item, result, List, Next, Length] = next.as_slice() else {
                return None;
            };
            candidates.retain(|op| {
                let expected = match op {
                    Fold::Sum => Sum,
                    Fold::Product => Product,
                    Fold::Min if first || order.is_lt() => Item,
                    Fold::Max if first || order.is_gt() => Item,
                    _ => Acc,
                };
                *result == expected && *seed == if *op == Fold::Product { 1. } else { 0. }
            });
        }
    }
    Some((xs.clone(), *candidates.first()?, results))
}
