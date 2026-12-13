//! A loop that takes the last item of one list and pushes it onto another until the first is
//! empty moves every item once, each to a place known before the loop runs: the second list
//! followed by the first reversed, and the first empty. Such a function's body becomes that.

use super::ir::*;
use std::collections::HashMap;

/// An expression with the vars bound by `lets` written in.
fn sub(e: &Ex, lets: &HashMap<u32, Ex>) -> Ex {
    match e {
        Ex::Var(v) => match lets.get(v) {
            Some(x) => sub(x, lets),
            None => e.clone(),
        },
        Ex::App(p, xs) => Ex::App(*p, xs.iter().map(|x| sub(x, lets)).collect()),
        _ => e.clone(),
    }
}

fn is_var(e: &Ex, v: u32) -> bool {
    matches!(e, Ex::Var(x) if *x == v)
}

fn is_zero(e: &Ex) -> bool {
    matches!(e, Ex::Num(z) if *z == 0.0)
}

/// The list whose length the condition asks to be above 0.
fn nonempty(c: &Ex) -> Option<u32> {
    let len = |e: &Ex| -> Option<u32> {
        match e {
            Ex::App(P::LLen, a) => match a.as_slice() {
                [Ex::Var(v)] => Some(*v),
                _ => None,
            },
            Ex::App(P::Add, a) if is_zero(&a[1]) => match &a[0] {
                Ex::App(P::LLen, b) => match b.as_slice() {
                    [Ex::Var(v)] => Some(*v),
                    _ => None,
                },
                _ => None,
            },
            _ => None,
        }
    };
    match c {
        Ex::App(P::Gt, a) if is_zero(&a[1]) => len(&a[0]),
        Ex::App(P::Lt, a) if is_zero(&a[0]) => len(&a[1]),
        _ => None,
    }
}

/// Pure statements binding vars, taken as their expressions; None for anything else.
fn lets_of(stmts: &[Stmt], lets: &mut HashMap<u32, Ex>) -> Option<()> {
    for s in stmts {
        match s {
            Stmt::Let(v, _, e) => {
                lets.insert(*v, e.clone());
            }
            _ => return None,
        }
    }
    Some(())
}

/// The vars a block yields, when it yields only vars.
fn yields(b: &Block) -> Option<Vec<u32>> {
    match &b.end {
        End::Yield(xs) => xs.iter().map(|x| if let Ex::Var(v) = x { Some(*v) } else { None }).collect(),
        _ => None,
    }
}

fn same(a: &Ex, b: &Ex) -> bool {
    format!("{:?}", a) == format!("{:?}", b)
}

/// `x`, or `x` with a missing value read as `f`: the inner expression and f.
fn unwrap_or(e: &Ex) -> (Ex, Option<Ex>) {
    if let Ex::App(P::If, a) = e {
        if let [Ex::App(P::IsX, c), f, x] = a.as_slice() {
            if c.len() == 1 && same(&c[0], x) && !has_var(f) {
                return (x.clone(), Some(f.clone()));
            }
        }
    }
    (e.clone(), None)
}

fn has_var(e: &Ex) -> bool {
    let mut v = Vec::new();
    e.vars(&mut v);
    !v.is_empty()
}

/// The loop's shape: its parameters, its condition, what it yields when done, and the
/// arguments of its next round, each with the vars of the function's own lets written in.
struct Shape {
    ps: Vec<u32>,
    cond: Ex,
    done: Vec<u32>,
    next: Vec<Ex>,
}

fn shape(me: usize, f: &Fun) -> Option<Shape> {
    let ps: Vec<u32> = f.params.iter().map(|p| p.0).collect();
    let (last, pre) = f.body.stmts.split_last()?;
    let Stmt::Branch { c, t, e, outs } = last else { return None };
    let mut lets = HashMap::new();
    lets_of(pre, &mut lets)?;
    if yields(&f.body)? != outs.iter().map(|o| o.0).collect::<Vec<_>>() {
        return None;
    }
    // done: some of the state as it is
    let done = yields(e)?;
    if !e.stmts.is_empty() || done.iter().any(|v| !ps.contains(v)) {
        return None;
    }
    let (call, tl) = t.stmts.split_last()?;
    let Stmt::Call { f: g, args, outs: co } = call else { return None };
    if *g != me || args.len() != ps.len() || yields(t)? != co.iter().map(|o| o.0).collect::<Vec<_>>() {
        return None;
    }
    lets_of(tl, &mut lets)?;
    let next: Vec<Ex> = args.iter().map(|x| sub(x, &lets)).collect();
    if std::env::var("S3_DRAIN_DEBUG").is_ok() {
        eprintln!("loop {} ps {:?} cond {:?}\n  done {:?}\n  next {:?}", f.what, ps, sub(c, &lets), done, next);
    }
    Some(Shape { ps, cond: sub(c, &lets), done, next })
}

