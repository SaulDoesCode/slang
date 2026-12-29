//! Resolve sparse fallback rows once. The hot loop reads one byte class
//! and one packed (stop bit, next state) entry per consumed byte.
use super::super::pe::{A, AL};
use crate::data::{hex, hex_octets, octets};
use std::fmt::Write;

fn index(s: &str) -> Option<usize> {
    s.parse::<u32>().ok().map(|i| i as usize)
}

// Seed builds and older stage directories use the complete walk.s.
fn walk_stage(dir: Option<&std::path::Path>, name: &'static str) -> crate::bend::llvm::Stage {
    use crate::bend::llvm::{Stage, WALK};
    if dir.is_some_and(|dir| dir.join(name).is_file()) {
        Stage { name, source: WALK.source }
    } else {
        WALK
    }
}

// Slang assigns classes, resolves fallback rows and emits little-endian
// cells. Validate all offsets before the native loop can index a row.
fn plan(
    used: &[bool; 256],
    parents: &[usize],
    stops: &[bool],
    rows: Vec<String>,
    stages: Option<&std::path::Path>,
    error: &mut Option<String>,
) -> Option<([u8; 256], usize, Vec<u8>)> {
    use crate::bend::llvm::{run_stage, Failure};
    let bits = |xs: &[bool]| {
        xs.iter()
            .map(|&b| if b { "1" } else { "0" })
            .collect::<Vec<_>>()
            .join(" ")
    };
    let links = parents
        .iter()
        .map(usize::to_string)
        .collect::<Vec<_>>()
        .join(" ");
    let mut input = std::collections::VecDeque::from([bits(used), links, bits(stops)]);
    input.extend(rows);
    let stage = walk_stage(stages, "walk-plan");
    let output = match run_stage(stages, stage, input) {
        Ok(text) => text,
        Err(Failure::Unsupported(_)) => return None,
        Err(Failure::Compiler(reason)) => {
            error.get_or_insert(reason);
            return None;
        }
    };
    let mut fields = output.split_whitespace();
    let mut classes = [0; 256];
    for c in &mut classes {
        *c = fields.next()?.parse::<u8>().ok()?;
    }
    let width = index(fields.next()?)?;
    if width > 256 || parents.len() * width > 524288 || classes.iter().any(|&c| c as usize >= width)
    {
        return None;
    }
    // A compiled stage must never alias two used bytes or give an
    // absent byte a transition belonging to a real label.
    let mut seen = [false; 256];
    seen[0] = used.contains(&false);
    for (&present, &c) in used.iter().zip(&classes) {
        if present {
            if std::mem::replace(&mut seen[c as usize], true) {
                return None;
            }
        } else if c != 0 {
            return None;
        }
    }
    if !seen[..width].iter().all(|&b| b) {
        return None;
    }
    let mut ready = vec![false; parents.len()];
    for _ in parents {
        let i = index(fields.next()?)?;
        if *ready.get(i)? || (i != 0 && !ready[parents[i]]) {
            return None;
        }
        ready[i] = true;
    }
    let mut cells = Vec::with_capacity(2 * parents.len() * width);
    for _ in 0..parents.len() * width {
        let word = fields.next()?;
        if word.len() != 4 {
            return None;
        }
        let mut bytes = hex_octets(octets(word).ok()?);
        let pair = [bytes.next()?, bytes.next()?];
        let value = u16::from_le_bytes(pair);
        if *stops.get((value & 32767) as usize)? != (value >= 32768) {
            return None;
        }
        cells.extend(pair);
    }
    fields.next().is_none().then_some((classes, width, cells))
}

pub(crate) fn compile(
    input: &str,
    tables: &[AL],
    stages: Option<&std::path::Path>,
    error: &mut Option<String>,
) -> Option<String> {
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
    let mut used = [false; 256];
    let mut rows = Vec::new();
    let mut parents = vec![0; n];
    let mut flags = Vec::new();
    for i in 0..n {
        let A::K(v) = &labels[i] else { return None };
        let text = v.text();
        if text.len() > 512 {
            return None;
        }
        let labels = octets(&text).ok()?;
        let base = number(&bases[i])?;
        let mut row = (labels.len() / 2).to_string();
        for (slot, byte) in hex_octets(labels).enumerate() {
            used[byte as usize] = true;
            let to = number(edges.get(base.checked_add(slot)?)?).filter(|&v| v < n)?;
            write!(row, " {byte} {to}").ok()?;
        }
        rows.push(row);
        if i != 0 {
            parents[i] = number(&failure[i]).filter(|&p| p < n)?;
        }
        flags.push(number(&stops[i])? != 0);
    }
    let (classes, width, cells) = plan(&used, &parents, &flags, rows, stages, error)?;
    let mut data = classes.to_vec();
    data.extend(cells);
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
    pub(super) lines: u8,
    pub(super) streaming: std::cell::Cell<bool>,
    fields: std::cell::Cell<bool>,
    repeat: bool,
    tally: Option<OnFailure>,
    malformed: Option<(u8, Rc<str>)>,
    weights: Option<usize>,
    totals: Option<(u8, u8)>,
}
impl Scan {
    pub(super) fn invalid_hex(&mut self, failure: &Block) -> R<()> {
        if self.data.is_some() || self.malformed.is_some() || self.lines != 1 {
            return reject("expected a single input validation before scanning");
        }
        let text = match failure.stmts.as_slice() {
            [] => Rc::from(""),
            [Stmt::Write(Str(text))] if text.len() <= 4096 => text.clone(),
            _ => return reject("expected a constant invalid-hex diagnostic"),
        };
        let End::Exit(N(code)) = failure.end else {
            return reject("expected an invalid-hex exit");
        };
        if code != code as u8 as f64 {
            return reject("invalid hex exit status");
        }
        self.malformed = Some((code as u8, text));
        Ok(())
    }

