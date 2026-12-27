//! A materialized numeric or packed row and its ordered, checked overwrites.
//! Slots 0..15 follow SCAN_SLOTS, 16 is argc, 17 a constant and 18 a saved index.
use super::*;

#[derive(Clone)]
pub(super) enum Address {
    Direct(u8, i32),
    Indirect(Rc<Read>),
    Search(Rc<GroupLookup>),
    Wrapped(Rc<Read>, i32, Vec<Rc<Read>>, u8),
}

impl PartialEq for Address {
    fn eq(&self, other: &Self) -> bool {
        match (self, other) {
            (Self::Direct(a, b), Self::Direct(c, d)) => (a, b) == (c, d),
            (Self::Indirect(a), Self::Indirect(b)) => Rc::ptr_eq(a, b),
            (Self::Search(a), Self::Search(b)) => Rc::ptr_eq(a, b),
            (Self::Wrapped(a, k, x, i), Self::Wrapped(b, m, y, j)) =>
                i == j && k == m && Rc::ptr_eq(a, b) && x.len() == y.len()
                    && x.iter().zip(y).all(|(left, right)| Rc::ptr_eq(left, right)),
            _ => false,
        }
    }
}

fn number(v: &Value) -> R<i32> {
    match v {
        Num(n) => series::integer(*n),
        Text(t) => match t.parse::<i32>() {
            Ok(n) if n.to_string() == *t => Ok(n),
            _ => reject("expected canonical integer cell"),
        },
        _ => reject("expected integer cell"),
    }
}

impl Address {
    pub(super) fn new(v: &Value) -> R<Self> {
        match v {
            ReadCell(r) if r.numeric() => Ok(Self::Indirect(r.clone())),
            Group(g) => Ok(Self::Search(g.clone())),
            CellRemainder(r, k, add, s) => Ok(Self::Wrapped(r.clone(), *k, add.clone(), *s)),
            LoopIndex(slot, delta) => Ok(Self::Direct(*slot, *delta)),
            Count => Ok(Self::Direct(16, -1)),
            Num(n) => Ok(Self::Direct(17, series::integer(*n)?)),
            Reduced(xs) => {
                let (slot, offset) = xs.index_slot()?;
                Ok(Self::Direct(slot, offset))
            }
            _ => reject("unsupported runtime list index"),
        }
    }
}

// Numeric cells occupy one word. Packed records hold one or more four-byte
// tokens, separated by a single space only when rendered as Slang text.
#[derive(Clone, Copy, PartialEq, Eq)]
enum Layout {
    Number,
    Packed(usize),
    Matrix(usize),
    RuntimeMatrix(u8),
}
impl Layout {
    fn width(self) -> usize {
        match self {
            Self::Number => 1,
            Self::RuntimeMatrix(_) => unreachable!("stride comes from the input frame"),
            Self::Packed(n) | Self::Matrix(n) => n,
        }
    }

    fn literal(self, v: &Value) -> R<Vec<i32>> {
        if let Self::RuntimeMatrix(_) = self {
            return match v {
                Text(s) if s.is_empty() => Ok(Vec::new()),
                _ => reject("runtime-width lookups need an empty fallback row"),
            };
        }
        if let Self::Matrix(width) = self {
            if width == 1 && matches!(v, Num(_)) {
                return Ok(vec![number(v)?]);
            }
            let Text(text) = v else { return reject("expected numeric fallback row") };
            let cells = text.split_whitespace()
                .map(|t| number(&Text(t.into()))).collect::<R<Vec<_>>>()?;
            if cells.len() != width {
                return reject("fallback row must match input width");
            }
            return Ok(cells);
        }
        let Self::Packed(width) = self else {
            return Ok(vec![number(v)?]);
        };
        let text = match v {
            Text(s) => s.clone(),
            Num(n) => fmt_num(*n),
            _ => return reject("expected packed literal"),
        };
        let mut words = Vec::new();
        for token in text.split(' ') {
            if token.len() != 4 || !token.bytes().all(|b| b.is_ascii_hexdigit()) {
                return reject("expected four-digit packed cells");
            }
            words.push(i32::from_le_bytes(token.as_bytes().try_into().unwrap()));
        }
        if words.len() != width {
            return reject("inconsistent packed row width");
        }
        Ok(words)
    }
}

#[derive(Clone)]
pub(super) struct Read {
    row: Rc<Row>,
    index: Address,
    fallback: Vec<i32>,
}

#[derive(Clone)]
enum Source {
    Literal(Vec<i32>),
    Next,
    Item(Rc<Read>),
    Joined(Rc<Row>),
    Select(Rc<Choice>),
    Lookup(Rc<GroupLookup>),
}

pub(super) struct Choice {
    lhs: Rc<Read>,
    rhs: Rc<Read>,
    yes: Source,
    no: Source,
}

impl Source {
    fn numeric(value: Value) -> R<Self> {
        match value {
            ReadCell(r) if r.numeric() => Ok(Self::Item(r)),
            Chosen(choice) => Ok(Self::Select(choice)),
            _ => Ok(Self::Literal(vec![number(&value)?])),
        }
    }
}

#[derive(Clone)]
enum Write {
    Load(String),
    Seed(Rc<Row>, Option<i32>),
    Set(Address, Source),
    Fill(Address, i32),
    // Save a value from the current head row, then replace its head.
    Chain(Rc<Chain>, bool),
    Repeat(Address, Rc<Row>, Box<Write>, bool),
}

// Both projections share one execution. Keep the initial snapshots
// separate even when the program copied the same seed twice.
struct Chain {
    count: Address,
    heads: Rc<Row>,
    siblings: Rc<Row>,
    current: Rc<Row>,
    save: Write,
    replace: Write,
}

#[derive(Clone)]
pub(super) struct Row {
    pub(super) input: Option<u8>,
    layout: Layout,
    data: Rc<Vec<i32>>,
    inherited: Option<Read>,
    writes: Vec<Write>,
}

impl Row {
    // The input frame stays immutable. Each writable snapshot gets its own copy.
    pub(super) fn column(line: u8) -> Rc<Self> {
        Rc::new(Self {
            input: Some(line),
            layout: Layout::Number,
            data: Rc::new(vec![]),
            inherited: None,
            writes: vec![],
        })
    }

