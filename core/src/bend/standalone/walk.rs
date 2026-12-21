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
    tally: Option<bool>,
}
impl Scan {
    pub(super) fn read(&mut self) -> R<()> {
        if self.stdin || self.data.is_some() {
            return reject("byte_walk requires one input line before scanning");
        }
        self.stdin = true;
        Ok(())
    }

    pub(super) fn repeat(&mut self, plan: Progress, args: &[super::Value]) -> R<Vec<super::Value>> {
        if self.data.is_some() || self.stdin != plan.input.is_some() || args.len() != plan.arity {
            return reject("expected one terminal byte_walk loop");
        }
        if plan.input.is_some_and(|i| !matches!(args[i], InputLine)) {
            return reject("byte_walk loop requires one input line");
        }
        self.start_scan(
            &plan.data,
            &[args[plan.pos].clone(), args[plan.state].clone()],
        )?;
        self.repeat = true;
        let Some(counter) = plan.counter else {
            return Ok(vec![]);
        };
        if !matches!(args[counter], Num(0.0)) {
            return reject("byte_walk count must start at zero");
        }
        // Validate the original state ID before converting it to a row offset.
        self.start.1 *= plan.scale;
        self.tally = Some(plan.checked);
        let length = if self.stdin {
            16 << 20
        } else {
            plan.data.split_whitespace().nth(1).and_then(index).unwrap()
        };
        let bound = length.saturating_sub(self.start.0) as u64;
        let hits = Reduced(Rc::new(super::Series::matches(bound)));
        Ok(plan
            .results
            .iter()
            .map(|&i| {
                if i == counter {
                    hits.clone()
                } else {
                    args[i].clone()
                }
            })
            .collect())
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
                let limit = if self.stdin {
                    u32::MAX as usize
                } else {
                    length
                };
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
    pub(super) fn tally(&self) -> Option<String> {
        let mode = if self.tally? { "checked" } else { "count" };
        Some(format!("{} {mode}", self.row()?))
    }

    pub(super) fn finish(&self) -> R<Option<String>> {
        if self.tally.is_some() {
            return Ok(None);
        }
        if self.stdin && self.data.is_none() {
            return reject("input is supported only for byte_walk");
        }
        if !self.repeat && self.printed != self.runs {
            return reject("print the byte_walk offset and state together");
        }
        Ok(self.row())
    }

    fn row(&self) -> Option<String> {
        let op = if self.stdin { "livewalk" } else { "walk" };
        let count = if self.repeat { 0 } else { self.runs };
        self.data
            .as_ref()
            .map(|d| format!("{op} {} {} {count} {d}", self.start.0, self.start.1))
    }
}

pub(super) struct Progress {
    arity: usize,
    input: Option<usize>,
    pos: usize,
    state: usize,
    counter: Option<usize>,
    scale: usize,
    results: Vec<usize>,
    data: Rc<str>,
    checked: bool,
}

use Ex::{App, Num as N, Str, Var};

fn var(xs: &[Ex], v: &u32) -> bool {
    matches!(xs, [Var(x)] if x == v)
}
fn yields(b: &Block, ids: &[u32]) -> bool {
    matches!(&b.end, End::Yield(xs) if xs.len()==ids.len() &&
        xs.iter().zip(ids).all(|(x,id)|matches!(x,Var(v) if v==id)))
}

fn prints(body: &[Stmt], pos: &u32, state: &u32) -> bool {
    let [Stmt::Write(App(P::Cat, line))] = body else {
        return false;
    };
    matches!(line.as_slice(), [Str(prefix), App(P::Fmt,left), Str(space), App(P::Fmt,right)]
        if &**prefix=="\n " && &**space==" " && var(left,pos) && var(right,state))
}

// Extract a constant boolean mask from a numeric list. The lookup must
// cover every state, so its fallback operand is never observed.
fn mask(mut list: &Ex) -> Option<Vec<bool>> {
    let mut flags = Vec::new();
    while let App(P::LPush, push) = list {
        let [prior, App(P::VN, item)] = push.as_slice() else {
            return None;
        };
        let [N(value)] = item.as_slice() else {
            return None;
        };
        flags.push(*value > 0.);
        list = prior;
    }
    if !matches!(list,App(P::LNew,v) if v.is_empty()) {
        return None;
    }
    flags.reverse();
    Some(flags)
}

// No output observes the intermediate cursor. Fusing successive scans
// therefore only needs the transitions which actually increment the count.
// Reject predicates selecting a non-stop: they could count a final miss.
fn selected(data: &Rc<str>, body: &[Stmt], state: &u32) -> Option<(Rc<str>, usize)> {
    let mut fields = data.split_whitespace();
    let n = index(fields.next()?)?;
    let len = fields.next()?;
    let width = index(fields.next()?)?;
    // Small tables can store the next row offset directly. A zero
    // stride in the stage protocol means no multiply in the loop.
    let scaled = (n - 1) * width < 32768;
    let scale = if scaled { width } else { 1 };
    let offset = index(fields.next()?)?;
    let mut bytes: Vec<_> = hex_octets(fields.next()?).collect();
    let flags = match body {
        [Stmt::Let(_, _, App(P::NEq, cmp))] => {
            let [Var(v), N(k)] = cmp.as_slice() else {
                return None;
            };
            if v != state || k.fract() != 0. || !(0.0..n as f64).contains(k) {
                return None;
            }
            let mut flags = vec![false; n];
            flags[*k as usize] = true;
            flags
        }
        [Stmt::Let(dst, _, App(P::If, lookup)), Stmt::Let(_, _, App(P::Gt, cmp))] => {
            let [App(P::LHas, has), App(P::LGet, get), _] = lookup.as_slice() else {
                return None;
            };
            let [haystack, Var(i)] = has.as_slice() else {
                return None;
            };
            let [list, Var(j)] = get.as_slice() else {
                return None;
            };
            if i != state
                || j != state
                || !matches!(cmp.as_slice(),[App(P::VNum,x),N(0.0)] if var(x,dst))
            {
                return None;
            }
            let flags = mask(list)?;
            if flags.len() != n || mask(haystack)?.len() != n {
                return None;
            }
            flags
        }
        _ => return None,
    };
    for cell in bytes.get_mut(256..offset)?.chunks_exact_mut(2) {
        let entry = u16::from_le_bytes([cell[0], cell[1]]);
        let state = (entry & 32767) as usize;
        let hit = *flags.get(state)?;
        if hit && entry & 32768 == 0 {
            return None;
        }
        let packed = (state * scale) as u16 | ((hit as u16) << 15);
        cell.copy_from_slice(&packed.to_le_bytes());
    }
    let stride = if scaled { 0 } else { width };
    Some((
        format!("{n} {len} {stride} {offset} {}", hex(&bytes)).into(),
        scale,
    ))
}

fn increment(
    body: &[Stmt],
    acc: &u32,
    next: &u32,
    state: &u32,
    data: &Rc<str>,
) -> Option<(Rc<str>, usize)> {
    let [test @ .., Stmt::Branch {
        c: Var(flag),
        t,
        e,
        outs,
    }] = body
    else {
        return None;
    };
    let Stmt::Let(id, _, _) = test.last()? else {
        return None;
    };
    let [Stmt::Let(sum, _, App(P::Add, args))] = t.stmts.as_slice() else {
        return None;
    };
    if flag != id
        || !matches!(outs.as_slice(),[(v,_)] if v==next)
        || !matches!(args.as_slice(),[Var(v),N(1.0)] if v==acc)
        || !yields(t, &[*sum])
        || !e.stmts.is_empty()
        || !yields(e, &[*acc])
    {
        return None;
    }
    selected(data, test, state)
}

// Verify the complete residual loop including both returns and the tail
// edge. No extra effects or changes to the input may be elided.
pub(super) fn progress(funs: &[Option<Fun>], id: usize) -> Option<Progress> {
    let fun = funs.get(id)?.as_ref()?;
    let [Stmt::Fx("byte_walk", App(P::Pack, scan), Str(data), raw), Stmt::Let(pos, _, App(P::PxC, p)), Stmt::Let(state, _, App(P::PxC, s)), guard @ .., Stmt::Let(test, _, App(P::Gt, cmp)), Stmt::Branch {
        c: Var(flag),
        t,
        e,
        outs,
    }] = fun.body.stmts.as_slice()
    else {
        return None;
    };
    let [Var(a), Var(b), rest @ ..] = scan.as_slice() else {
        return None;
    };
    if test != flag
        || !e.stmts.is_empty()
        || !matches!(p.as_slice(),[Var(x),N(0.0)] if x==raw)
        || !matches!(s.as_slice(),[Var(x),N(1.0)] if x==raw)
        || !matches!(cmp.as_slice(),[Var(x),Var(y)] if x==pos && y==a)
    {
        return None;
    }
    let checked = match guard {
        [] => false,
        [Stmt::Let(ok, _, App(P::FxOk, check)), Stmt::Branch {
            c: Var(cond),
            t,
            e,
            outs,
        }] if ok == cond
            && var(check, raw)
            && outs.is_empty()
            && t.stmts.is_empty()
            && e.stmts.is_empty()
            && yields(t, &[])
            && matches!(e.end, End::Exit(N(1.0))) =>
        {
            true
        }
        _ => return None,
    };
    let [body @ .., Stmt::Call {
        f,
        args,
        outs: returned,
    }] = t.stmts.as_slice()
    else {
        return None;
    };
    if *f != id || fun.outs.len() != outs.len() {
        return None;
    }
    // Locate cursor, input and count by their SSA uses. Unchanged captures
    // (including argc) can pass through the loop in any parameter order.
    let slot = |v: &u32| fun.params.iter().position(|(x, _)| x == v);
    let input = match rest {
        [] => None,
        [App(P::VText, text), Var(i), Var(j)] if i == a && j == b => {
            let [Var(source)] = text.as_slice() else {
                return None;
            };
            Some(slot(source)?)
        }
        _ => return None,
    };
    let (pos_slot, state_slot) = (slot(a)?, slot(b)?);
    if args.len() != fun.params.len()
        || pos_slot == state_slot
        || returned.len() != outs.len()
        || !yields(&fun.body, &outs.iter().map(|o| o.0).collect::<Vec<_>>())
        || !yields(t, &returned.iter().map(|o| o.0).collect::<Vec<_>>())
    {
        return None;
    }
    let mut change = None;
    for (i, ((original, _), arg)) in fun.params.iter().zip(args).enumerate() {
        let Var(next) = arg else { return None };
        if i == pos_slot {
            if next != pos {
                return None;
            }
        } else if i == state_slot {
            if next != state {
                return None;
            }
        } else if next != original && change.replace((i, original, next)).is_some() {
            return None;
        }
    }
    let End::Yield(values) = &e.end else {
        return None;
    };
    if values.len() != outs.len() {
        return None;
    }
    let mut results = Vec::new();
    for value in values {
        let Var(v) = value else { return None };
        let i = slot(v)?;
        if i == pos_slot || i == state_slot {
            return None;
        }
        results.push(i);
    }
    let (counter, (data, scale)) = match change {
        None if !checked && results.is_empty() && prints(body, pos, state) => {
            (None, (data.clone(), 1))
        }
        Some((idx, acc, next)) if results.contains(&idx) && input != Some(idx) => {
            (Some(idx), increment(body, acc, next, state, data)?)
        }
        _ => return None,
    };
    Some(Progress {
        arity: args.len(),
        pos: pos_slot,
        state: state_slot,
        input,
        counter,
        scale,
        results,
        data,
        checked,
    })
}
