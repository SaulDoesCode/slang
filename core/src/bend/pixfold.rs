//! Pixel writes whose numbers are all known when the program is built, one after another, are
//! drawn then: the run becomes one write of the pixels it leaves, baked into the program.

use super::ir::{Block, Ex, Fun, Stmt, P};
use crate::pix::pix_byte;
use std::collections::BTreeMap;
use std::rc::Rc;

/// The fewest writes in a run worth baking.
const RUN_MIN: usize = 8;
/// The most pixels a run's rectangle may hold.
const AREA_MAX: usize = 1 << 22;

fn nums(e: &Ex, n: usize) -> Option<Vec<f64>> {
    match e {
        Ex::App(P::Pack, xs) if xs.len() == n => xs.iter().map(|x| if let Ex::Num(v) = x { Some(*v) } else { None }).collect(),
        _ => None,
    }
}

/// The pixels one write sets, in canvas coordinates that are at least 0.
fn pixels(s: &Stmt, out: &mut BTreeMap<(u32, u32), [u8; 3]>) -> bool {
    let at = |c: f64| -> Option<u32> {
        if c.is_nan() || c < 0.0 || c >= 65535.0 {
            None
        } else {
            Some(c.floor() as u32)
        }
    };
    match s {
        Stmt::Fx("px", a, _, _) => match nums(a, 5) {
            Some(v) => {
                if let (Some(x), Some(y)) = (at(v[0]), at(v[1])) {
                    out.insert((y, x), [pix_byte(v[2]), pix_byte(v[3]), pix_byte(v[4])]);
                }
                true
            }
            None => false,
        },
        Stmt::Fx("pxrect", a, _, _) => match nums(a, 7) {
            Some(v) => {
                if v[..4].iter().any(|x| x.is_nan()) {
                    return true;
                }
                let (x0, y0) = (v[0].floor().max(0.0), v[1].floor().max(0.0));
                let (x1, y1) = ((v[0].floor() + v[2].floor()).min(65535.0), (v[1].floor() + v[3].floor()).min(65535.0));
                if x1 <= x0 || y1 <= y0 {
                    return true;
                }
                if (x1 - x0) * (y1 - y0) > AREA_MAX as f64 {
                    return false;
                }
                let c = [pix_byte(v[4]), pix_byte(v[5]), pix_byte(v[6])];
                for y in y0 as u32..y1 as u32 {
                    for x in x0 as u32..x1 as u32 {
                        out.insert((y, x), c);
                    }
                }
                true
            }
            None => false,
        },
        _ => false,
    }
}

fn bake(run: &[Stmt]) -> Option<Vec<Stmt>> {
    let mut px = BTreeMap::new();
    for s in run {
        if !pixels(s, &mut px) {
            return None;
        }
    }
    let raw = match run[0] {
        Stmt::Fx(_, _, _, o) => o,
        _ => return None,
    };
    if px.is_empty() {
        return Some(vec![]);
    }
    let (x0, x1) = px.keys().fold((u32::MAX, 0), |(a, b), (_, x)| (a.min(*x), b.max(*x)));
    let (y0, y1) = (px.keys().next().unwrap().0, px.keys().last().unwrap().0);
    let (w, h) = ((x1 - x0 + 1) as usize, (y1 - y0 + 1) as usize);
    if w * h > AREA_MAX || w * h > 4 * px.len() + 4096 {
        return None;
    }
    let mut d = vec![b'a'; w * h * 8];
    for ((y, x), c) in &px {
        let k = (((*y - y0) as usize) * w + (*x - x0) as usize) * 8;
        for (t, b) in [c[0], c[1], c[2], 1].iter().enumerate() {
            d[k + 2 * t] = b'a' + (b >> 4);
            d[k + 2 * t + 1] = b'a' + (b & 15);
        }
    }
    // in pieces of a few rows, as a text literal Bend takes whole
    let rows = (CHUNK / w).max(1);
    let mut out = Vec::new();
    let mut j = 0;
    while j < h {
        let n = rows.min(h - j);
        let part = &d[j * w * 8..(j + n) * w * 8];
        if part.chunks(8).any(|p| p[7] == b'b') {
            let text = format!("{} {} {} {} {}", x0, y0 as usize + j, w, n, std::str::from_utf8(part).unwrap());
            out.push(Stmt::Fx("pxblit", Ex::App(P::Pack, vec![]), Ex::Str(Rc::from(text.as_str())), raw));
        }
        j += n;
    }
    Some(out)
}
/// The most pixels one baked write holds.
const CHUNK: usize = 128;

fn known(s: &Stmt) -> bool {
    match s {
        Stmt::Fx("px", a, _, _) => nums(a, 5).is_some(),
        Stmt::Fx("pxrect", a, _, _) => nums(a, 7).is_some(),
        _ => false,
    }
}

fn stmts(v: &mut Vec<Stmt>) {
    for s in v.iter_mut() {
        match s {
            Stmt::Branch { t, e, .. } => {
                block(t);
                block(e);
            }
            Stmt::Spawn { body, .. } => block(body),
            _ => {}
        }
    }
    // Branches have already been visited. Never clone their subtrees
    // while moving unrelated statements around a run of pixel writes.
    if !v.iter().any(known) { return; }
    let mut out = Vec::with_capacity(v.len());
    let mut input = std::mem::take(v).into_iter();
    while !input.as_slice().is_empty() {
        let count = input.as_slice().iter().take_while(|s| known(s)).count();
        if count >= RUN_MIN {
            if let Some(b) = bake(&input.as_slice()[..count]) {
                out.extend(b);
                input.nth(count - 1);
                continue;
            }
        }
        out.extend(input.by_ref().take(count.max(1)));
    }
    *v = out;
}

fn block(b: &mut Block) {
    stmts(&mut b.stmts);
}

/// Every block of the main and the functions.
pub fn run(main: &mut Block, funs: &mut [Option<Fun>]) {
    block(main);
    for f in funs.iter_mut().flatten() {
        block(&mut f.body);
    }
}
