//! A fork whose list goes only into the next fork over it: item i of the list is made by lane
//! i of the first and read only by lane i of the second, so the two are one fork whose lane
//! runs the first lane and then the second on its value. The list between them is never made.

use super::ir::*;
use std::collections::HashMap;

/// The vars an expression reads; a list's length is counted apart, under the var's complement
/// (`!v`), since a fork's list has its input's length.
fn ex_uses(e: &Ex, n: &mut HashMap<u32, usize>) {
    match e {
        Ex::App(P::LLen, xs) if matches!(xs.as_slice(), [Ex::Var(_)]) => {
            if let [Ex::Var(v)] = xs.as_slice() {
                *n.entry(!*v).or_insert(0) += 1;
            }
        }
        Ex::Var(v) => *n.entry(*v).or_insert(0) += 1,
        Ex::App(_, xs) => xs.iter().for_each(|x| ex_uses(x, n)),
        _ => {}
    }
}

/// Each length of `y` read as the length of `x`.
fn ex_len(e: &mut Ex, y: u32, x: u32) {
    match e {
        Ex::App(P::LLen, xs) if matches!(xs.as_slice(), [Ex::Var(v)] if *v == y) => xs[0] = Ex::Var(x),
        Ex::App(_, xs) => xs.iter_mut().for_each(|a| ex_len(a, y, x)),
        _ => {}
    }
}

fn block_len(b: &mut Block, y: u32, x: u32) {
    for s in b.stmts.iter_mut() {
        match s {
            Stmt::Let(_, _, e) | Stmt::Write(e) => ex_len(e, y, x),
            Stmt::Fx(_, a, c, _) => {
                ex_len(a, y, x);
                ex_len(c, y, x);
            }
            Stmt::Call { args, .. } => args.iter_mut().for_each(|a| ex_len(a, y, x)),
            Stmt::Map { xs, args, .. } => {
                ex_len(xs, y, x);
                args.iter_mut().for_each(|a| ex_len(a, y, x));
            }
            Stmt::Branch { c, t, e, .. } => {
                ex_len(c, y, x);
                block_len(t, y, x);
                block_len(e, y, x);
            }
            Stmt::Par { calls } => calls.iter_mut().for_each(|(_, a, _)| a.iter_mut().for_each(|e| ex_len(e, y, x))),
            Stmt::Spawn { body, .. } => block_len(body, y, x),
            Stmt::ReadLine(..) | Stmt::Args(..) | Stmt::Join { .. } => {}
        }
    }
    match &mut b.end {
        End::Yield(xs) => xs.iter_mut().for_each(|e| ex_len(e, y, x)),
        End::Exit(e) | End::Fail(e) => ex_len(e, y, x),
        End::Never => {}
    }
}

fn stmt_uses(s: &Stmt, n: &mut HashMap<u32, usize>) {
    match s {
        Stmt::Let(_, _, e) | Stmt::Write(e) => ex_uses(e, n),
        Stmt::Fx(_, a, b, _) => {
            ex_uses(a, n);
            ex_uses(b, n);
        }
        Stmt::Call { args, .. } => args.iter().for_each(|x| ex_uses(x, n)),
        Stmt::Map { xs, args, .. } => {
            ex_uses(xs, n);
            args.iter().for_each(|x| ex_uses(x, n));
        }
        Stmt::Branch { c, t, e, .. } => {
            ex_uses(c, n);
            block_uses(t, n);
            block_uses(e, n);
        }
        Stmt::Par { calls } => calls.iter().for_each(|(_, a, _)| a.iter().for_each(|x| ex_uses(x, n))),
        Stmt::Spawn { body, .. } => block_uses(body, n),
        Stmt::ReadLine(..) | Stmt::Args(..) | Stmt::Join { .. } => {}
    }
}

fn block_uses(b: &Block, n: &mut HashMap<u32, usize>) {
    for s in &b.stmts {
        stmt_uses(s, n);
    }
    match &b.end {
        End::Yield(xs) => xs.iter().for_each(|x| ex_uses(x, n)),
        End::Exit(e) | End::Fail(e) => ex_uses(e, n),
        End::Never => {}
    }
}

