//! Share arithmetic across alternatives, then move invariant text choices
//! outside a numeric map. Run after liveness has exposed the lane's captures.
use super::{forkfuse::block_ex, ir::*};
use std::collections::HashMap;

// Compare SSA expressions modulo earlier paired bindings. In particular,
// +0.0 and -0.0 must not be conflated when a later operation reads the sign.
fn same(x: &Ex, y: &Ex, names: &HashMap<u32, u32>) -> bool {
    match (x, y) {
        (Ex::Var(a), Ex::Var(b)) => *a == *names.get(b).unwrap_or(b),
        (Ex::Num(a), Ex::Num(b)) => a.to_bits() == b.to_bits(),
        (Ex::Bool(a), Ex::Bool(b)) => a == b,
        (Ex::App(p, a), Ex::App(q, b)) => {
            p == q && a.len() == b.len() && a.iter().zip(b).all(|(x, y)| same(x, y, names))
        }
        _ => false,
    }
}

fn rename(b: &mut Block, names: &HashMap<u32, u32>) {
    block_ex(b, &mut |x| {
        if let Ex::Var(v) = x {
            if let Some(id) = names.get(v) {
                *v = *id;
            }
        }
    });
}

fn share(t: &mut Block, e: &mut Block, prefix: &mut Vec<Stmt>) {
    let mut names = HashMap::new();
    for (a, b) in t.stmts.iter().zip(&e.stmts) {
        let (Stmt::Let(x, tx, lhs), Stmt::Let(y, ty, rhs)) = (a, b) else {
            break;
        };
        if tx != ty || !matches!(tx, Ty::F | Ty::B) || !same(lhs, rhs, &names) {
            break;
        }
        names.insert(*y, *x);
    }
    if !names.is_empty() {
        prefix.extend(t.stmts.drain(..names.len()));
        e.stmts.drain(..names.len());
        rename(e, &names);
    }
}

// Only distribute a single straight-line numeric choice. Both arms must
// yield normally. No lane work is executed by the host, even for empty maps.
fn split(lane: &Fun, args: &[Ex], prefix: &[Stmt]) -> Option<(Ex, Block, Block)> {
    let body = &lane.body;
    if lane.params.len() != args.len() + 1 || lane.outs.len() != 1 {
        return None;
    }
    let i = body
        .stmts
        .iter()
        .position(|s| matches!(s, Stmt::Branch { .. }))?;
    let Stmt::Branch {
        c: Ex::Var(flag),
        t,
        e,
        outs,
    } = &body.stmts[i]
    else {
        return None;
    };
    let j = body.stmts[..i]
        .iter()
        .position(|s| matches!(s, Stmt::Let(v, _, _) if v == flag))?;
    let Stmt::Let(_, Ty::B, Ex::App(P::SEq, cmp)) = &body.stmts[j] else {
        return None;
    };
    let [Ex::Var(v), Ex::Str(word)] = cmp.as_slice() else {
        return None;
    };
    // args omits the last parameter (the element), so it cannot be lifted.
    let (Ex::Var(source), _) = args
        .iter()
        .zip(&lane.params)
        .find(|(_, p)| p.0 == *v && p.1 == Ty::S)?
    else {
        return None;
    };
    let arm = |b: &Block| {
        let End::Yield(values) = &b.end else {
            return None;
        };
        if values.len() != outs.len() {
            return None;
        }
        let mut stmts = body.stmts[..j].to_vec();
        stmts.extend_from_slice(&body.stmts[j + 1..i]);
        stmts.extend_from_slice(&b.stmts);
        stmts.extend(
            outs.iter()
                .zip(values)
                .map(|(&(x, ty), val)| Stmt::Let(x, ty, val.clone())),
        );
        stmts.extend_from_slice(&body.stmts[i + 1..]);
        if !stmts
            .iter()
            .all(|s| matches!(s, Stmt::Let(_, Ty::F | Ty::B, _)))
        {
            return None;
        }
        let reads = free_vars(&stmts, &body.end);
        if reads.contains(flag) || reads.contains(v) {
            return None;
        }
        Some(Block {
            stmts,
            end: body.end.clone(),
        })
    };
    let (mut yes, mut no) = (arm(t)?, arm(e)?);
    // If the outer branch selected two literals, reuse its boolean directly.
    for s in prefix.iter().rev() {
        let Stmt::Branch {
            c: Ex::Var(c),
            t,
            e,
            outs,
        } = s
        else {
            continue;
        };
        let Some(k) = outs.iter().position(|o| o.0 == *source) else {
            continue;
        };
        if let (End::Yield(a), End::Yield(b)) = (&t.end, &e.end) {
            if let (Some(Ex::Str(x)), Some(Ex::Str(y))) = (a.get(k), b.get(k)) {
                if (x == word) != (y == word) {
                    if y == word {
                        std::mem::swap(&mut yes, &mut no);
                    }
                    return Some((Ex::Var(*c), yes, no));
                }
            }
        }
        break;
    }
    Some((
        Ex::App(P::SEq, vec![Ex::Var(*source), Ex::Str(word.clone())]),
        yes,
        no,
    ))
}