    pub(super) fn new(xs: &Value) -> R<Rc<Self>> {
        let (layout, data) = match xs {
            Indexed(row) => return Ok(row.clone()),
            Array(xs) => (Layout::Number, xs.literals()?.to_vec()),
            Cells(xs) => {
                let layout = if xs.iter().all(|v| number(&Value::from_cell(v)).is_ok()) {
                    Layout::Number
                } else {
                    Layout::Packed(xs[0].text().split(' ').count())
                };
                let mut data = Vec::new();
                for cell in xs.iter() {
                    data.extend(layout.literal(&Value::from_cell(cell))?);
                    if data.len() > 4096 {
                        return reject("runtime row too large");
                    }
                }
                (layout, data)
            }
            _ => return reject("expected materialized row"),
        };
        Ok(Rc::new(Self {
            input: None,
            layout,
            data: Rc::new(data),
            inherited: None,
            writes: vec![],
        }))
    }

    // Independently evaluated literals can match. Updated rows must be the
    // same snapshot, even if they happen to share their original data.
    pub(super) fn same(a: &Rc<Self>, b: &Rc<Self>) -> bool {
        Rc::ptr_eq(a, b)
            || (a.input == b.input
                && a.layout == b.layout
                && a.data == b.data
                && a.inherited.is_none()
                && b.inherited.is_none()
                && a.writes.is_empty()
                && b.writes.is_empty())
    }

    pub(super) fn matrix(&self) -> bool {
        matches!(self.layout, Layout::Matrix(_) | Layout::RuntimeMatrix(_))
    }

    pub(super) fn projected(&self) -> bool {
        self.inherited.as_ref().is_some_and(|r| matches!(r.row.layout, Layout::RuntimeMatrix(_)))
    }

    pub(super) fn len(&self) -> usize {
        if self.input.is_some() { return 0; }
        self.data.len() / self.layout.width()
    }

    // A known destination index can cause PE to rebuild a list as pushes.
    // Only extend a construction, never change the length seen by prior stores.
    pub(super) fn append(xs: &Value, value: &Value) -> R<Value> {
        let mut row = Self::new(xs)?;
        let r = Rc::make_mut(&mut row);
        let len = r.len();
        if r.input.is_some() || r.inherited.is_some()
            || r.writes.iter().any(|w| {
                !matches!(
                    w,
                    Write::Set(Address::Direct(17, i), _) if *i >= 0 && (*i as usize) < len
                )
            })
        {
            return reject("append after runtime mutation");
        }
        if len == 0 {
            r.layout = match value {
                ReadCell(read) if !read.row.matrix() => read.row.layout,
                RowText(src) if src.input.is_none() => Layout::Packed(src.len()),
                _ => return reject("expected runtime item"),
            };
        }
        let width = r.layout.width();
        if width == 0 || r.data.len() + width > 4096 {
            return reject("runtime row too large");
        }
        if matches!(value, ReadCell(_) | RowText(_)) {
            Rc::make_mut(&mut r.data).resize((len + 1) * width, 0);
            r.update(Address::Direct(17, len as i32), value)?;
        } else {
            Rc::make_mut(&mut r.data).extend(r.layout.literal(value)?);
        }
        Ok(Indexed(row))
    }

    pub(super) fn read(self: &Rc<Self>, index: Address, old: &Value) -> R<Value> {
        Ok(ReadCell(Rc::new(Read {
            row: self.clone(),
            index: index.clone(),
            fallback: match index {
                Address::Direct(17, i) if super::index(i as f64, self.len()).is_some() => {
                    vec![0; self.layout.width()]
                }
                _ => self.layout.literal(old)?,
            },
        })))
    }

    pub(super) fn update(&mut self, i: Address, value: &Value) -> R<()> {
        if self.matrix() || self.projected() { return reject("retained rows are immutable"); }
        let src = match value {
            Group(g) if self.layout == Layout::Number => Source::Lookup(g.clone()),
            Chosen(choice) if self.layout == Layout::Number => Source::Select(choice.clone()),
            ReadCell(r) if r.row.layout == self.layout => Source::Item(r.clone()),
            RowText(row)
                if row.layout == Layout::Packed(1) && self.layout == Layout::Packed(row.len()) =>
            {
                Source::Joined(row.clone())
            }
            _ => Source::Literal(self.layout.literal(value)?),
        };
        self.push(Write::Set(i, src))
    }

    pub(super) fn fill(&mut self, count: &Value, value: i32) -> R<()> {
        if self.layout != Layout::Number || self.projected() {
            return reject("expected numeric fill");
        }
        match count {
            Count => (),
            Reduced(xs) if xs.match_slot().is_some_and(|s| s < 8) => (),
            _ => return reject("unproven list fill count"),
        }
        self.push(Write::Fill(Address::new(count)?, value))
    }

    fn push(&mut self, write: Write) -> R<()> {
        if self.writes.len() >= 128 {
            return reject("runtime list exceeds 128 updates");
        }
        self.writes.push(write);
        Ok(())
    }

    fn extent(&self, literal: usize) -> String {
        match self.input {
            Some(line) => format!("c{line}"),
            None => literal.to_string(),
        }
    }

    pub(super) fn encode(self: &Rc<Self>) -> R<String> {
        if self.matrix() || self.projected() { return reject("split a retained row before printing"); }
        let mut plan = Plan::default();
        let offset = plan.row(self, 0)?;
        plan.point(offset);
        Ok(plan.finish(self.layout, self.extent(self.data.len())))
    }
}

impl Read {
    pub(super) fn numeric(&self) -> bool {
        self.row.layout == Layout::Number
    }

    pub(super) fn split(&self) -> R<Value> {
        let (layout, width) = match self.row.layout {
            Layout::Packed(w) => (Layout::Packed(1), w),
            Layout::Matrix(w) => (Layout::Number, w),
            Layout::RuntimeMatrix(_) => (Layout::Number, 0),
            _ => return reject("expected packed row"),
        };
        Ok(Indexed(Rc::new(Row {
            input: None,
            layout,
            data: Rc::new(vec![0; width]),
            inherited: Some(self.clone()),
            writes: vec![],
        })))
    }

    pub(super) fn encode(&self) -> R<String> {
        let mut plan = Plan::default();
        if self.row.matrix() { return reject("split a retained row before printing"); }
        plan.read(self, 0)?;
        Ok(plan.finish(self.row.layout, self.row.layout.width().to_string()))
    }
}