    pub(super) fn read(&mut self) -> R<u8> {
        if self.streaming.get() {
            return reject("cannot read ahead of a streaming loop");
        }
        if self.lines == 8 || self.data.is_some() || self.totals.is_some() {
            return reject("expected up to eight leading input lines");
        }
        self.lines += 1;
        Ok(self.lines - 1)
    }

    pub(super) fn use_line(&self, line: u8) -> R<()> {
        if line >= self.lines || self.data.is_some() {
            return reject("expected an independent input line");
        }
        self.fields.set(true);
        Ok(())
    }

    pub(super) fn field_count(&self, line: u8) -> R<super::Value> {
        self.use_line(line)?;
        let mode = super::series::SCAN_SLOTS[line as usize];
        Ok(Reduced(Rc::new(super::Series::matches(mode, u32::MAX as u64))))
    }

    pub(super) fn repeat(
        &mut self,
        plan: &Progress,
        args: &[super::Value],
    ) -> R<Vec<super::Value>> {
        if self.data.is_some() || self.lines != u8::from(plan.input.is_some()) || args.len() != plan.arity {
            return reject("expected one terminal byte_walk loop");
        }
        if plan.input.is_some_and(|i| !matches!(args[i], InputLine(0))) {
            return reject("byte_walk loop requires one input line");
        }
        let mut state = args[plan.state].clone();
        if let Some(ids) = &plan.remap {
            let Num(s) = state else {
                return reject("expected constant byte_walk state");
            };
            if s.fract() != 0. || !(0.0..ids.len() as f64).contains(&s) {
                return reject("byte_walk start outside original table");
            }
            state = Num(ids[s as usize] as f64);
        }
        self.start_scan(&plan.data, &[args[plan.pos].clone(), state])?;
        self.repeat = true;
        if plan.counters.is_empty() {
            return Ok(Vec::new());
        }
        self.start.1 *= plan.scale;
        self.tally = Some(match plan.checked {
            OnFailure::Capture(i, ref text) if i == plan.pos => {
                // The full hex line is checked before any transition. Once
                // started, the verified cursor never exceeds the input.
                OnFailure::Exit(self.start.0 as u8, text.clone())
            }
            OnFailure::Capture(i, ref text) => match args[i] {
                Count => OnFailure::Affine(1, 255, text.clone()),
                Linear(a, b) => OnFailure::Affine(a as u8, (b - a) as u8, text.clone()),
                Num(n) if n.fract() == 0.0 && (0.0..=255.0).contains(&n) => {
                    OnFailure::Exit(n as u8, text.clone())
                }
                _ => return reject("unsupported byte_walk failure status"),
            },
            _ => plan.checked.clone(),
        });
        self.weights = plan.weights;
        let length = if self.lines != 0 {
            16 << 20
        } else {
            plan.data.split_whitespace().nth(1).and_then(index).unwrap()
        };
        let bytes = length.saturating_sub(self.start.0) as u64;
        let mut values = args.to_vec();
        for (slot, (counter, max_weight)) in plan.counters.iter().enumerate() {
            if !matches!(args[*counter], Num(0.0)) {
                return reject("byte_walk accumulators must start at zero");
            }
            // Even adversarial input can contribute only once per byte per slot.
            let bound = bytes * u64::from(*max_weight);
            if bound > 1 << 53 {
                return reject("byte_walk weights exceed exact integer range");
            }
            let mode = if slot == 0 { "matches" } else { "second" };
            values[*counter] = Reduced(Rc::new(super::Series::matches(mode, bound)));
        }
        Ok(plan.results.iter().map(|&i| values[i].clone()).collect())
    }