struct Pass<'a> {
    funs: &'a mut Vec<Option<Fun>>,
    tys: &'a mut Vec<Ty>,
    sites: &'a mut HashMap<usize, u32>,
    lifted: bool,
}

impl Pass<'_> {
    fn fresh(&mut self, t: Ty) -> u32 {
        let id = self.tys.len() as u32;
        self.tys.push(t);
        id
    }
    fn map(&mut self, s: &Stmt, prefix: &[Stmt]) -> Option<Stmt> {
        let Stmt::Map { f, xs, args, outs } = s else {
            return None;
        };
        let lane = self.funs[*f].as_ref()?;
        let (c, yes, no) = split(lane, args, prefix)?;
        let params = lane.params.clone();
        let results = lane.outs.clone();
        let what = lane.what.clone();
        let mut emit = |mut body: Block| {
            let mut names = HashMap::new();
            let mut defs = params.clone();
            for (v, t) in &mut defs {
                let id = self.fresh(*t);
                names.insert(*v, id);
                *v = id;
            }
            for stmt in &mut body.stmts {
                let Stmt::Let(v, t, _) = stmt else {
                    unreachable!()
                };
                let id = self.fresh(*t);
                names.insert(*v, id);
                *v = id;
            }
            rename(&mut body, &names);
            let id = self.funs.len();
            self.funs.push(Some(Fun {
                name: format!("f{id}"),
                params: defs,
                outs: results.clone(),
                body,
                what: what.clone(),
            }));
            if let Some(&at) = self.sites.get(f) {
                self.sites.insert(id, at);
            }
            let outputs: Vec<_> = outs.iter().map(|&(_, t)| (self.fresh(t), t)).collect();
            let end = End::Yield(outputs.iter().map(|o| Ex::Var(o.0)).collect());
            Block {
                stmts: vec![Stmt::Map {
                    f: id,
                    xs: xs.clone(),
                    args: args.clone(),
                    outs: outputs,
                }],
                end,
            }
        };
        let (t, e) = (emit(yes), emit(no));
        self.lifted = true;
        Some(Stmt::Branch {
            c,
            t,
            e,
            outs: outs.clone(),
        })
    }
    fn block(&mut self, b: &mut Block) {
        let mut out = Vec::with_capacity(b.stmts.len());
        for mut s in b.stmts.drain(..) {
            match &mut s {
                Stmt::Branch { t, e, .. } => {
                    self.block(t);
                    self.block(e);
                    share(t, e, &mut out);
                }
                Stmt::Spawn { body, .. } => self.block(body),
                Stmt::Map { .. } => {
                    if let Some(replacement) = self.map(&s, &out) {
                        s = replacement;
                    }
                }
                _ => {}
            }
            out.push(s);
        }
        b.stmts = out;
    }
}

pub(super) fn run(
    main: &mut Block,
    funs: &mut Vec<Option<Fun>>,
    tys: &mut Vec<Ty>,
    sites: &mut HashMap<usize, u32>,
) {
    let mut pass = Pass {
        funs,
        tys,
        sites,
        lifted: false,
    };
    for i in 0..pass.funs.len() {
        if let Some(mut f) = pass.funs[i].take() {
            pass.block(&mut f.body);
            pass.funs[i] = Some(f);
        }
    }
    pass.block(main);
    if pass.lifted {
        // Drop dead selectors, captures and text construction before fusion.
        super::opt::run(pass.funs, main, pass.tys);
    }
}
