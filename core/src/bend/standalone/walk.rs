//! Resolve sparse fallback rows once. The hot loop reads one byte class
//! and one packed (stop bit, next state) entry per consumed byte.
use super::super::pe::{A, AL};
use crate::data::{hex, hex_octets, octets};

fn index(s: &str) -> Option<usize> {
    s.parse::<u32>().ok().map(|i| i as usize)
}

pub(crate) fn compile(input: &str, tables: &[AL]) -> Option<String> {
    let [AL::K(labels), AL::K(bases), AL::K(edges), AL::K(failure), AL::K(stops)] = tables else {
        return None;
    };
    let n = labels.len();
    if !(1..=32768).contains(&n)
        || [bases, failure, stops].iter().any(|v| v.len() != n)
        || input.len() > 2 * 1024 * 1024
    {
        return None;
    }
    octets(input).ok()?;
    let number = |v: &A| match v {
        A::K(k) => index(&k.text()),
        _ => None,
    };
    let mut classes = [0u8; 256];
    let mut used = [false; 256];
    let mut rows = Vec::new();
    let mut children = vec![vec![]; n];
    let mut flags = Vec::new();
    for i in 0..n {
        let A::K(v) = &labels[i] else { return None };
        let text = v.text();
        if text.len() > 512 {
            return None;
        }
        let row: Vec<_> = hex_octets(octets(&text).ok()?).collect();
        for &b in &row {
            used[b as usize] = true;
        }
        rows.push(row);
        if i != 0 {
            children.get_mut(number(&failure[i])?)?.push(i);
        }
        flags.push(if number(&stops[i])? != 0 {
            0x8000u16
        } else {
            0
        });
    }
    // Reserve class zero for absent bytes unless all 256 occur.
    let mut width = usize::from(used.contains(&false));
    for (b, present) in used.into_iter().enumerate() {
        if present {
            classes[b] = width as u8;
            width += 1;
        }
    }
    if n * width > 524288 {
        return None;
    }
    let mut cells = vec![flags[0]; n * width];
    let mut pending = vec![0usize];
    let mut visited = 0;
    while let Some(i) = pending.pop() {
        visited += 1;
        let start = i * width;
        let base = number(&bases[i])?;
        // The machine selects the first occurrence of duplicate labels.
        for (slot, &byte) in rows[i].iter().enumerate().rev() {
            let to = number(edges.get(base.checked_add(slot)?)?)?;
            cells[start + classes[byte as usize] as usize] = *flags.get(to)? | to as u16;
        }
        for &child in &children[i] {
            cells.copy_within(start..start + width, child * width);
            pending.push(child);
        }
    }
    // A failure cycle cannot be reached from the root.
    if visited != n {
        return None;
    }
    let mut data = classes.to_vec();
    data.extend(cells.into_iter().flat_map(u16::to_le_bytes));
    let offset = data.len();
    data.extend(hex_octets(input));
    Some(format!(
        "{n} {} {width} {offset} {}",
        input.len() / 2,
        hex(&data)
    ))
}

use super::{reject, Block, End, Ex, Fun, Stmt, Value::*, P, R};
use std::rc::Rc;

#[derive(Default)]
pub(super) struct Scan {
    data: Option<Rc<str>>,
    start: (usize, usize),
    runs: usize,
    printed: usize,
    stdin: bool,
    repeat: bool,
}
impl Scan {
    pub(super) fn read(&mut self) -> R<()> {
        if self.stdin || self.data.is_some() {
            return reject("byte_walk requires one input line before scanning");
        }
        self.stdin = true;
        Ok(())
    }

    pub(super) fn repeat(&mut self, plan: Progress<'_>, args: &[super::Value]) -> R<()> {
        let pair = match (plan.live, args) {
            (true, [InputLine, rest @ ..]) => rest,
            (false, pair) => pair,
            _ => return reject("byte_walk loop requires one input line"),
        };
        if self.data.is_some() || self.stdin != plan.live || pair.len() != 2 {
            return reject("expected one terminal byte_walk loop");
        }
        self.start_scan(plan.data, pair)?;
        self.repeat = true;
        Ok(())
    }

    pub(super) fn step(&mut self, data: &Rc<str>, args: &[super::Value]) -> R<usize> {
        if self.repeat {
            return reject("scan after a byte_walk loop");
        }
        // On invalid hex or a short line, the machine leaves both destinations
        // untouched. Prove they already hold the starting cursor.
        let pair = match (self.stdin, args) {
            (false, [_, _]) => args,
            (true, [Num(p), Num(s), InputLine, Num(x), Num(y)]) if p == x && s == y => &args[..2],
            (true, [Field(a, 0), Field(b, 1), InputLine, Field(x, 0), Field(y, 1)])
                if a == x && b == y =>
            {
                &args[..2]
            }
            _ => return reject("byte_walk must resume the input cursor in place"),
        };
        self.start_scan(data, pair)
    }