// Lay out each immutable snapshot once. The Slang stage receives word
// offsets, never pointers. A select leaves its source ready for a copy.
#[derive(Default)]
struct Plan {
    rows: HashMap<*const Row, usize>,
    words: Vec<i32>,
    copies: Vec<String>,
    after_read: Option<usize>,
    loop_bound: Option<(u8, i32)>,
    slots: usize,
    matrix_end: Option<usize>,
    ops: Vec<String>,
}

impl Plan {
    fn alloc(&mut self, words: &[i32]) -> R<usize> {
        let offset = self.words.len();
        if offset + words.len() > 16384 {
            return reject("runtime row storage exceeds 64 KiB");
        }
        self.words.extend_from_slice(words);
        Ok(offset)
    }

    fn point(&mut self, offset: usize) {
        self.ops.push(format!("point {offset}"));
    }

    // Save a destination index before computing the source. Indirect
    // reads can nest, so the stage consumes saved indices in LIFO order.
    fn address(&mut self, index: &Address, depth: usize) -> R<(u8, i32)> {
        match index {
            Address::Direct(slot, delta) => Ok((*slot, *delta)),
            Address::Wrapped(cell, stride, add, slot) => {
                // The body can run only when its own trip count is nonzero.
                // Slot seven may change at a streaming read, so exclude it.
                if *slot >= 7 || self.loop_bound != Some((*slot, 0)) {
                    return reject("index modulus must be the enclosing column length");
                }
                self.read(cell, depth + 1)?;
                if add.is_empty() {
                    self.ops.push(format!("wrapindex 0 c{slot} single"));
                } else {
                    self.ops.push("save 0".into());
                    for (i, rhs) in add.iter().enumerate() {
                        self.read(rhs, depth + 1)?;
                        let factor = if i == 0 { *stride } else { 1 };
                        self.ops.push(if i + 1 == add.len() {
                            format!("wrapindex 0 c{slot} {factor}")
                        } else {
                            format!("sumcell 0 {factor}")
                        });
                    }
                }
                Ok((18, 0))
            }
            Address::Search(g) => {
                self.source(&Source::Lookup(g.clone()), depth + 1)?;
                self.ops.push("save 0".into());
                Ok((18, 0))
            }
            Address::Indirect(read) => {
                self.read(read, depth + 1)?;
                self.ops.push("save 0".into());
                Ok((18, 0))
            }
        }
    }

    fn read(&mut self, r: &Read, depth: usize) -> R<()> {
        if depth > 128 {
            return reject("too many dependent indices");
        }
        // Fuse a split and lookup. An absent row is empty, so either
        // index missing must leave the same scalar fallback in place.
        if let Some(parent) = &r.row.inherited {
            if let Layout::RuntimeMatrix(line) = parent.row.layout {
                let base = self.row(&parent.row, depth + 1)?;
                let fallback = self.alloc(&r.fallback)?;
                let (i, a) = self.address(&parent.index, depth)?;
                self.ops.push(format!("rowid 0 {i} {a}"));
                let (j, b) = self.address(&r.index, depth)?;
                let count = parent.row.extent(0);
                self.ops.push(format!("cell {base} {count} {j} {b} {line} {fallback}"));
                return Ok(());
            }
        }
        let offset = self.row(&r.row, depth)?;
        let fallback = self.alloc(&r.fallback)?;
        let (slot, delta) = self.address(&r.index, depth)?;
        self.ops.push(format!(
            "select {offset} {} {slot} {delta} {} {fallback}",
            r.row.extent(r.row.len()),
            r.row.layout.width()
        ));
        Ok(())
    }

    fn row(&mut self, row: &Rc<Row>, depth: usize) -> R<usize> {
        if let Some(&base) = self.rows.get(&Rc::as_ptr(row)) {
            return Ok(base);
        }
        if depth > 128 || self.rows.len() >= 256 {
            return reject("too many dependent rows");
        }
        if let [Write::Chain(chain, head)] = row.writes.as_slice() {
            // The carried head parameter doubles as the completion marker.
            // Hoist construction before any loop reading either projection.
            if !self.rows.contains_key(&Rc::as_ptr(&chain.current)) {
                let heads = self.row(&chain.heads, depth + 1)?;
                let siblings = self.row(&chain.siblings, depth + 1)?;
                self.rows.insert(Rc::as_ptr(&chain.current), heads);
                let start = self.ops.len();
                let (slot, delta) = self.address(&chain.count, depth)?;
                self.ops.push(format!("begin 0 {slot} {delta}"));
                let enclosing = self.loop_bound.replace((slot, delta));
                self.write(&chain.save, siblings, &chain.siblings.extent(0), 1, depth + 1)?;
                self.write(&chain.replace, heads, &chain.heads.extent(0), 1, depth + 1)?;
                self.ops.push("end 0".into());
                self.loop_bound = enclosing;
                self.copies.extend(self.ops.drain(start..));
            }
            let source = if *head { &chain.heads } else { &chain.siblings };
            let base = self.rows[&Rc::as_ptr(source)];
            self.rows.insert(Rc::as_ptr(row), base);
            return Ok(base);
        }
        // Hoist copies out of nested loops. Reserve the first 16K words
        // for literals, then one disjoint 32K-word slice per snapshot.
        if let [Write::Load(failure)] = row.writes.as_slice() {
            if self.matrix_end.is_some() { return reject("only one retained input table"); }
            let base = 16384 + 8 * 32768;
            let slot = row.input.unwrap();
            if let Layout::RuntimeMatrix(line) = row.layout {
                self.copies.extend([
                    format!("bounds 0 c{slot} {line}"),
                    format!("begin 0 {slot} 0"),
                    "nextline 0".into(),
                    format!("retain {base} {line} {failure}"),
                    "end 0".into(),
                ]);
                self.matrix_end = Some(self.copies.len() - 1);
                self.rows.insert(Rc::as_ptr(row), base);
                return Ok(base);
            }
            let width = row.layout.width();
            let limit = 524288 / width;
            // Load the entire table before any lookup, even if the
            // consumer sits inside a loop with a zero trip count.
            self.copies.extend([
                format!("capacity 0 c{slot} {limit}"),
                format!("begin 0 {slot} 0"),
                "nextline 0".into(),
                format!("checkrow 0 {width} {failure}"),
                format!("store {base} c{slot} 19 0 {width}"),
                "end 0".into(),
            ]);
            self.matrix_end = Some(self.copies.len() - 1);
            self.rows.insert(Rc::as_ptr(row), base);
            return Ok(base);
        }
        let mut writes = row.writes.as_slice();
        let base = if let Some(line) = row.input {
            if self.slots >= 8 {
                return reject("too many live input row snapshots");
            }
            let base = 16384 + 32768 * self.slots;
            self.slots += 1;
            if let [Write::Seed(table, value), rest @ ..] = writes {
                // A copy gets independent storage but shares the checked reader.
                // Insert before its back edge even when only the seed is printed.
                self.row(table, depth + 1)?;
                let end = self.matrix_end.as_mut().unwrap();
                let source = match value {
                    Some(n) => format!("17 {n}"),
                    None => "19 0".into(),
                };
                self.copies.insert(*end, format!("seed {base} {source}"));
                *end += 1;
                writes = rest;
            } else {
                let copy = format!("copycolumn {base} {line}");
                if let Some(pos) = self.after_read.filter(|_| line == 7) {
                    // A nested edge loop may reference this row many times.
                    // Copy once after the outer read, before the inner loop.
                    self.ops.insert(pos, copy);
                } else {
                    self.copies.push(copy);
                }
            }
            base
        } else {
            self.alloc(&row.data)?
        };
        self.rows.insert(Rc::as_ptr(row), base);
        let len = row.len();
        let width = row.layout.width();
        if let Some(parent) = &row.inherited {
            self.read(parent, depth + 1)?;
            self.ops.push(format!("store {base} 1 17 0 {len}"));
        }
        for write in writes {
            self.write(write, base, &row.extent(len), width, depth)?;
            if self.ops.len() > 1024 {
                return reject("too many row operations");
            }
        }
        Ok(base)
    }