    pub(super) fn print_totals(&mut self, i: u8, j: u8) -> R<()> {
        if (self.tally.is_none() && !self.fields.get()) || self.totals.replace((i, j)).is_some() {
            return reject("expected one pair of scan totals");
        }
        Ok(())
    }

    pub(super) fn step(&mut self, data: &Rc<str>, args: &[super::Value]) -> R<usize> {
        if self.repeat {
            return reject("scan after a byte_walk loop");
        }
        // On invalid hex or a short line, the machine leaves both destinations
        // untouched. Prove they already hold the starting cursor.
        let pair = match (self.lines, args) {
            (0, [_, _]) => args,
            (1, [Num(p), Num(s), InputLine(0), Num(x), Num(y)]) if p == x && s == y => &args[..2],
            (1, [Field(a, 0), Field(b, 1), InputLine(0), Field(x, 0), Field(y, 1)])
                if a == x && b == y =>
            {
                &args[..2]
            }
            _ => return reject("byte_walk must resume the input cursor in place"),
        };
        self.start_scan(data, pair)
    }

    fn start_scan(&mut self, data: &Rc<str>, args: &[super::Value]) -> R<usize> {
        if self.fields.get() {
            return reject("cannot mix field counts with byte_walk");
        }
        match (self.data.as_ref(), args) {
            (None, [Num(p), Num(s)]) => {
                let mut fields = data.split_whitespace();
                let states = fields.next().and_then(index).unwrap_or(0);
                let length = fields.next().and_then(index).unwrap_or(0);
                let limit = if self.lines != 0 {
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
        if self.fields.get() {
            return Some(format!("fields {}", self.lines));
        }
        if let Some((bad_code, bad_text)) = &self.malformed {
            let OnFailure::Exit(short_code, short_text) = self.tally.as_ref()? else { return None };
            let payload = |s: &str| if s.is_empty() { "-".to_owned() } else { hex(s.as_bytes()) };
            return Some(format!("{} scanerrors {} {bad_code} {} {short_code} {} {} {}",
                self.row()?, self.weights.unwrap_or(0), bad_text.len(), short_text.len(),
                payload(bad_text), payload(short_text)));
        }
        let mode = match self.tally.as_ref()? {
            OnFailure::Continue => "count",
            OnFailure::Capture(..) => return None,
            OnFailure::Affine(scale, bias, text) => {
                if !text.is_empty() {
                    return Some(format!("{} failmsg {} {scale} {bias} {} {}",
                        self.row()?, self.weights.unwrap_or(0), text.len(), hex(text.as_bytes())));
                }
                return Some(format!(
                    "{} failcode {} {scale} {bias}",
                    self.row()?,
                    self.weights.unwrap_or(0)
                ));
            }
            OnFailure::Exit(1, text) if text.is_empty() => "checked",
            OnFailure::Exit(code, text) => {
                return Some(format!(
                    "{} handle {} {code} {} {}",
                    self.row()?,
                    self.weights.unwrap_or(0),
                    text.len(),
                    hex(text.as_bytes())
                ));
            }
        };
        let mut row = format!("{} {mode}", self.row()?);
        if let Some(offset) = self.weights {
            row.push_str(&format!(" {offset}"))
        }
        Some(row)
    }

    pub(super) fn finish(&self) -> R<Option<String>> {
        if self.malformed.is_some() && (self.start.0 == u32::MAX as usize
            || !matches!(self.tally, Some(OnFailure::Exit(..)))) {
            return reject("separate hex diagnostics require a checked scan and a distinct cursor");
        }
        if self.tally.is_some() || self.fields.get() {
            return Ok(self.totals.map(|(i, j)| format!("duet {i} {j}")));
        }
        if self.lines != 0 && self.data.is_none() {
            return reject("expected byte_walk or a whitespace field count");
        }
        if !self.repeat && self.printed != self.runs {
            return reject("print the byte_walk offset and state together");
        }
        Ok(self.row())
    }

    fn row(&self) -> Option<String> {
        let op = if self.lines != 0 { "livewalk" } else { "walk" };
        let count = if self.repeat { 0 } else { self.runs };
        self.data
            .as_ref()
            .map(|d| format!("{op} {} {} {count} {d}", self.start.0, self.start.1))
    }
}

#[derive(Clone)]
enum OnFailure {
    Continue,
    Exit(u8, Rc<str>),
    Capture(usize, Rc<str>),
    Affine(u8, u8, Rc<str>),
}

pub(super) struct Progress {
    arity: usize,
    input: Option<usize>,
    pos: usize,
    state: usize,
    counters: Vec<(usize, u32)>,
    weights: Option<usize>,
    scale: usize,
    remap: Option<Vec<u16>>,
    results: Vec<usize>,
    data: Rc<str>,
    checked: OnFailure,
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

// The state is in range on every advancing edge. Both the bounds test
// and the lookup must cover every state so the old value is never used.
fn column(mut list: &Ex) -> Option<Vec<f64>> {
    let mut values = Vec::new();
    while let App(P::LPush, push) = list {
        let [prior, App(P::VN, item)] = push.as_slice() else {
            return None;
        };
        let [N(v)] = item.as_slice() else { return None };
        values.push(*v);
        list = prior;
    }
    if !matches!(list, App(P::LNew,v) if v.is_empty()) {
        return None;
    }
    values.reverse();
    Some(values)
}

fn lookup(expr: &[Ex], state: u32, n: usize) -> Option<Vec<f64>> {
    let [App(P::LHas, has), App(P::LGet, get), _] = expr else {
        return None;
    };
    let [haystack, Var(i)] = has.as_slice() else {
        return None;
    };
    let [list, Var(j)] = get.as_slice() else {
        return None;
    };
    if *i != state || *j != state || column(haystack)?.len() != n {
        return None;
    }
    let values = column(list)?;
    (values.len() == n).then_some(values)
}

fn weight(x: f64) -> Option<i32> {
    (x.fract() == 0. && x >= i32::MIN as f64 && x <= i32::MAX as f64).then_some(x as i32)
}

struct Change {
    slot: usize,
    acc: u32,
    next: u32,
}

// Each update consumes an independent, complete group of statements.
// No update may observe the other accumulator or depend on the last byte.
fn update(body: &[Stmt], change: &Change, state: u32, n: usize) -> Option<Vec<i32>> {
    if let [Stmt::Let(dst, _, App(P::If, expr)), middle @ .., Stmt::Let(out, _, App(P::Add, args))] = body {
        // Beyond the finite value-domain limit the evaluator keeps an
        // absence check. A complete numeric column indexed by the proven
        // state cannot select the absent arm. Verify both uses of the item.
        let item = match middle {
            [] => dst,
            [Stmt::Let(id, _, App(P::If, guard))] if matches!(guard.as_slice(),
                [App(P::IsX, check), App(P::VT, fallback), Var(v)]
                if v == dst && var(check, dst)
                    && matches!(fallback.as_slice(), [Str(s)] if s.as_ref() == "404")) => id,
            _ => return None,
        };
        if *out != change.next
            || !matches!(args.as_slice(),[Var(v),App(P::VNum,x)] if *v==change.acc && var(x,item))
        {
            return None;
        }
        return lookup(expr, state, n)?.into_iter().map(weight).collect();
    }
    let [test @ .., Stmt::Branch {
        c: Var(flag),
        t,
        e,
        outs,
    }] = body
    else {
        return None;
    };
    let [Stmt::Let(sum, _, App(P::Add, args))] = t.stmts.as_slice() else {
        return None;
    };
    let [Var(v), N(k)] = args.as_slice() else {
        return None;
    };
    if *v != change.acc
        || !matches!(outs.as_slice(),[(out,_)] if *out==change.next)
        || !yields(t, &[*sum])
        || !e.stmts.is_empty()
        || !yields(e, &[change.acc])
    {
        return None;
    }
    let delta = weight(*k)?;
    match test {
        [Stmt::Let(id, _, App(P::NEq, cmp))] if id == flag => {
            let [Var(v), N(k)] = cmp.as_slice() else {
                return None;
            };
            if *v != state || k.fract() != 0. || !(0.0..n as f64).contains(k) {
                return None;
            }
            let mut values = vec![0; n];
            values[*k as usize] = delta;
            Some(values)
        }
        [Stmt::Let(dst, _, App(P::If, expr)), Stmt::Let(id, _, App(P::Gt, cmp))]
            if id == flag && matches!(cmp.as_slice(),[App(P::VNum,x),N(0.0)] if var(x,dst)) =>
        {
            Some(
                lookup(expr, state, n)?
                    .into_iter()
                    .map(|x| if x > 0. { delta } else { 0 })
                    .collect(),
            )
        }
        _ => None,
    }
}

struct Layout {
    data: Rc<str>,
    scale: usize,
    remap: Option<Vec<u16>>,
    weights: Option<usize>,
    counters: Vec<(usize, u32)>,
}

// A decision tree can revisit the same loop in many continuations.
// Cache only its immutable layout. The actual cursor and input are
// still checked for each call by Scan::repeat.
#[derive(Default)]
pub(super) struct Plans<'a> {
    pub(super) columns: bool,
    stages: Option<&'a std::path::Path>,
    cache: std::cell::RefCell<std::collections::HashMap<usize, Option<Rc<Progress>>>>,
}

impl<'a> Plans<'a> {
    pub(super) fn new(stages: Option<&'a std::path::Path>) -> Self {
        Self {
            stages,
            ..Self::default()
        }
    }

    pub(super) fn get(&self, funs: &[Option<Fun>], id: usize) -> Option<Rc<Progress>> {
        funs.get(id)?.as_ref()?;
        self.cache
            .borrow_mut()
            .entry(id)
            .or_insert_with(|| progress(funs, id, self.stages).map(Rc::new))
            .clone()
    }
}

// Slang proposes a partition. Only totals escape this loop, so equality
// of both deltas and every labeled successor class proves equivalence.
fn compact_weights(
    bytes: &mut Vec<u8>,
    width: usize,
    offset: &mut usize,
    pairs: &[[i32; 2]],
    stages: Option<&std::path::Path>,
) -> Option<Vec<u16>> {
    use crate::bend::llvm::run_stage;
    let row = width * 2;
    let table = &bytes[256..*offset];
    let mut input = std::collections::VecDeque::from(["refine".into(), width.to_string()]);
    for slot in 0..2 {
        input.push_back(pairs.iter().map(|p| p[slot].to_string()).collect::<Vec<_>>().join(" "));
    }
    for data in table.chunks_exact(row) {
        let mut line = String::new();
        for cell in data.chunks_exact(2) {
            let target = u16::from_le_bytes([cell[0], cell[1]]) & 32767;
            write!(line, "{target} ").ok()?;
        }
        input.push_back(line);
    }
    let output = run_stage(stages, walk_stage(stages, "walk-refine"), input).ok()?;
    let ids = verify_partition(table, row, pairs, &output)?;
    // Pack first representatives in place, preserving inline input.
    let mut dest = 256;
    for (i, &id) in ids.iter().enumerate() {
        if dest != 256 + id as usize * row {
            continue;
        }
        let src = 256 + i * row;
        bytes.copy_within(src..src + row, dest);
        dest += row;
    }
    for cell in bytes[256..dest].chunks_exact_mut(2) {
        let word = u16::from_le_bytes([cell[0], cell[1]]);
        let mapped = ids[(word & 32767) as usize] | (word & 32768);
        cell.copy_from_slice(&mapped.to_le_bytes());
    }
    bytes.copy_within(*offset.., dest);
    bytes.truncate(bytes.len() - (*offset - dest));
    *offset = dest;
    Some(ids)
}

fn verify_partition(
    table: &[u8],
    row: usize,
    pairs: &[[i32; 2]],
    output: &str,
) -> Option<Vec<u16>> {
    let ids: Vec<u16> = output.split_whitespace()
        .map(str::parse).collect::<Result<_, _>>().ok()?;
    if ids.len() != pairs.len() || table.len() != row * ids.len() {
        return None;
    }
    let mapped = |cell: &[u8]| {
        let word = u16::from_le_bytes([cell[0], cell[1]]);
        ids[(word & 32767) as usize] | (word & 32768)
    };
    let mut reps: Vec<usize> = Vec::new();
    for (i, &id) in ids.iter().enumerate() {
        if id as usize == reps.len() {
            reps.push(i);
            continue;
        }
        let j = *reps.get(id as usize)?;
        let targets = |k: usize| table[k * row..(k + 1) * row].chunks_exact(2).map(mapped);
        if pairs[i] != pairs[j] || !targets(i).eq(targets(j)) {
            return None;
        }
    }
    (reps.len() < ids.len()).then_some(ids)
}

fn layout(
    data: &str,
    mut body: &[Stmt],
    changes: &[Change],
    state: u32,
    stages: Option<&std::path::Path>,
) -> Option<Layout> {
    let mut fields = data.split_whitespace();
    let n = index(fields.next()?)?;
    let len = fields.next()?;
    let width = index(fields.next()?)?;
    let mut offset = index(fields.next()?)?;
    let mut bytes: Vec<_> = hex_octets(fields.next()?).collect();
    let mut counters = Vec::new();
    let mut pairs = vec![[0i32; 2]; n];
    for slot in 0..changes.len() {
        let (change, values, size) = changes.iter().find_map(|change| {
            [2, 3]
                .into_iter()
                .find_map(|size| Some((change, update(body.get(..size)?, change, state, n)?, size)))
        })?;
        if counters.iter().any(|&(i, _)| i == change.slot) {
            return None;
        }
        let bound = values.iter().map(|x| x.unsigned_abs()).max()?;
        counters.push((change.slot, bound));
        for (pair, value) in pairs.iter_mut().zip(values) {
            pair[slot] = value
        }
        body = &body[size..];
    }
    if !body.is_empty() {
        return None;
    }
    // Retain the one-bit path for a single unit counter, including 0/1 lists.
    let unit = counters.len() == 1 && pairs.iter().all(|x| matches!(x[0], 0 | 1));
    let mode = if unit { "unit" } else { "weighted" };
    let mask = pairs
        .iter()
        .map(|p| if *p == [0, 0] { "0" } else { "1" })
        .collect::<Vec<_>>()
        .join(" ");
    let mut input = std::collections::VecDeque::from([mode.into(), width.to_string(), mask]);
    if !unit {
        for i in 0..2 {
            input.push_back(
                pairs
                    .iter()
                    .map(|p| p[i].to_string())
                    .collect::<Vec<_>>()
                    .join(" "),
            );
        }
    }
    use crate::bend::llvm::run_stage;
    let name = if unit { "walk-unit" } else { "walk-weighted" };
    let stage = walk_stage(stages, name);
    let output = run_stage(stages, stage, input).ok()?;
    let mut fields = output.split_whitespace();
    let stride = index(fields.next()?)?;
    let scale = match stride {
        0 if unit && (n - 1) * width < 32768 => width,
        s if s == width => 1,
        _ => return None,
    };
    // Validate once per state. The cell pass only substitutes verified words.
    let mut replacements = Vec::with_capacity(n);
    for (id, pair) in pairs.iter().enumerate() {
        let word = fields.next()?;
        let bits = u16::from_str_radix(word, 16).ok()?.swap_bytes();
        if word.len() != 4
            || (bits & 32767) as usize != id * scale
            || (bits >= 32768) != (*pair != [0, 0])
        {
            return None;
        }
        replacements.push(bits);
    }
    for cell in bytes.get_mut(256..offset)?.chunks_exact_mut(2) {
        let entry = u16::from_le_bytes([cell[0], cell[1]]);
        let replacement = *replacements.get((entry & 32767) as usize)?;
        // A non-stop can be returned at EOF. Never charge it on each visit.
        if replacement >= 32768 && entry < 32768 {
            return None;
        }
        cell.copy_from_slice(&replacement.to_le_bytes());
    }
    let remap = if !unit && n > 256 && offset + n * 8 > 32768 {
        if offset != 256 + n * width * 2 || width == 0 {
            return None;
        }
        compact_weights(&mut bytes, width, &mut offset, &pairs, stages)
    } else {
        None
    };
    let weights = (!unit).then_some(bytes.len());
    let mut kept = 0;
    if !unit {
        for (i, pair) in pairs.into_iter().enumerate() {
            let word = fields.next()?;
            if word.len() != 16 {
                return None;
            }
            let raw = u64::from_str_radix(word, 16).ok()?.to_be_bytes();
            if i32::from_le_bytes(raw[..4].try_into().ok()?) != pair[0]
                || i32::from_le_bytes(raw[4..].try_into().ok()?) != pair[1]
            {
                return None;
            }
            if remap.as_ref().is_none_or(|ids| ids[i] as usize == kept) {
                bytes.extend(raw);
                kept += 1;
            }
        }
    }
    if fields.next().is_some() {
        return None;
    }
    let n = if unit { n } else { kept };
    let data = format!("{n} {len} {stride} {offset} {}", hex(&bytes)).into();
    Some(Layout {
        data,
        scale,
        remap,
        weights,
        counters,
    })
}

// Verify the complete residual loop including both returns and the tail
// edge. No extra effects or changes to the input may be elided.
fn progress(funs: &[Option<Fun>], id: usize, stages: Option<&std::path::Path>) -> Option<Progress> {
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
        [] => OnFailure::Continue,
        [Stmt::Let(ok, _, App(P::FxOk, check)), Stmt::Branch {
            c: Var(cond),
            t,
            e,
            outs,
        }] if ok == cond
            && var(check, raw)
            && outs.is_empty()
            && t.stmts.is_empty()
            && yields(t, &[]) =>
        {
            let text = match e.stmts.as_slice() {
                [] => Rc::from(""),
                [Stmt::Write(Str(s))] if s.len() <= 4096 => s.clone(),
                _ => return None,
            };
            match &e.end {
                End::Exit(N(code)) if code.fract() == 0.0 && (0.0..=255.0).contains(code) => {
                    OnFailure::Exit(*code as u8, text)
                }
                End::Exit(Var(v)) => {
                    OnFailure::Capture(fun.params.iter().position(|(id, _)| id == v)?, text)
                }
                _ => return None,
            }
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
    let mut changes = Vec::new();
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
        } else if next != original {
            if changes.len() == 2 || input == Some(i) {
                return None;
            }
            changes.push(Change {
                slot: i,
                acc: *original,
                next: *next,
            });
        }
    }
    // Only the pre-scan cursor or an invariant may supply the exit code.
    if let OnFailure::Capture(i, _) = checked {
        if i != pos_slot && !matches!(args[i], Var(id) if id == fun.params[i].0) {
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
    let layout = if changes.is_empty() {
        if !matches!(checked, OnFailure::Continue)
            || !results.is_empty()
            || !prints(body, pos, state)
        {
            return None;
        }
        Layout {
            data: data.clone(),
            scale: 1,
            remap: None,
            weights: None,
            counters: vec![],
        }
    } else {
        if !changes.iter().all(|change| results.contains(&change.slot)) {
            return None;
        }
        layout(data, body, &changes, *state, stages)?
    };
    Some(Progress {
        arity: args.len(),
        pos: pos_slot,
        state: state_slot,
        input,
        results,
        counters: layout.counters,
        scale: layout.scale,
        remap: layout.remap,
        weights: layout.weights,
        data: layout.data,
        checked,
    })
}

#[cfg(test)]
mod tests {
    #[test]
    fn identical_rows_need_both_deltas_to_match() {
        let mut bytes = vec![0; 256];
        for state in [2u16, 0x8003, 0x8003, 0x8003, 0x8003, 0] {
            bytes.extend(state.to_le_bytes());
        }
        let mut end = bytes.len();
        bytes.extend([0xfa, 0xce]);
        let pairs = [[0, 0], [1, 2], [1, 2], [1, 3], [0, 3], [0, 0]];
        let ids = super::compact_weights(&mut bytes, 1, &mut end, &pairs, None).unwrap();
        assert_eq!(ids, [0, 1, 1, 2, 3, 4]);
        assert_eq!(end, 266);
        assert_eq!(
            &bytes[256..],
            &[1, 0, 2, 128, 2, 128, 2, 128, 0, 0, 0xfa, 0xce]
        );
    }

    #[test]
    fn slang_refines_cycles_and_propagates_late_differences() {
        // Two isomorphic cycles and a chain ending in a distinct weight.
        let mut bytes = vec![0; 256];
        for state in [0x8002u16, 0x8003, 0, 1, 5, 6, 0x8007, 0x8007] {
            bytes.extend(state.to_le_bytes());
        }
        let mut end = bytes.len();
        let pairs = [[0, 0], [0, 0], [1, -2], [1, -2], [0, 0], [0, 0], [0, 0], [1, 3]];
        let ids = super::compact_weights(&mut bytes, 1, &mut end, &pairs, None).unwrap();
        assert_eq!(ids, [0, 0, 1, 1, 2, 3, 4, 5]);
        assert_eq!(&bytes[256..], &[1, 128, 0, 0, 3, 0, 4, 0, 5, 128, 5, 128]);
    }

    #[cfg(all(target_arch = "x86_64", target_os = "linux"))]
    #[test]
    fn ordinary_refiner_packs_production_walk_tables() {
        use std::{fs, os::unix::fs::PermissionsExt};
        let dir = std::env::temp_dir().join(format!("s3-loops-{}", std::process::id()));
        fs::create_dir(&dir).unwrap();
        let path = dir.join("walk-refine");
        let source = include_str!("../../../../examples/standalone-refine.s");
        fs::write(&path, super::super::build_loops(source, None).unwrap()).unwrap();
        fs::set_permissions(&path, fs::Permissions::from_mode(0o700)).unwrap();
        let mut bytes = vec![0; 256];
        for target in [0x8002u16, 0x8003, 0, 1, 5, 6, 0x8007, 0x8007] {
            bytes.extend(target.to_le_bytes());
        }
        let mut end = bytes.len();
        bytes.extend([0xfa, 0xce]);
        let pairs = [[0, 0], [0, 0], [1, -2], [1, -2], [0, 0], [0, 0], [0, 0], [1, 3]];
        let result = super::compact_weights(&mut bytes, 1, &mut end, &pairs, Some(&dir));
        fs::remove_dir_all(dir).unwrap();
        assert_eq!(result.unwrap(), [0, 0, 1, 1, 2, 3, 4, 5]);
        assert_eq!(&bytes[256..], &[1, 128, 0, 0, 3, 0, 4, 0, 5, 128, 5, 128, 0xfa, 0xce]);
    }

    #[cfg(all(target_arch = "x86_64", target_os = "linux"))]
    #[test]
    fn ordinary_refiner_packs_changing_wide_tables() {
        use std::{fs, os::unix::fs::PermissionsExt};
        let dir = std::env::temp_dir().join(format!("s3-wide-{}", std::process::id()));
        let reference = dir.join("specialized");
        fs::create_dir_all(&reference).unwrap();
        let source = include_str!("../../../../examples/standalone-refine.s");
        for (folder, image) in [
            (&dir, super::super::build_loops(source, None).unwrap()),
            (&reference, super::super::build_refine().unwrap()),
        ] {
            let path = folder.join("walk-refine");
            fs::write(&path, image).unwrap();
            fs::set_permissions(path, fs::Permissions::from_mode(0o700)).unwrap();
        }

        // Two states per row, two refinement rounds at the cell limit.
        // Two interior edits split the even class three ways. Distinct
        // rows reach those edits in different columns on the next pass.
        const WIDTH: usize = 256;
        let weights: Vec<_> = (0..2048).map(|i| {
            if i / 2 % 2 == 0 { [0, 0] } else { [-7, 11] }
        }).collect();
        for collisions in [false, true] {
            let mut table: Vec<u8> = (0..=255).collect();
            let mut expected = table.clone();
            for row in 0..1024u16 {
                let start = table.len();
                for column in 0..WIDTH {
                    let mut to = (row + column as u16) % 1024;
                    if matches!((row, column), (2, 20) | (4, 22)) {
                        to ^= 1;
                    }
                    // The sampled columns all agree in the second case.
                    if collisions && matches!(column, 0 | 1 | 255) {
                        to = 0;
                    }
                    let stop = (to % 2) << 15;
                    table.extend((stop | (2 * to + 1)).to_le_bytes());
                    expected.extend((stop | to).to_le_bytes());
                }
                table.extend_from_within(start..);
            }
            let end = table.len();
            let packed_end = expected.len();
            let inline = [0, 255, 128, 0, 17];
            table.extend(inline);
            expected.extend(inline);
            for folder in [&reference, &dir] {
                let mut actual = table.clone();
                let mut offset = end;
                let ids = super::compact_weights(
                    &mut actual, WIDTH, &mut offset, &weights, Some(folder),
                ).unwrap();
                assert!(ids.iter().copied().eq((0..2048u16).map(|i| i / 2)));
                assert_eq!(offset, packed_end);
                assert_eq!(actual.len(), expected.len());
                let mismatch = actual.iter().zip(&expected).position(|(a, b)| a != b);
                assert_eq!(mismatch, None, "{folder:?}, collisions={collisions}");
            }
        }
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn reject_invalid_stage_partitions() {
        let pairs = [[0, 0], [0, 0], [1, -2]];
        let rows = [0, 0, 2, 128, 2, 128];
        for proposal in ["0 0 1", "0 1 1", "0 2 2", "0 1", "1 1 1", "0 0 0 0"] {
            assert!(super::verify_partition(&rows, 2, &pairs, proposal).is_none());
        }
        assert!(super::verify_partition(&[0, 0, 0, 128], 2, &pairs[..2], "0 0").is_none());
    }

    fn plan(used: &[bool; 256], parents: &[usize]) -> Option<([u8; 256], usize, Vec<u8>)> {
        super::plan(
            used,
            parents,
            &vec![false; parents.len()],
            vec!["0".into(); parents.len()],
            None,
            &mut None,
        )
    }

    #[test]
    fn slang_orders_fallbacks_and_reserves_only_needed_classes() {
        let mut used = [false; 256];
        used[0] = true;
        used[255] = true;
        let parents = [0, 3, 0, 2, 3];
        let (classes, width, cells) = plan(&used, &parents).unwrap();
        assert_eq!((classes[0], classes[1], classes[255], width), (1, 0, 2, 3));
        assert_eq!(cells, vec![0; 30]);
        let (classes, width, _) = plan(&[true; 256], &[0]).unwrap();
        assert_eq!(width, 256);
        assert!(classes.iter().copied().eq(0..=255));
        let (classes, width, _) = plan(&[false; 256], &[0]).unwrap();
        assert_eq!((classes, width), ([0; 256], 1));
        assert!(plan(&used, &[0, 2, 1]).is_none());
        assert!(plan(&used, &[0, 1]).is_none());
        assert!(plan(&[true; 256], &[0; 2049]).is_none());
    }

    #[test]
    fn packed_rows_inherit_first_duplicate_and_root_stop() {
        let mut used = [false; 256];
        used[97] = true;
        used[98] = true;
        let (_, width, cells) = super::plan(
            &used,
            &[0, 3, 0, 2],
            &[true, false, true, false],
            ["2 97 1 97 2", "0", "1 98 3", "1 97 2"]
                .map(String::from)
                .into(),
            None,
            &mut None,
        )
        .unwrap();
        assert_eq!(width, 3);
        let root = 0x8000u16;
        let expected = [
            root,
            1,
            root,
            root,
            root + 2,
            3,
            root,
            1,
            3,
            root,
            root + 2,
            3,
        ];
        assert_eq!(
            cells,
            expected
                .into_iter()
                .flat_map(u16::to_le_bytes)
                .collect::<Vec<_>>()
        );
    }
}