/// Functions with an effect, or calling one.
fn effects(funs: &[Option<Fun>]) -> Vec<bool> {
    fn bio(b: &Block, io: &[bool]) -> bool {
        matches!(b.end, End::Exit(_) | End::Fail(_)) || b.stmts.iter().any(|s| sio(s, io))
    }
    fn sio(s: &Stmt, io: &[bool]) -> bool {
        match s {
            Stmt::Let(..) => false,
            Stmt::Call { f, .. } | Stmt::Map { f, .. } => io[*f],
            Stmt::Branch { t, e, .. } => bio(t, io) || bio(e, io),
            Stmt::Par { calls } => calls.iter().any(|c| io[c.0]),
            _ => true,
        }
    }
    let mut io = vec![false; funs.len()];
    loop {
        let mut ch = false;
        for i in 0..funs.len() {
            if let Some(f) = &funs[i] {
                if !io[i] && bio(&f.body, &io) {
                    io[i] = true;
                    ch = true;
                }
            }
        }
        if !ch {
            return io;
        }
    }
}

/// Every expression of a block, its parts first, passed through f.
pub(super) fn block_ex(b: &mut Block, f: &mut dyn FnMut(&mut Ex)) {
    fn ex(e: &mut Ex, f: &mut dyn FnMut(&mut Ex)) {
        if let Ex::App(_, xs) = e {
            for x in xs.iter_mut() {
                ex(x, f);
            }
        }
        f(e);
    }
    for s in b.stmts.iter_mut() {
        match s {
            Stmt::Let(_, _, e) | Stmt::Write(e) => ex(e, f),
            Stmt::Fx(_, a, c, _) => {
                ex(a, f);
                ex(c, f);
            }
            Stmt::Call { args, .. } => args.iter_mut().for_each(|a| ex(a, f)),
            Stmt::Map { xs, args, .. } => {
                ex(xs, f);
                args.iter_mut().for_each(|a| ex(a, f));
            }
            Stmt::Branch { c, t, e, .. } => {
                ex(c, f);
                block_ex(t, f);
                block_ex(e, f);
            }
            Stmt::Par { calls } => calls.iter_mut().for_each(|(_, a, _)| a.iter_mut().for_each(|e| ex(e, f))),
            Stmt::Spawn { body, .. } => block_ex(body, f),
            Stmt::ReadLine(..) | Stmt::Args(..) | Stmt::Join { .. } => {}
        }
    }
    match &mut b.end {
        End::Yield(xs) => xs.iter_mut().for_each(|e| ex(e, f)),
        End::Exit(e) | End::Fail(e) => ex(e, f),
        End::Never => {}
    }
}

/// How many times each var is read as the list of an item read (`y k [l]`) or of an
/// item's being there.
fn gets(b: &Block, n: &mut HashMap<u32, usize>) {
    let mut b = b.clone();
    block_ex(&mut b, &mut |e| {
        if let Ex::App(P::LGet | P::LHas, a) = e {
            if let Ex::Var(v) = &a[0] {
                *n.entry(*v).or_insert(0) += 1;
            }
        }
    });
}

/// The vars an expression reads, each written as the expression given for it.
fn subst(e: &Ex, m: &HashMap<u32, Ex>) -> Option<Ex> {
    match e {
        Ex::Var(v) => m.get(v).cloned(),
        Ex::App(p, xs) => Some(Ex::App(*p, xs.iter().map(|x| subst(x, m)).collect::<Option<Vec<_>>>()?)),
        _ => Some(e.clone()),
    }
}

fn is_var(e: &Ex, v: u32) -> bool {
    matches!(e, Ex::Var(x) if *x == v)
}

/// e with each var bound in m written as its expression, other vars kept.
fn subst_or_keep(e: &Ex, m: &HashMap<u32, Ex>) -> Ex {
    match e {
        Ex::Var(v) => m.get(v).cloned().unwrap_or_else(|| e.clone()),
        Ex::App(p, xs) => Ex::App(*p, xs.iter().map(|x| subst_or_keep(x, m)).collect()),
        _ => e.clone(),
    }
}