    fn write(
        &mut self,
        write: &Write,
        base: usize,
        len: &str,
        width: usize,
        depth: usize,
    ) -> R<()> {
        match write {
            Write::Load(_) | Write::Seed(..) => return reject("unexpected table load"),
            Write::Chain(..) => return reject("chain outputs are immutable"),
            Write::Repeat(count, current, body, reads_line) => {
                let (slot, delta) = self.address(count, depth)?;
                self.ops.push(format!("begin 0 {slot} {delta}"));
                let enclosing = self.loop_bound.replace((slot, delta));
                let prior = self.after_read;
                if *reads_line {
                    self.ops.push("nextline 0".into());
                    self.after_read = Some(self.ops.len());
                }
                // The carried parameter aliases the writable table, not
                // the immutable input snapshot captured before the loop.
                self.rows.insert(Rc::as_ptr(current), base);
                self.write(body, base, len, width, depth + 1)?;
                self.loop_bound = enclosing;
                self.after_read = prior;
                self.ops.push("end 0".into());
            }
            Write::Fill(addr, n) => {
                let (slot, delta) = self.address(addr, depth)?;
                self.ops
                    .push(format!("fill {base} {len} {slot} {delta} {n}"));
            }
            Write::Set(addr, src) => {
                let (slot, delta) = self.address(addr, depth)?;
                self.source(src, depth + 1)?;
                self.ops
                    .push(format!("store {base} {len} {slot} {delta} {width}"));
            }
        }
        Ok(())
    }

    fn source(&mut self, src: &Source, depth: usize) -> R<()> {
        if depth > 128 || self.ops.len() > 1024 {
            return reject("too many dependent row selections");
        }
        match src {
            Source::Item(r) => self.read(r, depth)?,
            Source::Joined(xs) => {
                let source = self.row(xs, depth)?;
                self.point(source);
            }
            Source::Next => {
                let pair = self.alloc(&[0, 0])?;
                self.point(pair);
            }
            Source::Literal(words) => {
                let source = self.alloc(words)?;
                self.point(source);
            }
            Source::Lookup(g) => {
                let keys = self.row(&g.keys, depth)?;
                let links = self.row(&g.links, depth)?;
                let result = self.alloc(&[-1])?;
                if let Layout::RuntimeMatrix(line) = g.keys.layout {
                    let (slot, delta) = self.address(&g.wanted.index, depth)?;
                    self.ops.push(format!("rowid 0 {slot} {delta}"));
                    self.read(&g.head, depth)?;
                    self.ops.push(format!("seekrow {keys} {} {line} {links} {result}", g.keys.extent(0)));
                    return Ok(());
                }
                self.read(&g.wanted, depth)?;
                self.ops.push("save 0".into());
                self.read(&g.head, depth)?;
                self.ops.push(format!("seekgroup {keys} {} {links} {result}", g.keys.extent(0)));
            }
            Source::Select(choice) => {
                self.read(&choice.lhs, depth)?;
                self.ops.push("save 0".into());
                self.read(&choice.rhs, depth)?;
                self.ops.push("save 0".into());
                self.source(&choice.yes, depth + 1)?;
                self.ops.push("hold 0".into());
                self.source(&choice.no, depth + 1)?;
                self.ops.push(if matches!(choice.yes, Source::Next) {
                    "picknext 0"
                } else {
                    "pickeq 0"
                }.into());
            }
        }
        Ok(())
    }

    fn finish(mut self, layout: Layout, count: String) -> String {
        let bytes: Vec<_> = self.words.iter().flat_map(|x| x.to_le_bytes()).collect();
        let data = if bytes.is_empty() {
            "-".into()
        } else {
            crate::data::hex(&bytes)
        };
        let mode = if layout == Layout::Number {
            "numbers"
        } else {
            "packed"
        };
        let opcode = if self.matrix_end.is_some() || self.slots != 0 {
            self.copies.append(&mut self.ops);
            self.ops = self.copies;
            if self.matrix_end.is_some() { "rowmatrix" } else { "rowcolumns" }
        } else if self.ops.iter().any(|op| op.starts_with("begin ")) {
            "rowloops"
        } else {
            "rowplan"
        };
        format!(
            "{opcode} {} {data} {} {} {mode} {count} 0",
            self.words.len(),
            self.ops.len(),
            self.ops.join(" ")
        )
    }
}

