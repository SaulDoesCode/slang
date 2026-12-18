//! Limit the size of bootstrap functions after specialization. Only move
//! closed, nonrecursive arithmetic/text regions. Calls in the surrounding
//! loop must remain in tail position, and effects must stay in their arm.
use super::ir::*;

pub(super) fn run(funs: &mut Vec<Option<Fun>>, tys: &mut Vec<Ty>, main: &mut Block) {
    let mut extra = Vec::new();
    let offset = funs.len();
    for (owner, fun) in funs.iter_mut().enumerate() {
        let Some(f) = fun else { continue };
        visit(&mut f.body, owner, offset, tys, &mut extra);
    }
    visit(main, usize::MAX, offset, tys, &mut extra);
    funs.extend(extra);
}

fn visit(
    b: &mut Block,
    owner: usize,
    offset: usize,
    tys: &mut Vec<Ty>,
    extra: &mut Vec<Option<Fun>>,
) -> Option<usize> {
    let mut weight = Some(b.stmts.len());
    for s in &mut b.stmts {
        match s {
            Stmt::Let(..) => {}
            Stmt::Call { f, .. } if *f != owner => {}
            Stmt::Branch { t, e, outs, .. } => {
                for arm in [t, e] {
                    // A guard that terminates on error stays inside its
                    // parent. It cannot return to a call site on its own.
                    if matches!(arm.end, End::Fail(_) | End::Exit(_)) {
                        continue;
                    }
                    let Some(size) = visit(arm, owner, offset, tys, extra) else {
                        weight = None;
                        continue;
                    };
                    if size < 96 || outs.len() > 96 {
                        weight = weight.map(|w| w + size);
                        continue;
                    }
                    let vars = free_vars(&arm.stmts, &arm.end);
                    if vars.len() > 96 {
                        weight = weight.map(|w| w + size);
                        continue;
                    }
                    let f = offset + extra.len();
                    let params = vars.iter().map(|&v| (v, tys[v as usize])).collect();
                    let args = vars.into_iter().map(Ex::Var).collect();
                    let returns: Vec<_> = outs.iter().map(|x| x.1).collect();
                    let results: Vec<_> = returns
                        .iter()
                        .map(|&ty| {
                            let v = tys.len() as u32;
                            tys.push(ty);
                            (v, ty)
                        })
                        .collect();
                    let end = End::Yield(results.iter().map(|x| Ex::Var(x.0)).collect());
                    let body = std::mem::replace(
                        arm,
                        Block {
                            stmts: vec![Stmt::Call {
                                f,
                                args,
                                outs: results,
                            }],
                            end,
                        },
                    );
                    extra.push(Some(Fun {
                        name: format!("stage{f}"),
                        params,
                        outs: returns,
                        body,
                        what: "bootstrap branch".into(),
                    }));
                    weight = weight.map(|w| w + 1);
                }
            }
            _ => weight = None,
        }
    }
    if matches!(b.end, End::Yield(_)) {
        weight
    } else {
        None
    }
}