    fn start_scan(&mut self, data: &Rc<str>, args: &[super::Value]) -> R<usize> {
        match (self.data.as_ref(), args) {
            (None, [Num(p), Num(s)]) => {
                let mut fields = data.split_whitespace();
                let states = fields.next().and_then(index).unwrap_or(0);
                let length = fields.next().and_then(index).unwrap_or(0);
                let limit = if self.stdin { u32::MAX as usize } else { length };
                if !(0.0..=limit as f64).contains(p)
                    || !(0.0..states as f64).contains(s)
                    || p.fract() != 0.0
                    || s.fract() != 0.0
                {
                    return reject("byte_walk start outside input or table");
                }
                self.start = (*p as usize, *s as usize);
                self.data = Some(data.clone());
            }
            (Some(old), [Field(a, 0), Field(b, 1)])
                if old == data
                    && *a == self.runs
                    && *b == self.runs
                    && self.printed == self.runs => {}
            _ => return reject("byte_walk requires a fixed start or the last printed cursor"),
        }
        self.runs += 1;
        Ok(self.runs)
    }
    pub(super) fn print(&mut self, id: usize) -> R<()> {
        if self.runs != id || self.printed + 1 != id {
            return reject("byte_walk needs one cursor print per scan");
        }
        self.printed = id;
        Ok(())
    }
    pub(super) fn finish(&self) -> R<Option<String>> {
        if self.stdin && self.data.is_none() {
            return reject("input is supported only for byte_walk");
        }
        if !self.repeat && self.printed != self.runs {
            return reject("print the byte_walk offset and state together");
        }
        let op = if self.stdin { "livewalk" } else { "walk" };
        let count = if self.repeat { 0 } else { self.runs };
        Ok(self
            .data
            .as_ref()
            .map(|d| format!("{op} {} {} {count} {d}", self.start.0, self.start.1)))
    }
}

pub(super) struct Progress<'a> {
    live: bool,
    data: &'a Rc<str>,
}

// Recognize the residual control flow, independent of source names. Every
// continuing edge must print the new pair and tail-call the identical scan.
// The strict offset increase bounds recursion by the decoded input length.
pub(super) fn progress(funs: &[Option<Fun>], id: usize) -> Option<Progress<'_>> {
    use Ex::{App, Num as N, Str, Var};
    fn empty(b: &Block) -> bool {
        matches!(&b.end,End::Yield(v) if v.is_empty())
    }
    let fun = funs.get(id)?.as_ref()?;
    let [Stmt::Fx("byte_walk", App(P::Pack, scan), Str(data), raw), Stmt::Let(pos, _, App(P::PxC, p)), Stmt::Let(state, _, App(P::PxC, s)), Stmt::Let(test, _, App(P::Gt, cmp)), Stmt::Branch {
        c: Var(flag),
        t,
        e,
        outs,
    }] = fun.body.stmts.as_slice()
    else {
        return None;
    };
    if !fun.outs.is_empty()
        || !outs.is_empty()
        || test != flag
        || !e.stmts.is_empty()
        || ![&fun.body, t, e].into_iter().all(empty)
    {
        return None;
    }
    let [Stmt::Write(App(P::Cat, line)), Stmt::Call { f, args, outs }] = t.stmts.as_slice() else {
        return None;
    };
    if *f != id || !outs.is_empty() {
        return None;
    }
    let [Str(prefix), App(P::Fmt, left), Str(space), App(P::Fmt, right)] = line.as_slice() else {
        return None;
    };
    let var = |xs: &[Ex], v: &u32| matches!(xs,[Var(x)] if x==v);
    if &**prefix != "\n "
        || &**space != " "
        || !var(left, pos)
        || !var(right, state)
        || !matches!(p.as_slice(),[Var(x),N(0.0)] if x==raw)
        || !matches!(s.as_slice(),[Var(x),N(1.0)] if x==raw)
    {
        return None;
    }
    let [Var(a), Var(b), rest @ ..] = scan.as_slice() else {
        return None;
    };
    if !matches!(cmp.as_slice(),[Var(x),Var(y)] if x==pos && y==a) {
        return None;
    }
    let [head @ .., Var(x), Var(y)] = args.as_slice() else {
        return None;
    };
    let [params @ .., (u, _), (v, _)] = fun.params.as_slice() else {
        return None;
    };
    if x != pos || y != state || u != a || v != b {
        return None;
    }
    let live = match (rest, params, head) {
        ([], [], []) => false,
        ([App(P::VText, text), Var(i), Var(j)], [(source, _)], [Var(next)])
            if var(text, source) && source == next && i == a && j == b =>
        {
            true
        }
        _ => return None,
    };
    Some(Progress { live, data })
}
