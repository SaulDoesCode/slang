//! Propagate immutable scalar facts in native IR, independently of effects.
//! Only the existing liveness pass may remove a statement. In particular,
//! learning a branch result never erases an effect in either arm.
use super::ir::*;
use std::collections::HashMap;

type Facts = HashMap<u32, Ex>;

fn same(a: &Ex, b: &Ex) -> bool {
    match (a, b) {
        (Ex::Num(x), Ex::Num(y)) => x.to_bits() == y.to_bits(),
        (Ex::Bool(x), Ex::Bool(y)) => x == y,
        _ => false,
    }
}

fn scalar(x: &Ex) -> bool {
    matches!(x, Ex::Num(n) if n.is_finite()) || matches!(x, Ex::Bool(_))
}

fn simplify(x: &mut Ex, facts: &Facts) {
    use Ex::*;
    if let Var(v) = x {
        if let Some(k) = facts.get(v) {
            *x = k.clone();
        }
        return;
    }
    let App(op, args) = x else { return };
    for arg in args.iter_mut() {
        simplify(arg, facts);
    }
    let value = match (op, args.as_slice()) {
        (P::Add, [Num(a), Num(b)]) => Num(a + b),
        (P::Sub, [Num(a), Num(b)]) => Num(a - b),
        (P::Mul, [Num(a), Num(b)]) => Num(a * b),
        (P::Div, [Num(a), Num(b)]) => Num(a / b),
        (P::Mod, [Num(a), Num(b)]) => Num(a.rem_euclid(*b)),
        (P::Lt, [Num(a), Num(b)]) => Bool(a < b),
        (P::Le, [Num(a), Num(b)]) => Bool(a <= b),
        (P::Gt, [Num(a), Num(b)]) => Bool(a > b),
        (P::Ge, [Num(a), Num(b)]) => Bool(a >= b),
        (P::NEq, [Num(a), Num(b)]) => Bool(a == b),
        (P::Not, [Bool(a)]) => Bool(!a),
        (P::And, [Bool(a), Bool(b)]) => Bool(*a && *b),
        (P::If, [Bool(c), a, b]) => if *c { a } else { b }.clone(),
        (P::If, [_, a, b]) if same(a, b) => a.clone(),
        _ => return,
    };
    if scalar(&value) {
        *x = value;
    }
}

fn bind(facts: &mut Facts, id: u32, value: &Ex) {
    if scalar(value) {
        facts.insert(id, value.clone());
    }
}

// Evaluate small straight-line callees with the known subset of arguments.
// No recursion, no interpretation of IO, and no inlining into the caller.
fn call(f: &Fun, args: &[Ex], outs: &[(u32, Ty)], facts: &mut Facts) {
    if f.body.stmts.len() > 32 || !args.iter().any(scalar) {
        return;
    }
    let End::Yield(results) = &f.body.end else {
        return;
    };
    let mut local = Facts::new();
    for ((id, _), x) in f.params.iter().zip(args) {
        bind(&mut local, *id, x);
    }
    for stmt in &f.body.stmts {
        let Stmt::Let(id, _, x) = stmt else { return };
        let mut value = x.clone();
        simplify(&mut value, &local);
        bind(&mut local, *id, &value);
    }
    for ((id, _), x) in outs.iter().zip(results) {
        let mut value = x.clone();
        simplify(&mut value, &local);
        bind(facts, *id, &value);
    }
}

fn block(b: &mut Block, mut facts: Facts, funs: &[Option<Fun>]) {
    use Stmt::*;
    for stmt in &mut b.stmts {
        match stmt {
            Let(id, _, x) => {
                simplify(x, &facts);
                bind(&mut facts, *id, x);
            }
            Call { f, args, outs } => {
                for x in args.iter_mut() {
                    simplify(x, &facts);
                }
                if let Some(fun) = &funs[*f] {
                    call(fun, args, outs, &mut facts);
                }
            }
            Branch { c, t, e, outs } => {
                simplify(c, &facts);
                block(t, facts.clone(), funs);
                block(e, facts.clone(), funs);
                if let (End::Yield(a), End::Yield(b)) = (&t.end, &e.end) {
                    for ((id, _), (left, right)) in outs.iter().zip(a.iter().zip(b)) {
                        match c {
                            Ex::Bool(true) => bind(&mut facts, *id, left),
                            Ex::Bool(false) => bind(&mut facts, *id, right),
                            _ if same(left, right) => bind(&mut facts, *id, left),
                            _ => {}
                        }
                    }
                }
            }
            Write(x) => simplify(x, &facts),
            Map { args, .. } => {
                for x in args {
                    simplify(x, &facts);
                }
            }
            Spawn { body, .. } => block(body, facts.clone(), funs),
            _ => {}
        }
    }
    match &mut b.end {
        End::Yield(xs) => {
            for x in xs {
                simplify(x, &facts);
            }
        }
        End::Exit(x) | End::Fail(x) => simplify(x, &facts),
        End::Never => {}
    }
}

pub(super) fn run(funs: &mut [Option<Fun>], main: &mut Block) {
    for i in 0..funs.len() {
        if let Some(mut f) = funs[i].take() {
            block(&mut f.body, Facts::new(), funs);
            funs[i] = Some(f);
        }
    }
    block(main, Facts::new(), funs);
}

#[cfg(test)]
mod tests {
    use super::*;
    use Ex::*;
    #[test]
    fn resumes_across_input_call_and_effectful_join() {
        let f = Fun {
            name: "double".into(),
            what: String::new(),
            params: vec![(10, Ty::F)],
            outs: vec![Ty::F],
            body: Block {
                stmts: vec![],
                end: End::Yield(vec![App(P::Mul, vec![Var(10), Num(2.)])]),
            },
        };
        let arm = |x, z| Block {
            stmts: vec![Stmt::Write(Str("keep".into()))],
            end: End::Yield(vec![x, Num(z)]),
        };
        let mut main = Block {
            stmts: vec![
                Stmt::Let(0, Ty::F, Num(3.)),
                Stmt::ReadLine(1, 2),
                Stmt::Call {
                    f: 0,
                    args: vec![Var(0)],
                    outs: vec![(3, Ty::F)],
                },
                Stmt::Branch {
                    c: App(P::NEq, vec![Var(2), Num(0.)]),
                    t: arm(Var(3), 0.),
                    e: arm(Num(6.), -0.),
                    outs: vec![(4, Ty::F), (5, Ty::F)],
                },
            ],
            end: End::Yield(vec![App(P::Add, vec![Var(4), Num(1.)]), Var(5)]),
        };
        run(&mut [Some(f)], &mut main);
        let End::Yield(xs) = main.end else { panic!() };
        assert!(matches!(xs.as_slice(), [Num(7.), Var(5)]));
        assert!(
            matches!(&main.stmts[3],Stmt::Branch{t,e,..} if t.stmts.len()==1 && e.stmts.len()==1)
        );
    }
}