/// e with each choice whose condition holds where it stands taken, and a number read back
/// from the value made of it read as the number.
fn simplify(e: &Ex, known: &mut Vec<String>) -> Ex {
    match e {
        Ex::App(P::If, a) => {
            let c = format!("{:?}", a[0]);
            if known.contains(&c) {
                return simplify(&a[1], known);
            }
            let cc = simplify(&a[0], known);
            known.push(c);
            let t = simplify(&a[1], known);
            known.pop();
            let f = simplify(&a[2], known);
            Ex::App(P::If, vec![cc, t, f])
        }
        Ex::App(P::VNum, a) => match simplify(&a[0], known) {
            Ex::App(P::VN, b) => b[0].clone(),
            x => Ex::App(P::VNum, vec![x]),
        },
        Ex::App(p, xs) => Ex::App(*p, xs.iter().map(|x| simplify(x, known)).collect()),
        _ => e.clone(),
    }
}

fn size(e: &Ex) -> usize {
    match e {
        Ex::App(_, xs) => 1 + xs.iter().map(size).sum::<usize>(),
        _ => 1,
    }
}

/// The largest expression an item read becomes.
const SIZE: usize = 400;

/// The most items of a fork's list read one at a time for the fork to be left out.
const PICKS: usize = 8;

struct Fuse<'a> {
    funs: &'a mut Vec<Option<Fun>>,
    tys: &'a mut Vec<Ty>,
    io: Vec<bool>,
    uses: HashMap<u32, usize>,
    /// each lane made here, with the two lanes it runs
    made: Vec<(usize, usize, usize)>,
}

impl<'a> Fuse<'a> {
    fn var(&mut self, t: Ty) -> u32 {
        self.tys.push(t);
        (self.tys.len() - 1) as u32
    }

    /// A lane over one number, with every value it is given passed in.
    fn lane(&self, f: usize, args: &[Ex]) -> bool {
        match &self.funs[f] {
            Some(fun) => !self.io[f] && fun.params.len() == args.len() + 1,
            None => false,
        }
    }

    /// The fork that does a's lane and then b's on a's output `y`.
    fn join(&mut self, a: (usize, &Ex, &[Ex], &[(u32, Ty)]), b: (usize, &[Ex], &[(u32, Ty)]), y: usize) -> Stmt {
        let (fa, xs, aa, oa) = a;
        let (fb, ab, ob) = b;
        let (pa, outa, wa) = {
            let f = self.funs[fa].as_ref().unwrap();
            (f.params.clone(), f.outs.clone(), f.what.clone())
        };
        let (pb, outb, wb) = {
            let f = self.funs[fb].as_ref().unwrap();
            (f.params.clone(), f.outs.clone(), f.what.clone())
        };
        let mut params = Vec::new();
        let mut ca = Vec::new();
        for p in &pa[..pa.len() - 1] {
            let t = self.tys[p.0 as usize];
            let v = self.var(t);
            params.push((v, t));
            ca.push(Ex::Var(v));
        }
        let mut cb = Vec::new();
        for p in &pb[..pb.len() - 1] {
            let t = self.tys[p.0 as usize];
            let v = self.var(t);
            params.push((v, t));
            cb.push(Ex::Var(v));
        }
        let xt = self.tys[pa[pa.len() - 1].0 as usize];
        let x = self.var(xt);
        params.push((x, xt));
        ca.push(Ex::Var(x));
        let ra: Vec<(u32, Ty)> = outa.iter().map(|t| (self.var(*t), *t)).collect();
        cb.push(Ex::Var(ra[y].0));
        let rb: Vec<(u32, Ty)> = outb.iter().map(|t| (self.var(*t), *t)).collect();
        let mut yields: Vec<Ex> = ra.iter().enumerate().filter(|(j, _)| *j != y).map(|(_, r)| Ex::Var(r.0)).collect();
        yields.extend(rb.iter().map(|r| Ex::Var(r.0)));
        let mut outs: Vec<Ty> = outa.iter().enumerate().filter(|(j, _)| *j != y).map(|(_, t)| *t).collect();
        outs.extend(outb.iter().copied());
        let body = Block {
            stmts: vec![Stmt::Call { f: fa, args: ca, outs: ra }, Stmt::Call { f: fb, args: cb, outs: rb }],
            end: End::Yield(yields),
        };
        let name = format!("fuse_{}_{}", fa, fb);
        self.funs.push(Some(Fun { name, params, outs, body, what: format!("{} then {}", wa, wb) }));
        let fc = self.funs.len() - 1;
        self.io.push(false);
        self.made.push((fc, fa, fb));
        let mut args: Vec<Ex> = aa.to_vec();
        args.extend(ab.iter().cloned());
        let mut mouts: Vec<(u32, Ty)> = oa.iter().enumerate().filter(|(j, _)| *j != y).map(|(_, o)| *o).collect();
        mouts.extend(ob.iter().copied());
        Stmt::Map { f: fc, xs: xs.clone(), args, outs: mouts }
    }

