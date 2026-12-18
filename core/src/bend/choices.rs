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

// The emitted-code limit and the amount of speculative work are independent.
const BASE_KERNELS: usize = 4;
const MAX_KERNELS: usize = 8;
const MAX_PATHS: usize = 64;

// Keep the original allowance for complex maps. Beyond it, admit only
// simple numeric loops under a per-map text estimate calibrated on x86-64.
// Charge after sharing and deduplication, before committing any SSA IDs.
fn fits_expansion(kernels: &[Block]) -> bool {
    const TEXT_BUDGET: usize = 2048;
    const LOOP: usize = 200;
    const OP: usize = 48;

    fn cost(expr: &Ex) -> Option<usize> {
        match expr {
            Ex::Num(_) | Ex::Var(_) => Some(0),
            Ex::App(p, args) => {
                let base = match p {
                    P::VNum | P::VN => 0,
                    P::Add | P::Sub | P::Mul => OP,
                    _ => return None,
                };
                args.iter()
                    .try_fold(base, |sum, arg| Some(sum + cost(arg)?))
            }
            _ => None,
        }
    }

    if kernels.len() <= BASE_KERNELS {
        return true;
    }
    let mut text = kernels.len() * LOOP;
    for block in kernels {
        let End::Yield(results) = &block.end else {
            return false;
        };
        for stmt in &block.stmts {
            let Stmt::Let(_, Ty::F, expr) = stmt else {
                return false;
            };
            let Some(bytes) = cost(expr) else {
                return false;
            };
            text += bytes;
        }
        for expr in results {
            let Some(bytes) = cost(expr) else {
                return false;
            };
            text += bytes;
        }
    }
    kernels.len() <= MAX_KERNELS && text <= TEXT_BUDGET
}

// Compare straight-line SSA blocks in execution order. Parameter IDs are
// shared across paths. Only local definitions may have different names.
fn equivalent(a: &Block, b: &Block) -> bool {
    let (End::Yield(x), End::Yield(y)) = (&a.end, &b.end) else {
        return false;
    };
    if a.stmts.len() != b.stmts.len() || x.len() != y.len() {
        return false;
    }
    let mut names = HashMap::new();
    for (l, r) in a.stmts.iter().zip(&b.stmts) {
        let (Stmt::Let(u, t, lhs), Stmt::Let(v, s, rhs)) = (l, r) else {
            return false;
        };
        if t != s || !same(lhs, rhs, &names) {
            return false;
        }
        names.insert(*v, *u);
    }
    x.iter().zip(y).all(|(l, r)| same(l, r, &names))
}

// Prediction compares script fragments as text, including numeric words.
// Only a direct capture or its exact numeric formatting is invariant here.
fn word_test(args: &[Ex]) -> Option<((u32, Ty), &std::rc::Rc<str>)> {
    let [input, Ex::Str(word)] = args else {
        return None;
    };
    let param = match input {
        Ex::Var(v) => (*v, Ty::S),
        Ex::App(P::Fmt, args) => {
            let [Ex::Var(v)] = args.as_slice() else {
                return None;
            };
            (*v, Ty::F)
        }
        _ => return None,
    };
    Some((param, word))
}

fn same_guard(a: &Ex, b: &Ex) -> bool {
    match (a, b) {
        (Ex::Var(x), Ex::Var(y)) => x == y,
        (Ex::App(P::NEq, _), Ex::App(P::NEq, _)) => same(a, b, &HashMap::new()),
        (Ex::App(P::SEq, x), Ex::App(P::SEq, y)) => {
            matches!((word_test(x),word_test(y)),(Some(a),Some(b)) if a == b)
        }
        _ => false,
    }
}

// Keep special constants available to strength reduction and folding.
// Only vary a direct operand of arithmetic on a nonliteral value.
fn coefficient(op: P, n: f64) -> bool {
    n.is_finite()
        && n != 0.0
        && match op {
            P::Add | P::Sub => true,
            P::Mul => !matches!(n.abs(), 1.0 | 2.0),
            _ => false,
        }
}

const MAX_COEFFICIENTS: usize = 4;

struct Coefficients {
    base: u32,
    values: Vec<Ex>,
}

// Numeric selectors are compared by exact literal bits and ordered tests.
fn same_selection(a: &Ex, b: &Ex) -> bool {
    match (a, b) {
        (Ex::App(P::If, a), Ex::App(P::If, b)) => {
            same_guard(&a[0], &b[0]) && same_selection(&a[1], &b[1]) && same_selection(&a[2], &b[2])
        }
        (Ex::Num(a), Ex::Num(b)) => a.to_bits() == b.to_bits(),
        _ => false,
    }
}