// Prove one counted tail loop. All captures except the output row, n and
// the optional reverse cursor must be passed through unchanged.
impl Path<'_> {
    pub(super) fn row_loop(&self, fun: &Fun, id: usize, actual: &[Value]) -> R<Vec<Value>> {
        self.row_outputs(fun, id, actual)
            .map(|outputs| outputs.into_iter().map(|(v, _)| v).collect())
    }

    // Return the parameter position for each proven unchanged output.
    // The outer loop can then verify captures forwarded by the inner call.
    fn row_outputs(
        &self,
        fun: &Fun,
        id: usize,
        actual: &[Value],
    ) -> R<Vec<(Value, Option<usize>)>> {
        use Stmt::{Branch, Call, Let};
        let fail = || Stop::Error("standalone: unrecognized loop or residual call".into());
        let [Let(test, _, Ex::App(P::Lt, cmp)), Branch {
            c: Ex::Var(flag),
            t,
            e,
            outs,
        }] = fun.body.stmts.as_slice()
        else {
            return Err(fail());
        };
        let [Ex::Var(i), bound] = cmp.as_slice() else {
            return Err(fail());
        };
        let End::Yield(base) = &e.end else {
            return Err(fail());
        };
        let [Let(next, _, Ex::App(P::Add, add)), body @ .., update,
             Call { f, args, outs: tail }] = t.stmts.as_slice() else { return Err(fail()) };
        // A conditional store may consume the next ordinal on one arm.
        // Both arms must write the same row and index. Only the ordinal
        // itself may change in addition to the destination and loop index.
        let mut ordinal = None;
        let (updated, operation, store) = match update {
            Let(v, _, Ex::App(op @ (P::LSet | P::LPush), store)) => (v, op, store),
            Branch { c, t: yes, e: no, outs } if !self.funs.is_empty() => {
                let [(counter, Ty::F), (out, Ty::L)] = outs.as_slice() else { return Err(fail()) };
                let [Let(inc, _, Ex::App(P::Add, sum)), Let(a, _, Ex::App(P::LSet, left))] =
                    yes.stmts.as_slice() else { return Err(fail()) };
                let [Let(read, _, fallback), Let(b, _, Ex::App(P::LSet, right))] =
                    no.stmts.as_slice() else { return Err(fail()) };
                let [Ex::Var(old), Ex::Num(1.)] = sum.as_slice() else { return Err(fail()) };
                let [Ex::Var(x), Ex::Var(j), Ex::App(P::VN, item)] = left.as_slice() else { return Err(fail()) };
                if !matches!(item.as_slice(), [Ex::Var(v)] if v == old)
                    || !matches!(right.as_slice(), [Ex::Var(y), Ex::Var(k), Ex::Var(v)] if x == y && j == k && v == read)
                    || !series::yields(yes, &[(*inc, Ty::F), (*a, Ty::L)])
                    || !series::yields(no, &[(*old, Ty::F), (*b, Ty::L)])
                { return Err(fail()); }
                ordinal = Some((*counter, *old, c, fallback));
                (out, &P::LSet, left)
            }
            _ => return Err(fail()),
        };
        let Some((list, _)) = fun
            .params
            .iter()
            .zip(args)
            .find_map(|(p, arg)| matches!(arg,Ex::Var(v) if v==updated).then_some(p))
        else {
            return Err(fail());
        };
        if test != flag
            || !e.stmts.is_empty()
            || *f != id
            || outs.len() != base.len()
            || tail.len() != base.len()
            || fun.outs.len() != base.len()
            || !series::yields(&fun.body, outs)
            || !series::yields(t, tail)
            || !matches!(add.as_slice(),[Ex::Var(v),Ex::Num(1.)] if v==i)
            || fun.params.len() != args.len()
            || actual.len() != args.len()
        {
            return Err(fail());
        }
        let param = |v: &u32| fun.params.iter().position(|(p, _)| p == v).ok_or_else(fail);
        if !matches!(actual[param(i)?], Num(0.)) {
            return Err(fail());
        }
        let count = match bound {
            Ex::Num(n) if *n >= 0. => Num(*n),
            Ex::Var(v) if v != i && v != list => actual[param(v)?].clone(),
            _ => return Err(fail()),
        };
        match &count {
            Count | Num(_) => (),
            Reduced(xs) if xs.match_slot().is_some_and(|s| s < 8) => (),
            _ => return Err(fail()),
        }
        if *operation == P::LPush {
            let Reduced(size) = count else { return Err(fail()) };
            let slot = size.match_slot().ok_or_else(fail)?;
            if !self.plans.columns || self.funs.is_empty() || self.scan.lines > 7
                || slot >= self.scan.lines || self.scan.streaming.replace(true)
            {
                return Err(fail());
            }
            // The reader can carry several independent append-only lists.
            // Match by parameter and tail argument, never by source names.
            let steps = &t.stmts[1..t.stmts.len() - 1];
            let (counter, steps) = match steps {
                [Let(alias, _, Ex::Var(v)), rest @ ..] if v == i => (*alias, rest),
                _ => (*i, steps),
            };
            let first = steps.iter()
                .position(|s| matches!(s, Let(_, _, Ex::App(P::LPush, _))))
                .ok_or_else(fail)?;
            let (reader, pushes) = steps.split_at(first);
            let [Let(_, _, Ex::App(P::LPush, table_store)), ..] = pushes else { return Err(fail()) };
            let [Ex::Var(table_param), _] = table_store.as_slice() else { return Err(fail()) };
            let (width, failure) = retained(reader, table_store, *table_param).ok_or_else(fail)?;
            let mut updates = HashMap::new();
            for stmt in pushes {
                let Let(out, _, Ex::App(P::LPush, pair)) = stmt else { return Err(fail()) };
                let [Ex::Var(dst), item] = pair.as_slice() else { return Err(fail()) };
                let k = param(dst)?;
                let initial = Row::new(&actual[k])?;
                if dst == i || matches!(bound, Ex::Var(v) if v == dst)
                    || initial.input.is_some() || initial.len() != 0 || !initial.writes.is_empty()
                    || !matches!(&args[k], Ex::Var(v) if v == out)
                    || updates.insert(*dst, item).is_some()
                {
                    return Err(fail());
                }
            }
            for ((p, _), arg) in fun.params.iter().zip(args) {
                let expected = if p == i { next } else { p };
                if !updates.contains_key(p) && !matches!(arg, Ex::Var(v) if v == expected) {
                    return Err(fail());
                }
            }
            let layout = match width {
                Ex::Num(n) if (1.0..=256.0).contains(&n) && n.fract() == 0.0 =>
                    Layout::Matrix(n as usize),
                Ex::Var(v) if v != *i && !updates.contains_key(&v) => match &actual[param(&v)?] {
                    InputInteger(line) if *line < self.scan.lines => Layout::RuntimeMatrix(*line),
                    _ => return Err(fail()),
                },
                _ => return Err(fail()),
            };
            let table = Rc::new(Row {
                layout,
                input: Some(slot),
                data: Rc::new(vec![]),
                inherited: None,
                writes: vec![Write::Load(failure)],
            });
            let mut outputs = HashMap::new();
            for (dst, item) in updates {
                if dst == *table_param {
                    outputs.insert(dst, Indexed(table.clone()));
                    continue;
                }
                let Ex::App(P::VN, value) = item else { return Err(fail()) };
                let seed = match value.as_slice() {
                    [Ex::Var(v)] if *v == counter || v == i => None,
                    [Ex::Num(n)] => Some(series::integer(*n)?),
                    _ => return Err(fail()),
                };
                let mut row = Row::column(slot);
                Rc::make_mut(&mut row).push(Write::Seed(table.clone(), seed))?;
                outputs.insert(dst, Indexed(row));
            }
            return base.iter().map(|x| match x {
                Ex::Var(v) if outputs.contains_key(v) => Ok((outputs[v].clone(), None)),
                Ex::Var(v) if v != i => {
                    let k = param(v)?;
                    Ok((actual[k].clone(), Some(k)))
                }
                _ => Err(fail()),
            }).collect();
        }
        let mut result = Row::new(&actual[param(list)?])?;
        let [Ex::Var(dst), index, value] = store.as_slice() else { return Err(fail()) };
        if result.matrix() || result.projected() { return Err(fail()); }
        let current = Rc::new(Row {
            input: result.input,
            layout: result.layout,
            data: result.data.clone(),
            inherited: None,
            writes: vec![],
        });
        let mut child = Path {
            plans: self.plans,
            known: self.known,
            funs: &[],
            vars: Default::default(),
            output: String::new(),
            printed: None,
            scan: Default::default(),
            system: Default::default(),
        };
        // A second carried destination may save the old head. Keep it
        // write-only so a deferred read cannot cross its overwrite.
        let mut counter_param = None;
        let mut sibling = None;
        let mut saved = None;
        let mut cursor = None;
        let mut aliases = HashMap::new();
        for (((p, _), arg), initial) in fun.params.iter().zip(args).zip(actual) {
            let Ex::Var(v) = arg else { return Err(fail()) };
            let val = if p == i {
                if v != next {
                    return Err(fail());
                }
                LoopIndex(19, 0)
            } else if p == list {
                Indexed(current.clone())
            } else if ordinal.is_some_and(|(out, ..)| *v == out) {
                if counter_param.replace(*p).is_some() || !matches!(initial, Num(0.))
                    || !matches!(count, Reduced(_)) || matches!(bound, Ex::Var(b) if b == p)
                { return Err(fail()); }
                Ordinal
            } else if body.iter().any(|s| matches!(s,
                Let(out, _, Ex::App(P::LSet, _)) if out == v))
            {
                let Indexed(row) = initial else { return Err(fail()) };
                if sibling.is_some() || matches!(bound, Ex::Var(b) if b == p)
                    || !matches!(row.writes.as_slice(), [Write::Seed(..)])
                    || !matches!(result.writes.as_slice(), [Write::Seed(..)])
                {
                    return Err(fail());
                }
                sibling = Some((*p, *v, row.clone()));
                continue;
            } else if body
                .iter()
                .any(|s| matches!(s,Let(x,_,Ex::App(P::Sub,_)) if x==v))
            {
                if cursor.is_some()
                    || matches!(bound, Ex::Var(b) if b==p)
                    || !match initial {
                        Num(x) => matches!(count, Num(y) if *x==2.*y),
                        Reduced(xs) => xs.twice_count(&count),
                        _ => false,
                    }
                {
                    return Err(fail());
                }
                cursor = Some((*p, *v));
                LoopIndex(20, 0)
            } else {
                // Nonlocal loop indices and mutable rows may pass through
                // untouched but may not be consumed as inner-loop locals.
                if matches!(
                    initial,
                    RowText(_)
                        | ReadCell(_)
                        | InputLine(_)
                        | InputFields(_)
                        | LoopIndex(..)
                ) || matches!(initial, Indexed(row) if row.input.is_none() || (!row.matrix() && !matches!(row.writes.as_slice(), [] | [Write::Seed(..)] | [Write::Chain(..)]))) {
                    continue;
                }
                initial.clone()
            };
            child.vars.insert(*p, val);
        }
        let mut reads_line = false;
        for stmt in body {
            if let Stmt::ReadLine(v, _) = stmt {
                // Only one outer loop owns the input cursor. An inner
                // loop may consume the current row but cannot refill it.
                if !self.plans.columns
                    || self.funs.is_empty()
                    || !(1..8).contains(&self.scan.lines)
                    || self.scan.streaming.replace(true)
                {
                    return reject("expected one streaming loop after one to seven --i32-input lines");
                }
                self.scan.use_line(0)?;
                reads_line = true;
                child.scan.lines = 8;
                child.vars.insert(*v, InputLine(7));
                continue;
            }
            if let Branch { c, t, e, outs } = stmt {
                // Only choose between already computed scalar values. Never
                // speculate statements or let a branch hide an effect.
                if let ([(out, _)], End::Yield(yes), End::Yield(no)) =
                    (outs.as_slice(), &t.end, &e.end)
                {
                    if !t.stmts.is_empty() || !e.stmts.is_empty() { return Err(fail()); }
                    let ([a], [b]) = (yes.as_slice(), no.as_slice()) else { return Err(fail()) };
                    let CellEq(lhs, rhs) = child.expr(c)? else { return Err(fail()) };
                    let choice = Choice {
                        lhs, rhs,
                        yes: Source::numeric(child.expr(a)?)?,
                        no: Source::numeric(child.expr(b)?)?,
                    };
                    child.vars.insert(*out, Chosen(Rc::new(choice)));
                    continue;
                }
                if !outs.is_empty()
                    || !t.stmts.is_empty()
                    || !series::yields(t, outs)
                    || !matches!(c, Ex::App(P::ValidCount, _))
                    || !matches!(child.expr(c)?, Bool(true))
                {
                    return Err(fail());
                }
                continue;
            }
            if let Call { f, args, outs } = stmt {
                let nested = self
                    .funs
                    .get(*f)
                    .and_then(Option::as_ref)
                    .ok_or_else(fail)?;
                let values = args.iter().map(|x| child.expr(x)).collect::<R<Vec<_>>>()?;
                // The child has no function table. Only one level of nesting
                // can enter here, and each inner row starts from a fresh split.
                let results = match group_outputs(nested, *f, &values) {
                    Some(outputs) => outputs,
                    None => child.row_outputs(nested, *f, &values)?,
                };
                if results.len() != outs.len() {
                    return Err(fail());
                }
                for ((out, _), (value, source)) in outs.iter().zip(results) {
                    if let Some(k) = source {
                        if let Ex::Var(origin) = args[k] {
                            aliases.insert(*out, origin);
                        }
                    } else if !matches!(&value, Group(_)) && !matches!(&value,Indexed(row) if row.inherited.is_some()) {
                        return Err(fail());
                    }
                    child.vars.insert(*out, value);
                }
                continue;
            }
            let Let(v, _, expr) = stmt else {
                return Err(fail());
            };
            if let Some((dst, out, row)) = &sibling {
                if out == v {
                    let Ex::App(P::LSet, args) = expr else { return Err(fail()) };
                    let [Ex::Var(target), at, item] = args.as_slice() else { return Err(fail()) };
                    if target != dst { return Err(fail()); }
                    let mut copy = (**row).clone();
                    copy.update(Address::new(&child.expr(at)?)?, &child.expr(item)?)?;
                    saved = copy.writes.pop();
                    continue;
                }
            }
            // A temporary mutation must start from a freshly split row.
            // Literal storage is initialized only once outside the loop.
            if let Ex::App(P::LSet, args) = expr {
                if !matches!(args.first(), Some(Ex::Var(x)) if matches!(child.vars.get(x),Some(Indexed(row)) if row.inherited.is_some()))
                {
                    return Err(fail());
                }
            }
            let val = child.expr(expr)?;
            child.vars.insert(*v, val);
        }
        let origin = |v: &u32| aliases.get(v).copied().unwrap_or(*v);
        let second = sibling.as_ref().map(|(k, _, _)| *k);
        let invariant = |p: &u32| p != i && p != list && counter_param != Some(*p)
            && second != Some(*p)
            && !cursor.is_some_and(|(k, _)| k == *p);
        for ((p, _), arg) in fun.params.iter().zip(args) {
            if invariant(p) && !matches!(arg,Ex::Var(v) if origin(v)==*p) {
                return Err(fail());
            }
        }
        if origin(dst) != *list
            || cursor.is_some_and(|(_, v)| !matches!(child.vars.get(&v), Some(LoopIndex(20, -2))))
        {
            return Err(fail());
        }
        let mut body = (*current).clone();
        let item = if let Some((_, old, condition, fallback)) = ordinal {
            if counter_param != Some(origin(&old)) || sibling.is_some() || reads_line {
                return Err(fail());
            }
            let CellEq(lhs, rhs) = child.expr(condition)? else { return Err(fail()) };
            Chosen(Rc::new(Choice {
                lhs, rhs, yes: Source::Next, no: Source::numeric(child.expr(fallback)?)?,
            }))
        } else {
            child.expr(value)?
        };
        body.update(Address::new(&child.expr(index)?)?, &item)?;
        let write = body.writes.pop().ok_or_else(fail)?;
        let count = Address::new(&count)?;
        let mut other = None;
        if let Some((_, _, row)) = sibling {
            if reads_line || cursor.is_some() { return Err(fail()); }
            let chain = Rc::new(Chain {
                count,
                heads: Rc::new((*result).clone()),
                siblings: Rc::new((*row).clone()),
                current,
                save: saved.ok_or_else(fail)?,
                replace: write,
            });
            let projection = |source: &Row, head| Rc::new(Row {
                writes: vec![Write::Chain(chain.clone(), head)],
                ..source.clone()
            });
            result = projection(&chain.heads, true);
            other = Some(projection(&chain.siblings, false));
        } else {
            Rc::make_mut(&mut result).push(Write::Repeat(
                count, current, Box::new(write), reads_line,
            ))?;
        }
        base.iter()
            .map(|x| match x {
                Ex::Var(v) if v == list => Ok((Indexed(result.clone()), None)),
                Ex::Var(v) if second == Some(*v) => Ok((Indexed(other.clone().ok_or_else(fail)?), None)),
                Ex::Var(v) if invariant(v) => {
                    let k = param(v)?;
                    Ok((actual[k].clone(), Some(k)))
                }
                _ => Err(fail()),
            })
            .collect()
    }
}