    /// A fork whose one list is read only item by item, at most PICKS times, by a lane that is
    /// one expression: each read is the lane on that item of the input, and the fork goes.
    fn picks(&mut self, b: &mut Block) {
        let mut m = 0;
        while m < b.stmts.len() {
            // Only a single-output map can be picked. Counting reads walks
            // the entire subtree, so never do it for scalar statements.
            if !matches!(&b.stmts[m], Stmt::Map { outs, .. } if outs.len() == 1) {
                m += 1;
                continue;
            }
            // counted again after each fork left out: its own reads go with it
            let (mut gn, mut un) = (HashMap::new(), HashMap::new());
            gets(b, &mut gn);
            block_uses(b, &mut un);
            let Some((y, xs, args, ps, e, t)) = self.pick(&b.stmts[m], &gn, &un) else {
                m += 1;
                continue;
            };
            let item_f = self.tys[ps[ps.len() - 1].0 as usize] == Ty::F;
            let mut done = true;
            block_ex(b, &mut |x| {
                // an item is there where the input's item is
                if let Ex::App(P::LHas, a) = x {
                    if is_var(&a[0], y) {
                        a[0] = xs.clone();
                    }
                    return;
                }
                let Ex::App(P::LGet, a) = x else { return };
                if !is_var(&a[0], y) {
                    return;
                }
                let at = a[1].clone();
                let mut it = Ex::App(P::LGet, vec![xs.clone(), at.clone()]);
                if item_f {
                    it = Ex::App(P::VNum, vec![it]);
                }
                let mut mm: HashMap<u32, Ex> = ps[..ps.len() - 1].iter().zip(args.iter()).map(|(p, a)| (p.0, a.clone())).collect();
                mm.insert(ps[ps.len() - 1].0, it);
                let Some(v) = subst(&e, &mm) else {
                    done = false;
                    return;
                };
                // the item as a value, and the missing text past the input's end
                let v = match t {
                    Ty::F => Ex::App(P::VN, vec![v]),
                    Ty::S => Ex::App(P::VT, vec![v]),
                    _ => v,
                };
                let e = Ex::App(P::If, vec![Ex::App(P::LHas, vec![xs.clone(), at]), v, Ex::App(P::VT, vec![Ex::Str(std::rc::Rc::from("404"))])]);
                let e = simplify(&e, &mut Vec::new());
                if size(&e) > SIZE {
                    done = false;
                    return;
                }
                *x = e;
            });
            if !done {
                // a lane var with no value here: nothing was changed but what was read; left as it is
                m += 1;
                continue;
            }
            if let Ex::Var(x) = &xs {
                block_len(b, y, *x);
            }
            b.stmts.remove(m);
            block_ex(b, &mut |x| {
                if matches!(x, Ex::App(P::If, _)) {
                    *x = simplify(x, &mut Vec::new());
                }
            });
            m = 0;
        }
    }