impl Coefficients {
    fn merge(&mut self, guard: &Ex, yes: &Block, no: &Block) -> Option<Block> {
        self.merge_chain(std::slice::from_ref(guard), &[yes, no])
    }

    // Align all leaves before assigning any host bindings. A failed attempt
    // leaves both the capture budget and the original decision tree intact.
    fn merge_chain(&mut self, guards: &[Ex], arms: &[&Block]) -> Option<Block> {
        let mut merged = (*arms.first()?).clone();
        if arms.len() != guards.len() + 1
            || arms.iter().any(|b| b.stmts.len() != merged.stmts.len())
        {
            return None;
        }
        let mut names = vec![HashMap::new(); guards.len()];
        let mut pending = Vec::new();
        for (pos, stmt) in merged.stmts.iter_mut().enumerate() {
            let Stmt::Let(x, ty @ (Ty::F | Ty::B), lhs) = stmt else {
                return None;
            };
            let mut varying = None;
            for (arm, renames) in arms[1..].iter().zip(&mut names) {
                let Stmt::Let(y, other, rhs) = &arm.stmts[pos] else {
                    return None;
                };
                if ty != other {
                    return None;
                }
                if !same(lhs, rhs, renames) {
                    let (Ex::App(p, l), Ex::App(q, r)) = (&*lhs, rhs) else {
                        return None;
                    };
                    if p != q || l.len() != 2 || r.len() != 2 {
                        return None;
                    }
                    let i = usize::from(same(&l[0], &r[0], renames));
                    if varying.is_some_and(|prev| prev != i)
                        || !same(&l[1 - i], &r[1 - i], renames)
                        || matches!(l[1 - i], Ex::Num(_))
                    {
                        return None;
                    }
                    varying = Some(i);
                }
                renames.insert(*y, *x);
            }
            if let Some(i) = varying {
                let literal = |arm: &Block| {
                    let Stmt::Let(_, _, Ex::App(p, args)) = &arm.stmts[pos] else {
                        return None;
                    };
                    let Ex::Num(n) = args[i] else { return None };
                    coefficient(*p, n).then_some(Ex::Num(n))
                };
                let mut selection = literal(arms.last()?)?;
                for (guard, arm) in guards.iter().zip(arms).rev() {
                    selection = Ex::App(P::If, vec![guard.clone(), literal(arm)?, selection]);
                }
                let index = self
                    .values
                    .iter()
                    .chain(&pending)
                    .position(|old| same_selection(old, &selection))
                    .unwrap_or_else(|| {
                        pending.push(selection);
                        self.values.len() + pending.len() - 1
                    });
                if index >= MAX_COEFFICIENTS {
                    return None;
                }
                let Ex::App(_, left) = lhs else { return None };
                left[i] = Ex::Var(self.base + index as u32);
            }
        }
        let End::Yield(a) = &merged.end else {
            return None;
        };
        for (arm, renames) in arms[1..].iter().zip(names) {
            let End::Yield(b) = &arm.end else { return None };
            if a.len() != b.len() || !a.iter().zip(b).all(|(x, y)| same(x, y, &renames)) {
                return None;
            }
        }
        self.values.extend(pending);
        Some(merged)
    }
}

enum Plan {
    Kernel(usize),
    Choice(Ex, Box<Plan>, Box<Plan>),
}

impl Plan {
    fn matches(&self, other: &Self) -> bool {
        match (self, other) {
            (Self::Kernel(a), Self::Kernel(b)) => a == b,
            (Self::Choice(a, t, e), Self::Choice(b, u, v)) => {
                same_guard(a, b) && t.matches(u) && e.matches(v)
            }
            _ => false,
        }
    }

    fn leaves(&self) -> usize {
        match self {
            Self::Kernel(_) => 1,
            Self::Choice(_, t, e) => t.leaves() + e.leaves(),
        }
    }

    // A kernel reached from unrelated branches should have one map site.
    // Evaluate the original decisions once, then dispatch on a small exact ID.
    fn selector(self) -> Ex {
        match self {
            Self::Kernel(i) => Ex::Num(i as f64),
            Self::Choice(c, t, e) => Ex::App(P::If, vec![c, t.selector(), e.selector()]),
        }
    }
}