// A numeric specialization of the tail search shared with walk.s.
pub(super) struct GroupLookup {
    head: Rc<Read>,
    wanted: Rc<Read>,
    keys: Rc<Row>,
    links: Rc<Row>,
}

impl GroupLookup {
    // Establish the inductive invariant for unchecked sibling loads. At
    // iteration n every head is -1 or in [0,n). The sibling at n receives
    // that exact old head before the same bucket is assigned identity[n].
    fn decreasing(head: &Read, links: &Row) -> bool {
        let ([Write::Chain(a, latest)], [Write::Chain(b, false)]) =
            (head.row.writes.as_slice(), links.writes.as_slice()) else { return false };
        let Write::Set(Address::Direct(19, 0), Source::Item(old)) = &a.save else { return false };
        let Write::Set(bucket, Source::Item(id)) = &a.replace else { return false };
        // Starting from a saved sibling is a search of an earlier
        // prefix. Every sibling was initialized to -1 or written once
        // with an older head. Out-of-range reads must also yield -1.
        (*latest || matches!(a.siblings.writes.as_slice(), [Write::Seed(_, Some(-1))]))
            && Rc::ptr_eq(a, b)
            && head.fallback == [-1]
            && matches!(a.heads.writes.as_slice(), [Write::Seed(_, Some(-1))])
            && Rc::ptr_eq(&old.row, &a.current)
            && old.index == *bucket
            && old.fallback == [-1]
            && matches!(id.row.writes.as_slice(), [Write::Seed(_, None)])
            && id.index == Address::Direct(19, 0)
            && [a.heads.input, a.siblings.input, id.row.input].iter().all(|slot|
                matches!(slot, Some(s) if a.count == Address::Direct(*s, 0)))
    }
}