/// What the loop yields, each param as the expression it ends as.
fn ends(sh: &Shape, end: &HashMap<u32, Ex>) -> Block {
    let xs = sh.done.iter().map(|v| end.get(v).cloned().unwrap_or(Ex::Var(*v))).collect();
    Block { stmts: vec![], end: End::Yield(xs) }
}

/// The last of a pushed onto b until a is empty: b, then a reversed; a empty.
fn drain(sh: &Shape) -> Option<Block> {
    let a = nonempty(&sh.cond)?;
    let ia = sh.ps.iter().position(|p| *p == a)?;
    if !matches!(&sh.next[ia], Ex::App(P::LPop, x) if x.len() == 1 && is_var(&x[0], a)) {
        return None;
    }
    let mut got = None;
    for (j, x) in sh.next.iter().enumerate() {
        if j == ia || is_var(x, sh.ps[j]) {
            continue;
        }
        match x {
            Ex::App(P::LPush, y) if got.is_none() && is_var(&y[0], sh.ps[j]) => {
                let (inner, f) = unwrap_or(&y[1]);
                if !matches!(&inner, Ex::App(P::LLast, z) if z.len() == 1 && is_var(&z[0], a)) {
                    return None;
                }
                got = Some((j, f));
            }
            _ => return None,
        }
    }
    let mut end = HashMap::new();
    end.insert(a, Ex::App(P::LNew, vec![]));
    // with nowhere to go, the items are dropped
    if let Some((ib, f)) = got {
        let mut rc = vec![Ex::Var(sh.ps[ib]), Ex::Var(a)];
        rc.extend(f);
        end.insert(sh.ps[ib], Ex::App(P::LRevCat, rc));
    }
    Some(ends(sh, &end))
}

/// A walk i, i+1, … while i is below a's length, each round taking g (a's item at i, else
/// c), pushing it onto b and keeping it as c.
fn spill(sh: &Shape) -> Option<Block> {
    let Ex::App(P::Lt, cw) = &sh.cond else { return None };
    let (Ex::Var(i), Ex::App(P::LLen, la)) = (&cw[0], &cw[1]) else { return None };
    let [Ex::Var(a)] = la.as_slice() else { return None };
    let (i, a) = (*i, *a);
    let pos = |v: u32| sh.ps.iter().position(|p| *p == v);
    let (ii, ia) = (pos(i)?, pos(a)?);
    if !is_var(&sh.next[ia], a) || !same(&sh.next[ii], &Ex::App(P::Add, vec![Ex::Var(i), Ex::Num(1.0)])) || sh.done.contains(&i) {
        return None;
    }
    // g, and c the param it lands in
    let mut g = None;
    let mut push = None;
    for (j, x) in sh.next.iter().enumerate() {
        if j == ia || j == ii || is_var(x, sh.ps[j]) {
            continue;
        }
        match x {
            Ex::App(P::LPush, y) if push.is_none() && is_var(&y[0], sh.ps[j]) => push = Some((j, y[1].clone())),
            Ex::App(P::If, _) if g.is_none() => g = Some((j, x.clone())),
            _ => return None,
        }
    }
    let ((ic, g), (ib, pushed)) = (g?, push?);
    let c = sh.ps[ic];
    // g is: a has i ? a[i] : c (missing as f)
    let Ex::App(P::If, gw) = &g else { return None };
    let [Ex::App(P::LHas, h), Ex::App(P::LGet, k), other] = gw.as_slice() else { return None };
    let at_i = |x: &[Ex]| x.len() == 2 && is_var(&x[0], a) && is_var(&x[1], i);
    if !at_i(h) || !at_i(k) {
        return None;
    }
    let (oc, f) = unwrap_or(other);
    let (pg, f2) = unwrap_or(&pushed);
    if !is_var(&oc, c) || !same(&pg, &g) {
        return None;
    }
    // a missing value read as itself when no text stands for it
    let x = || Ex::App(P::VX, vec![]);
    let (fo, fp) = (f.unwrap_or_else(x), f2.unwrap_or_else(x));
    let b = sh.ps[ib];
    let mut end = HashMap::new();
    end.insert(b, Ex::App(P::LSpill, vec![Ex::Var(b), Ex::Var(c), Ex::Var(a), Ex::Var(i), fo.clone(), fp]));
    end.insert(c, Ex::App(P::LSpillC, vec![Ex::Var(c), Ex::Var(a), Ex::Var(i), fo]));
    Some(ends(sh, &end))
}

