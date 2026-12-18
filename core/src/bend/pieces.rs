//! The generated Rust as pieces: each function, kernel group, key table and the program's main
//! named by its own content and set in its own module, so a piece that did not change is the
//! same text in the next build and rustc's incremental cache keeps its compiled code.

use std::collections::{BTreeMap, BTreeSet};

/// Names that live across pieces: a prefix, a number, a suffix.
const GLOBAL: &[&str] = &["runsv", "runs", "KS", "lc", "ln", "kb", "kz", "ky", "kc", "kr", "k", "f"];
/// Names that live in one piece.
const LOCAL: &[&str] = &["v", "t"];

fn split(w: &str) -> Option<(&str, &str, &str)> {
    let d0 = w.find(|c: char| c.is_ascii_digit())?;
    let d1 = d0 + w[d0..].find(|c: char| !c.is_ascii_digit()).unwrap_or(w.len() - d0);
    Some((&w[..d0], &w[d0..d1], &w[d1..]))
}

fn global(w: &str) -> Option<String> {
    let (p, _, s) = split(w)?;
    if GLOBAL.contains(&p) && (s.is_empty() || (p == "f" && s == "_v")) {
        Some(format!("{}{}", p, s))
    } else {
        None
    }
}

fn local(w: &str) -> Option<&str> {
    let (p, _, s) = split(w)?;
    if LOCAL.contains(&p) && s.is_empty() {
        Some(if p == "v" { "v" } else { "t" })
    } else {
        None
    }
}

/// The text with each identifier outside strings and comments passed through `f`.
fn words(text: &str, mut f: impl FnMut(&str) -> Option<String>) -> String {
    let b = text.as_bytes();
    let mut o = String::with_capacity(text.len());
    let mut i = 0;
    while i < b.len() {
        let c = b[i];
        if c == b'"' {
            let mut j = i + 1;
            while j < b.len() && b[j] != b'"' {
                j += if b[j] == b'\\' { 2 } else { 1 };
            }
            let j = (j + 1).min(b.len());
            o.push_str(&text[i..j]);
            i = j;
        } else if c == b'/' && b.get(i + 1) == Some(&b'/') {
            let j = text[i..].find('\n').map_or(b.len(), |k| i + k);
            o.push_str(&text[i..j]);
            i = j;
        } else if c.is_ascii_alphabetic() || c == b'_' || c.is_ascii_digit() {
            let mut j = i;
            while j < b.len() && (b[j].is_ascii_alphanumeric() || b[j] == b'_') {
                j += 1;
            }
            let w = &text[i..j];
            // the number types are named like functions 32 and 64: a call has its bracket
            if c.is_ascii_digit() || ((w == "f64" || w == "f32") && b.get(j) != Some(&b'(')) {
                o.push_str(w);
            } else {
                match f(w) {
                    Some(r) => o.push_str(&r),
                    None => o.push_str(w),
                }
            }
            i = j;
        } else {
            let n = text[i..].chars().next().map_or(1, |ch| ch.len_utf8());
            o.push_str(&text[i..i + n]);
            i += n;
        }
    }
    o
}

fn fnv(s: &str) -> u64 {
    let mut h: u64 = 0xcbf29ce484222325;
    for b in s.bytes() {
        h ^= b as u64;
        h = h.wrapping_mul(0x100000001b3);
    }
    h
}

/// The names a piece defines: what follows `fn ` or `static ` at the start of one of its lines.
fn defined(text: &str) -> BTreeSet<String> {
    let mut d = BTreeSet::new();
    for l in text.lines() {
        let l = l.strip_prefix("unsafe ").unwrap_or(l);
        let rest = l.strip_prefix("fn ").or_else(|| l.strip_prefix("static "));
        if let Some(r) = rest {
            let w: String = r.chars().take_while(|c| c.is_ascii_alphanumeric() || *c == '_').collect();
            if global(&w).is_some() {
                d.insert(w);
            }
        }
    }
    d
}

/// Pieces in the order given, each in its own module named by its content, every name that
/// crosses pieces renamed to its piece's name; pieces with the same code are kept once.
pub fn assemble(items: &[String]) -> String {
    // names local to a piece numbered in the order they appear
    let items: Vec<String> = items
        .iter()
        .map(|t| {
            let mut m: BTreeMap<String, String> = BTreeMap::new();
            let (mut nv, mut nt) = (0usize, 0usize);
            words(t, |w| {
                let k = local(w)?;
                Some(
                    m.entry(w.to_string())
                        .or_insert_with(|| {
                            let n = if k == "v" { &mut nv } else { &mut nt };
                            *n += 1;
                            format!("{}{}", k, *n - 1)
                        })
                        .clone(),
                )
            })
        })
        .collect();
    let defs: Vec<BTreeSet<String>> = items.iter().map(|t| defined(t)).collect();
    let mut owner: BTreeMap<String, usize> = BTreeMap::new();
    for (i, d) in defs.iter().enumerate() {
        for w in d {
            owner.entry(w.clone()).or_insert(i);
        }
    }
    let who = |i: usize, w: &str| -> Option<usize> {
        if defs[i].contains(w) {
            Some(i)
        } else {
            owner.get(w).copied()
        }
    };
    // a piece's name: its code with each cross-piece name read as the name of its piece,
    // refined until no two pieces that differ share a name
    let mut h: Vec<u64> = items.iter().map(|t| fnv(&words(t, |w| global(w)))).collect();
    let mut classes = h.iter().collect::<BTreeSet<_>>().len();
    loop {
        let nh: Vec<u64> = items
            .iter()
            .enumerate()
            .map(|(i, t)| {
                let s = words(t, |w| {
                    let g = global(w)?;
                    Some(match who(i, w) {
                        Some(j) if j == i => format!("{}@", g),
                        Some(j) => format!("{}@{:x}", g, h[j]),
                        None => w.to_string(),
                    })
                });
                fnv(&format!("{:x}{}", h[i], s))
            })
            .collect();
        let c = nh.iter().collect::<BTreeSet<_>>().len();
        h = nh;
        if c == classes {
            break;
        }
        classes = c;
    }
    let name = |j: usize| format!("{:012x}", h[j] & 0xffff_ffff_ffff);
    let mut o = String::new();
    let mut seen = BTreeSet::new();
    for (i, t) in items.iter().enumerate() {
        let n = name(i);
        if !seen.insert(n.clone()) {
            continue;
        }
        let body = words(t, |w| {
            let g = global(w)?;
            who(i, w).map(|j| format!("{}_{}", g, name(j)))
        });
        let mut b = String::new();
        for l in body.lines() {
            if l.starts_with("fn ") || l.starts_with("unsafe fn ") || l.starts_with("static ") {
                b.push_str("pub(crate) ");
            }
            b.push_str(l);
            b.push('\n');
        }
        o.push_str(&format!("mod m_{n} {{\nuse super::*;\n{b}}}\npub(crate) use m_{n}::*;\n\n", n = n, b = b));
    }
    o
}