// Verify both terminal paths, the exact recursive edge and every forwarded
// capture. The names and parameter order of the source program are immaterial.
fn group_outputs(fun: &Fun, id: usize, actual: &[Value]) -> Option<Vec<(Value, Option<usize>)>> {
    use Ex::{App, Num as N, Str, Var};
    use Stmt::{Branch, Call, Let};
    let [Let(test, _, App(P::Lt, stop)), Branch { c: Var(flag), t, e, outs }] =
        fun.body.stmts.as_slice() else { return None };
    let [Var(cursor), N(0.)] = stop.as_slice() else { return None };
    let [Let(candidate, _, App(P::If, load)), Let(want, _, key_expr),
        Let(found, _, candidate_expr), Let(eq, _, App(P::VEq, comparison)),
        Branch { c: Var(check), t: hit, e: next, outs: merged }] =
        e.stmts.as_slice() else { return None };
    let [Let(older, _, App(P::If, link)), Let(val, _, older_expr),
        Let(step, _, App(P::VNum, num)), Call { f, args, outs: tail }] =
        next.stmts.as_slice() else { return None };
    let lookup = |xs: &[Ex], default: f64| match xs {
        [App(P::LHas, has), App(P::LGet, get), App(P::VN, fallback)] =>
            match (has.as_slice(), get.as_slice(), fallback.as_slice()) {
                ([Var(a), Var(i)], [Var(b), Var(j)], [N(n)])
                    if a == b && i == cursor && j == cursor && *n == default => Some(*a),
                _ => None,
            },
        _ => None,
    };
    let present = |x: &Ex| match x {
        App(P::If, xs) => match xs.as_slice() {
            [App(P::IsX, test), App(P::VT, missing), Var(v)]
                if matches!(test.as_slice(), [Var(i)] if i == v)
                    && matches!(missing.as_slice(), [Str(s)] if s.as_ref() == "404") => Some(*v),
            _ => None,
        },
        _ => None,
    };
    let n = fun.outs.len();
    if test != flag || eq != check || *f != id || !t.stmts.is_empty() || !hit.stmts.is_empty()
        || !matches!(comparison.as_slice(), [Var(a), Var(b)] if a == want && b == found)
        || present(candidate_expr)? != *candidate || present(older_expr)? != *older
        || !matches!(num.as_slice(), [Var(v)] if v == val)
        || !series::yields(&fun.body, outs) || !series::yields(e, merged)
        || !series::yields(next, tail) || [outs.len(), merged.len(), tail.len()] != [n; 3]
        || args.len() != fun.params.len() || actual.len() != args.len()
    { return None; }
    for ((p, _), arg) in fun.params.iter().zip(args) {
        let expected = if p == cursor { step } else { p };
        if !matches!(arg, Var(v) if v == expected) { return None; }
    }
    let slot = |v| fun.params.iter().position(|(p, _)| *p == v);
    let ReadCell(head) = &actual[slot(*cursor)?] else { return None };
    let ReadCell(wanted) = &actual[slot(present(key_expr)?)?] else { return None };
    let Indexed(keys) = &actual[slot(lookup(load, 0.)?)?] else { return None };
    let Indexed(links) = &actual[slot(lookup(link, -1.)?)?] else { return None };
    if !GroupLookup::decreasing(head, links) || keys.input.is_none() || keys.inherited.is_some() {
        return None;
    }
    match keys.layout {
        Layout::Number if wanted.numeric() && keys.writes.is_empty() => {}
        // The same retained table supplies both operands. Every candidate
        // belongs to the chain's row domain, so its fallback is unreachable.
        Layout::RuntimeMatrix(_) if Rc::ptr_eq(keys, &wanted.row)
            && keys.input == links.input && matches!(keys.writes.as_slice(), [Write::Load(_)])
            && wanted.fallback.is_empty() => {}
        _ => return None,
    }
    let search = Rc::new(GroupLookup {
        head: head.clone(), wanted: wanted.clone(), keys: keys.clone(), links: links.clone(),
    });
    let (End::Yield(empty), End::Yield(equal)) = (&t.end, &hit.end) else { return None };
    if empty.len() != n || equal.len() != n { return None; }
    empty.iter().zip(equal).map(|(a, b)| {
        let (Var(v), Var(w)) = (a, b) else { return None };
        if v != w { return None; }
        if v == cursor { return Some((Group(search.clone()), None)); }
        let k = slot(*v)?;
        Some((actual[k].clone(), Some(k)))
    }).collect()
}