struct Planner<'a> {
    lane: &'a Fun,
    args: &'a [Ex],
    prefix: &'a [Stmt],
    coefficients: Coefficients,
    splits: usize,
    kernels: Vec<Block>,
    path: Vec<(Ex, bool)>,
}

impl Planner<'_> {
    fn plan(&mut self, body: Block) -> Option<Plan> {
        if body
            .stmts
            .iter()
            .all(|s| matches!(s, Stmt::Let(_, Ty::F | Ty::B, _)))
        {
            // A repeated text capture can feed another split, but must
            // disappear from the final numeric lane.
            let reads = free_vars(&body.stmts, &body.end);
            if !matches!(body.end, End::Yield(_))
                || self
                    .lane
                    .params
                    .iter()
                    .any(|(v, t)| *t == Ty::S && reads.contains(v))
            {
                return None;
            }
            if let Some(id) = self.kernels.iter().position(|b| equivalent(b, &body)) {
                return Some(Plan::Kernel(id));
            }
            let id = self.kernels.len();
            if id == MAX_KERNELS {
                return None;
            }
            self.kernels.push(body);
            return Some(Plan::Kernel(id));
        }
        self.splits = self.splits.checked_sub(1)?;
        let (c, yes, no) = self.split(&body)?;
        let Some(no) = no else { return self.plan(yes) };
        self.path.push((c.clone(), true));
        let t = self.plan(yes)?;
        self.path.last_mut()?.1 = false;
        let e = self.plan(no)?;
        self.path.pop();
        if t.matches(&e) {
            return Some(t);
        }
        Some(Plan::Choice(c, Box::new(t), Box::new(e)))
    }

    // Peel the first fixed choice and splice the continuation into each arm.
    // A known guard or two compatible arms need only one continuation.
    fn split(&mut self, body: &Block) -> Option<(Ex, Block, Option<Block>)> {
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
        let (param, word) = word_test(cmp)?;
        // args omits the last parameter (the element), so it cannot be lifted.
        let (Ex::Var(source), _) = self
            .args
            .iter()
            .zip(&self.lane.params)
            .find(|(_, p)| **p == param)?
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
            let reads = free_vars(&stmts, &body.end);
            if reads.contains(flag) {
                return None;
            }
            Some(Block {
                stmts,
                end: body.end.clone(),
            })
        };
        let (guard, reverse) = host_guard(self.prefix, *source, param.1, word);
        let (yes, no) = if reverse { (e, t) } else { (t, e) };
        if let Some((_, taken)) = self.path.iter().find(|(g, _)| same_guard(g, &guard)) {
            return Some((guard, arm(if *taken { yes } else { no })?, None));
        }
        // A predicted word with N spellings is a chain of N-1 tests.
        // Only absorb a tail that returns the nested branch outputs verbatim.
        if !reverse && self.splits > 0 {
            let mut tail = no;
            let mut guards = vec![guard.clone()];
            let mut arms = vec![yes];
            while guards.len() <= self.splits {
                let [Stmt::Let(id, Ty::B, Ex::App(P::SEq, args)), Stmt::Branch {
                    c: Ex::Var(test),
                    t,
                    e,
                    outs,
                }] = tail.stmts.as_slice()
                else {
                    break;
                };
                let End::Yield(values) = &tail.end else { break };
                let Some((input, spelling)) = word_test(args) else {
                    break;
                };
                if id != test
                    || input != param
                    || values.len() != outs.len()
                    || !values
                        .iter()
                        .zip(outs)
                        .all(|(v, (o, _))| matches!(v, Ex::Var(x) if x == o))
                {
                    break;
                }
                let (next, inverted) = host_guard(self.prefix, *source, param.1, spelling);
                if inverted {
                    break;
                }
                guards.push(next);
                arms.push(t);
                tail = e;
            }
            if guards.len() > 1 {
                arms.push(tail);
                if let Some(shared) = self.coefficients.merge_chain(&guards, &arms) {
                    self.splits -= guards.len() - 1;
                    return Some((guard, arm(&shared)?, None));
                }
            }
        }
        if let Some(shared) = self.coefficients.merge(&guard, yes, no) {
            return Some((guard, arm(&shared)?, None));
        }
        Some((guard, arm(yes)?, Some(arm(no)?)))
    }
}