/// An expression's type, as the Rust writer reads it.
pub(super) fn ty(e: &Ex, tys: &[Ty]) -> Option<Ty> {
    Some(match e {
        Ex::Num(_) => Ty::F,
        Ex::Str(_) => Ty::S,
        Ex::Bool(_) => Ty::B,
        Ex::Var(v) => *tys.get(*v as usize)?,
        Ex::App(p, a) => match p {
            P::Add | P::Sub | P::Mul | P::Div | P::Pow | P::Mod | P::Parse | P::VNum | P::SLen | P::LLen => Ty::F,
            P::Lt | P::Gt | P::Le | P::Ge | P::NEq | P::Not | P::And | P::VEq | P::SEq | P::IsX | P::LHas => Ty::B,
            P::Fmt | P::VText | P::Cat | P::Join => Ty::S,
            P::VN | P::VOf | P::VT | P::VX | P::LLast | P::LGet => Ty::V,
            P::If => {
                let (x, y) = (ty(&a[1], tys)?, ty(&a[2], tys)?);
                if x == y {
                    x
                } else if matches!((x, y), (Ty::F, Ty::V) | (Ty::V, Ty::F)) {
                    Ty::V
                } else {
                    return None;
                }
            }
            _ => return None,
        },
        _ => return None,
    })
}

/// e with each `last of a` read as x and each other var as its own, None when e reads a or
/// a var not in `keep` otherwise.
fn lane_ex(e: &Ex, a: u32, x: u32, keep: &HashMap<u32, u32>) -> Option<Ex> {
    match e {
        Ex::App(P::LLast, z) if z.len() == 1 && is_var(&z[0], a) => Some(Ex::Var(x)),
        Ex::Var(v) => keep.get(v).map(|w| Ex::Var(*w)),
        Ex::App(p, xs) => Some(Ex::App(*p, xs.iter().map(|y| lane_ex(y, a, x, keep)).collect::<Option<Vec<_>>>()?)),
        Ex::Num(_) | Ex::Str(_) | Ex::Bool(_) => Some(e.clone()),
        _ => None,
    }
}

/// The last of a taken through e and pushed onto b until a is empty: a fork of e over a
/// reversed, after b.
fn mapdrain(sh: &Shape, funs: &mut Vec<Option<Fun>>, tys: &mut Vec<Ty>, what: &str) -> Option<Block> {
    let a = nonempty(&sh.cond)?;
    let ia = sh.ps.iter().position(|p| *p == a)?;
    if !matches!(&sh.next[ia], Ex::App(P::LPop, x) if x.len() == 1 && is_var(&x[0], a)) {
        return None;
    }
    let mut got = None;
    for (j, x) in sh.next.iter().enumerate() {
        if j == ia || is_var(x, sh.ps[j]) {
            continue;
        }
        match x {
            Ex::App(P::LPush, y) if got.is_none() && is_var(&y[0], sh.ps[j]) => got = Some((j, y[1].clone())),
            _ => return None,
        }
    }
    let (ib, e) = got?;
    let b = sh.ps[ib];
    // the lane: the params that stay as they are, then the item
    let inv: Vec<u32> = sh.ps.iter().enumerate().filter(|(j, _)| *j != ia && *j != ib).map(|(_, p)| *p).collect();
    let mut keep = HashMap::new();
    let mut params = Vec::new();
    for p in &inv {
        let t = tys[*p as usize];
        tys.push(t);
        let v = (tys.len() - 1) as u32;
        keep.insert(*p, v);
        params.push((v, t));
    }
    tys.push(Ty::V);
    let x = (tys.len() - 1) as u32;
    params.push((x, Ty::V));
    let le = lane_ex(&e, a, x, &keep)?;
    let t = ty(&le, tys)?;
    if !matches!(t, Ty::F | Ty::V | Ty::S | Ty::B) {
        return None;
    }
    funs.push(Some(Fun { name: format!("lane_of_{}", funs.len()), params, outs: vec![t], body: Block { stmts: vec![], end: End::Yield(vec![le]) }, what: format!("{} (one item)", what) }));
    let lane = funs.len() - 1;
    let mut var = |t: Ty| {
        tys.push(t);
        (tys.len() - 1) as u32
    };
    let (r, ys) = (var(Ty::L), var(Ty::L));
    let mut end = HashMap::new();
    end.insert(a, Ex::App(P::LNew, vec![]));
    end.insert(b, Ex::App(P::LCat, vec![Ex::Var(b), Ex::Var(ys)]));
    let mut blk = ends(sh, &end);
    blk.stmts = vec![
        Stmt::Let(r, Ty::L, Ex::App(P::LRevCat, vec![Ex::App(P::LNew, vec![]), Ex::Var(a)])),
        Stmt::Map { f: lane, xs: Ex::Var(r), args: inv.iter().map(|p| Ex::Var(*p)).collect(), outs: vec![(ys, Ty::L)] },
    ];
    Some(blk)
}

/// Every function that is such a loop; how many there were.
pub fn run(funs: &mut Vec<Option<Fun>>, tys: &mut Vec<Ty>) -> usize {
    let mut n = 0;
    for i in 0..funs.len() {
        let Some(f) = &funs[i] else { continue };
        let Some(sh) = shape(i, f) else { continue };
        let what = f.what.clone();
        if let Some(b) = drain(&sh).or_else(|| spill(&sh)).or_else(|| mapdrain(&sh, funs, tys, &what)) {
            let f = funs[i].as_mut().unwrap();
            f.body = b;
            f.what = format!("{} (each item moved at once)", f.what);
            n += 1;
        }
    }
    n
}