// Recognize a split, checked width and append of the same input line.
// The only permitted early exit prints a literal and returns a fixed code.
fn retained(body: &[Stmt], store: &[Ex], list: u32) -> Option<(Ex, String)> {
    use Ex::{App, Num, Str, Var};
    use Stmt::{Branch, Let, ReadLine, Write};
    let [ReadLine(line, _), Let(a, _, first), Let(xs, _, App(P::SplitWs, split)),
        Let(n, _, App(P::LLen, length)), Let(test, _, App(P::NEq, cmp)),
        Branch { c: Var(flag), t, e, outs }, Let(b, _, second)] = body else { return None };
    let from_line = |v: &Ex| matches!(v, App(P::If, args) if matches!(args.as_slice(),
        [App(P::IsX, check), App(P::VT, fallback), Var(source)]
        if source == line && matches!(check.as_slice(), [Var(x)] if x == line)
        && matches!(fallback.as_slice(), [Str(s)] if s.as_ref() == "404")));
    let [Var(size), width] = cmp.as_slice() else { return None };
    let ([Write(Str(message))], End::Exit(Num(code))) = (e.stmts.as_slice(), &e.end) else { return None };
    if !from_line(first) || !from_line(second)
        || !matches!(split.as_slice(), [App(P::VText, v)] if matches!(v.as_slice(), [Var(x)] if x == a))
        || !matches!(length.as_slice(), [Var(x)] if x == xs)
        || size != n || flag != test || !outs.is_empty() || !t.stmts.is_empty()
        || !series::yields(t, outs)
        || !matches!(store, [Var(dst), Var(item)] if *dst == list && item == b)
        || !(0.0..=255.0).contains(code) || code.fract() != 0.0
        || message.is_empty() || message.len() > 4096
    { return None; }
    Some((width.clone(), format!("{code} {} {}", message.len(), crate::data::hex(message.as_bytes()))))
}