    /// The parts of a fork `picks` can leave out.
    fn pick(&self, s: &Stmt, gn: &HashMap<u32, usize>, un: &HashMap<u32, usize>) -> Option<(u32, Ex, Vec<Ex>, Vec<(u32, Ty)>, Ex, Ty)> {
        let Stmt::Map { f, xs, args, outs } = s else { return None };
        let [(y, _)] = outs.as_slice() else { return None };
        let k = gn.get(y).copied().unwrap_or(0);
        if k == 0 || k > 2 * PICKS || un.get(y).copied().unwrap_or(0) != k || self.io[*f] {
            return None;
        }
        // lengths only of a list that can be named in their place
        if un.get(&!*y).copied().unwrap_or(0) > 0 && !matches!(xs, Ex::Var(_)) {
            return None;
        }
        let l = self.funs[*f].as_ref()?;
        let End::Yield(e) = &l.body.end else { return None };
        if e.len() != 1 || l.params.len() != args.len() + 1 {
            return None;
        }
        // a lane of lets and one value: the value with the lets written in
        let mut lets: HashMap<u32, Ex> = HashMap::new();
        for s in &l.body.stmts {
            let Stmt::Let(v, _, x) = s else { return None };
            let x = subst_or_keep(x, &lets);
            lets.insert(*v, x);
        }
        let e = vec![subst_or_keep(&e[0], &lets)];
        // the args are read again where each item is: only names and constants
        if args.iter().chain(std::iter::once(xs)).any(|a| !matches!(a, Ex::Var(_) | Ex::Num(_) | Ex::Str(_) | Ex::Bool(_))) {
            return None;
        }
        let t = super::drains::ty(&e[0], self.tys)?;
        if !matches!(t, Ty::F | Ty::V | Ty::S) {
            return None;
        }
        Some((*y, xs.clone(), args.clone(), l.params.clone(), e[0].clone(), t))
    }

    fn block(&mut self, b: &mut Block) {
        for s in b.stmts.iter_mut() {
            match s {
                Stmt::Branch { t, e, .. } => {
                    self.block(t);
                    self.block(e);
                }
                Stmt::Spawn { body, .. } => self.block(body),
                _ => {}
            }
        }
        self.picks(b);
        // until no fork in the block feeds a later one
        'again: loop {
            for m in 0..b.stmts.len() {
                let Stmt::Map { f: fa, xs, args: aa, outs: oa } = &b.stmts[m] else { continue };
                if !self.lane(*fa, aa) {
                    continue;
                }
                for p in m + 1..b.stmts.len() {
                    let Stmt::Map { f: fb, xs: Ex::Var(v), args: ab, outs: ob } = &b.stmts[p] else { continue };
                    let Some(y) = oa.iter().position(|o| o.0 == *v) else { continue };
                    if self.uses.get(v).copied().unwrap_or(0) != 1 || !self.lane(*fb, ab) {
                        continue;
                    }
                    // its length read elsewhere is the length of a's input, when that is a name
                    let lens = self.uses.get(&!*v).copied().unwrap_or(0);
                    let xv = if let Ex::Var(x) = xs { Some(*x) } else { None };
                    if lens > 0 && xv.is_none() {
                        continue;
                    }
                    // a's other lists are made where b is, so nothing between may read them
                    let mut between = HashMap::new();
                    for s in &b.stmts[m + 1..p] {
                        stmt_uses(s, &mut between);
                    }
                    if oa.iter().any(|o| between.contains_key(&o.0) || between.contains_key(&!o.0)) {
                        continue;
                    }
                    let (y_var, len_to) = (*v, xv.filter(|_| lens > 0));
                    let a = (*fa, &xs.clone(), &aa.clone()[..], &oa.clone()[..]);
                    let (fb, ab, ob) = (*fb, ab.clone(), ob.clone());
                    let c = self.join(a, (fb, &ab, &ob), y);
                    b.stmts[p] = c;
                    b.stmts.remove(m);
                    if let Some(x) = len_to {
                        block_len(b, y_var, x);
                        *self.uses.entry(!x).or_insert(0) += lens;
                    }
                    continue 'again;
                }
            }
            break;
        }
    }
}

/// Every block of the main and the functions; the lanes made, each with the two it runs.
pub fn run(main: &mut Block, funs: &mut Vec<Option<Fun>>, tys: &mut Vec<Ty>) -> Vec<(usize, usize, usize)> {
    let mut uses = HashMap::new();
    block_uses(main, &mut uses);
    for f in funs.iter().flatten() {
        block_uses(&f.body, &mut uses);
    }
    let io = effects(funs);
    let n = funs.len();
    let mut fu = Fuse { funs, tys, io, uses, made: Vec::new() };
    fu.block(main);
    for i in 0..n {
        if let Some(mut f) = fu.funs[i].take() {
            fu.block(&mut f.body);
            fu.funs[i] = Some(f);
        }
    }
    fu.made
}