fn host_guard(prefix: &[Stmt], source: u32, ty: Ty, word: &std::rc::Rc<str>) -> (Ex, bool) {
    // Compare the rendered spelling, never a reparsed approximation.
    let matches_word = |value: &Ex| match (ty, value) {
        (Ty::S, Ex::Str(x)) => Some(x == word),
        (Ty::F, Ex::Num(x)) => Some(crate::rt::fmt_num(*x) == word.as_ref()),
        _ => None,
    };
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
        let Some(k) = outs.iter().position(|o| o.0 == source) else {
            continue;
        };
        if let (End::Yield(a), End::Yield(b)) = (&t.end, &e.end) {
            if let (Some(x), Some(y)) = (
                a.get(k).and_then(matches_word),
                b.get(k).and_then(matches_word),
            ) {
                if x != y {
                    return (Ex::Var(*c), y);
                }
            }
        }
        break;
    }
    // Finite canonical spellings round-trip exactly. Numeric equality
    // also agrees with fmt_num for the two signs of zero.
    if ty == Ty::F {
        if let Some(n) = crate::rt::canon_num(word).filter(|n| n.is_finite()) {
            return (Ex::App(P::NEq, vec![Ex::Var(source), Ex::Num(n)]), false);
        }
    }
    let mut input = Ex::Var(source);
    if ty == Ty::F {
        input = Ex::App(P::Fmt, vec![input]);
    }
    (Ex::App(P::SEq, vec![input, Ex::Str(word.clone())]), false)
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
    fn map(&mut self, s: &Stmt, prefix: &mut Vec<Stmt>) -> Option<Stmt> {
        let Stmt::Map { f, xs, args, outs } = s else {
            return None;
        };
        let lane = self.funs[*f].as_ref()?;
        if args.is_empty()
            || lane.params.len() != args.len() + 1
            || lane.outs.len() != 1
            || !lane
                .body
                .stmts
                .iter()
                .any(|s| matches!(s, Stmt::Branch { .. }))
        {
            return None;
        }
        let mut planner = Planner {
            lane,
            args,
            prefix,
            kernels: Vec::new(),
            path: Vec::new(),
            coefficients: Coefficients {
                base: self.tys.len() as u32,
                values: Vec::new(),
            },
            splits: MAX_PATHS - 1,
        };
        let mut tree = planner.plan(lane.body.clone())?;
        if !fits_expansion(&planner.kernels) {
            return None;
        }
        let mut kernels: Vec<_> = planner.kernels.into_iter().map(Some).collect();
        let mut args = args.clone();
        for selection in planner.coefficients.values {
            let id = self.fresh(Ty::F);
            prefix.push(Stmt::Let(id, Ty::F, selection));
            args.push(Ex::Var(id));
        }
        if tree.leaves() > kernels.len() {
            let tag = self.fresh(Ty::F);
            prefix.push(Stmt::Let(tag, Ty::F, tree.selector()));
            let last = kernels.len() - 1;
            tree = Plan::Kernel(last);
            for i in (0..last).rev() {
                let test = Ex::App(P::NEq, vec![Ex::Var(tag), Ex::Num(i as f64)]);
                tree = Plan::Choice(test, Box::new(Plan::Kernel(i)), Box::new(tree));
            }
        }
        self.lifted = true;
        Some(self.emit(tree, *f, xs, &args, outs.clone(), &mut kernels))
    }

    fn emit(
        &mut self,
        tree: Plan,
        f: usize,
        xs: &Ex,
        args: &[Ex],
        outs: Vec<(u32, Ty)>,
        kernels: &mut [Option<Block>],
    ) -> Stmt {
        match tree {
            Plan::Choice(c, yes, no) => {
                let mut arm = |child| {
                    let outputs: Vec<_> = outs.iter().map(|&(_, t)| (self.fresh(t), t)).collect();
                    let end = End::Yield(outputs.iter().map(|o| Ex::Var(o.0)).collect());
                    Block {
                        stmts: vec![self.emit(child, f, xs, args, outputs, kernels)],
                        end,
                    }
                };
                Stmt::Branch {
                    c,
                    t: arm(*yes),
                    e: arm(*no),
                    outs,
                }
            }
            Plan::Kernel(i) => {
                let mut body = kernels[i].take().expect("one map site per kernel");
                let lane = self.funs[f].as_ref().unwrap();
                let mut defs = lane.params.clone();
                // Captures precede the element. Rename provisional IDs along
                // with the original parameters when creating this function.
                let element = defs.pop().unwrap();
                for arg in &args[defs.len()..] {
                    let Ex::Var(id) = arg else { unreachable!() };
                    defs.push((*id, Ty::F));
                }
                defs.push(element);
                let results = lane.outs.clone();
                let what = lane.what.clone();
                let mut names = HashMap::new();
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
                    outs: results,
                    body,
                    what,
                }));
                if let Some(&at) = self.sites.get(&f) {
                    self.sites.insert(id, at);
                }
                Stmt::Map {
                    f: id,
                    xs: xs.clone(),
                    args: args.to_vec(),
                    outs,
                }
            }
        }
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
                    if let Some(replacement) = self.map(&s, &mut out) {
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

// A lane may choose two different words and use them only inside
// disjoint subtrees. Carry the original boolean into those subtrees,
// swapping the consuming arms if they ask about the second spelling.
// Only SSA variables can be reused, so no condition is re-evaluated.
fn nested_words(
    body: &mut Block,
    words: &mut HashMap<u32, (u32, std::rc::Rc<str>, std::rc::Rc<str>)>,
) -> bool {
    let mut changed = false;
    let mut guards = HashMap::new();
    let mut local = Vec::new();
    for stmt in &mut body.stmts {
        match stmt {
            Stmt::Let(id, Ty::B, Ex::App(P::SEq, args)) => {
                let [Ex::Var(v), Ex::Str(k)] = args.as_slice() else {
                    continue;
                };
                if let Some((flag, a, b)) = words.get(v) {
                    if k == a || k == b {
                        guards.insert(*id, (*flag, k == b));
                    }
                }
            }
            Stmt::Branch {
                c: Ex::Var(flag),
                t,
                e,
                outs,
            } => {
                if let Some(&(source, reverse)) = guards.get(flag) {
                    if reverse {
                        std::mem::swap(t, e);
                    }
                    *flag = source;
                    changed = true;
                }
                changed |= nested_words(t, words);
                changed |= nested_words(e, words);
                if !t.stmts.is_empty() || !e.stmts.is_empty() {
                    continue;
                }
                let (End::Yield(a), End::Yield(b)) = (&t.end, &e.end) else {
                    continue;
                };
                for ((&(id, ty), left), right) in outs.iter().zip(a).zip(b) {
                    if let (Ty::S, Ex::Str(x), Ex::Str(y)) = (ty, left, right) {
                        if x != y {
                            words.insert(id, (*flag, x.clone(), y.clone()));
                            local.push(id);
                        }
                    }
                }
            }
            _ => {}
        }
    }
    for id in local {
        words.remove(&id);
    }
    changed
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
            pass.lifted |= nested_words(&mut f.body, &mut HashMap::new());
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

#[cfg(test)]
mod tests {
    use super::*;

    fn add(id: u32, x: Ex, y: Ex) -> Block {
        Block {
            stmts: vec![Stmt::Let(id, Ty::F, Ex::App(P::Add, vec![x, y]))],
            end: End::Yield(vec![Ex::Var(id)]),
        }
    }

    #[test]
    fn only_local_names_can_change() {
        let a = add(3, Ex::Var(0), Ex::Var(1));
        let mut b = add(4, Ex::Var(0), Ex::Var(1));
        assert!(equivalent(&a, &b));
        assert!(!equivalent(&a, &add(4, Ex::Var(1), Ex::Var(0))));
        assert!(!equivalent(&a, &add(4, Ex::Var(0), Ex::Var(2))));
        b.end = End::Yield(vec![Ex::Var(0)]);
        assert!(!equivalent(&a, &b));
    }

    #[test]
    fn constants_match_by_bits() {
        let lane = |n| add(1, Ex::Var(0), Ex::Num(n));
        let nan = f64::from_bits(0x7ff8_0000_0000_0001);
        assert!(equivalent(&lane(nan), &lane(nan)));
        assert!(!equivalent(
            &lane(nan),
            &lane(f64::from_bits(nan.to_bits() + 1))
        ));
        assert!(!equivalent(&lane(0.0), &lane(-0.0)));
    }

    #[test]
    fn repeated_text_tests_require_the_same_source_and_word() {
        let guard = |v, word: &str| Ex::App(P::SEq, vec![Ex::Var(v), Ex::Str(word.into())]);
        assert!(same_guard(&guard(1, "+"), &guard(1, "+")));
        assert!(!same_guard(&guard(1, "+"), &guard(2, "+")));
        assert!(!same_guard(&guard(1, "+"), &guard(1, "*")));
    }
    #[test]
    fn expansion_prices_nested_arithmetic_and_rejects_unmeasured_ops() {
        let simple = add(1, Ex::Var(0), Ex::Num(3.0));
        let nested = add(
            1,
            Ex::App(P::Mul, vec![Ex::Var(0), Ex::Num(2.0)]),
            Ex::Num(3.0),
        );
        let unknown = add(
            1,
            Ex::App(P::Div, vec![Ex::Var(0), Ex::Num(3.0)]),
            Ex::Num(3.0),
        );
        assert!(fits_expansion(&vec![simple.clone(); 8]));
        assert!(!fits_expansion(&vec![simple; 9]));
        assert!(fits_expansion(&vec![nested.clone(); 6]));
        assert!(!fits_expansion(&vec![nested; 7]));
        assert!(fits_expansion(&vec![unknown.clone(); 4]));
        assert!(!fits_expansion(&vec![unknown; 5]));
    }

    #[test]
    fn coefficient_limits_and_reuse_are_transactional() {
        let mut params = Coefficients {
            base: 100,
            values: Vec::new(),
        };
        let a = add(1, Ex::Var(0), Ex::Num(3.0));
        let mut b = add(2, Ex::Var(0), Ex::Num(5.0));
        b.end = End::Yield(vec![Ex::Var(0)]);
        assert!(params.merge(&Ex::Var(3), &a, &b).is_none());
        assert!(params.values.is_empty());
        b.end = End::Yield(vec![Ex::Var(2)]);
        for i in 0..MAX_COEFFICIENTS {
            assert!(params.merge(&Ex::Var(3 + i as u32), &a, &b).is_some());
        }
        assert!(params.merge(&Ex::Var(99), &a, &b).is_none());
        let merged = params.merge(&Ex::Var(3), &a, &b).unwrap();
        assert!(equivalent(&merged, &add(1, Ex::Var(0), Ex::Var(100))));
        assert_eq!(params.values.len(), MAX_COEFFICIENTS);
    }

    #[test]
    fn preserve_special_arithmetic_literals() {
        for n in [0.0, -0.0, f64::INFINITY, f64::NAN] {
            assert!(!coefficient(P::Add, n));
            assert!(!coefficient(P::Mul, n));
        }
        for n in [1.0, -1.0, 2.0, -2.0] {
            assert!(!coefficient(P::Mul, n));
        }
        assert!(!coefficient(P::Div, 3.0));
        let mut params = Coefficients {
            base: 100,
            values: Vec::new(),
        };
        let sub = |n| Block {
            stmts: vec![Stmt::Let(1, Ty::F, Ex::App(P::Sub, vec![n, Ex::Var(0)]))],
            end: End::Yield(vec![Ex::Var(1)]),
        };
        let a = f64::from_bits(3.0f64.to_bits() + 1);
        let merged = params
            .merge(&Ex::Var(2), &sub(Ex::Num(a)), &sub(Ex::Num(3.0)))
            .unwrap();
        assert!(equivalent(&merged, &sub(Ex::Var(100))));
        assert!(same_selection(
            &params.values[0],
            &Ex::App(P::If, vec![Ex::Var(2), Ex::Num(a), Ex::Num(3.0)])
        ));
    }
    #[test]
    fn numeric_guards_use_the_printed_word() {
        let literal = |x| Block {
            stmts: vec![],
            end: End::Yield(vec![Ex::Num(x)]),
        };
        let outer = [Stmt::Branch {
            c: Ex::Var(0),
            t: literal(-0.0),
            e: literal(3.0),
            outs: vec![(1, Ty::F)],
        }];
        assert!(matches!(
            host_guard(&outer, 1, Ty::F, &"0".into()),
            (Ex::Var(0), false)
        ));
        assert!(matches!(
            host_guard(&outer, 1, Ty::F, &"3".into()),
            (Ex::Var(0), true)
        ));
        let (test, _) = host_guard(&outer, 1, Ty::F, &"03".into());
        assert!(matches!(&test, Ex::App(P::SEq, args) if matches!(&args[0],Ex::App(P::Fmt,_))));
        assert!(same_guard(&test, &test));
        assert!(!same_guard(
            &test,
            &host_guard(&[], 1, Ty::S, &"03".into()).0
        ));
        assert!(!same_guard(
            &test,
            &host_guard(&[], 2, Ty::F, &"03".into()).0
        ));
        assert!(word_test(&[Ex::App(P::Fmt, vec![Ex::Num(3.0)]), Ex::Str("3".into())]).is_none());
    }
}
