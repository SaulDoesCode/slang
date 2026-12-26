//! A materialized numeric or packed row and its ordered, checked overwrites.
//! Slots 0..15 follow SCAN_SLOTS, 16 is argc, 17 a constant and 18 a saved index.
use super::*;

#[derive(Clone)]
pub(super) enum Address {
    Direct(u8, i32),
    Indirect(Rc<Read>),
}

impl PartialEq for Address {
    fn eq(&self, other: &Self) -> bool {
        match (self, other) {
            (Self::Direct(a, b), Self::Direct(c, d)) => (a, b) == (c, d),
            (Self::Indirect(a), Self::Indirect(b)) => Rc::ptr_eq(a, b),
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
}
impl Layout {
    fn width(self) -> usize {
        match self {
            Self::Number => 1,
            Self::Packed(n) => n,
        }
    }

    fn literal(self, v: &Value) -> R<Vec<i32>> {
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
    Item(Rc<Read>),
    Joined(Rc<Row>),
}

#[derive(Clone)]
enum Write {
    Set(Address, Source),
    Fill(Address, i32),
}

#[derive(Clone)]
pub(super) struct Row {
    layout: Layout,
    data: Rc<Vec<i32>>,
    inherited: Option<Read>,
    writes: Vec<Write>,
}

impl Row {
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
            || (a.layout == b.layout
                && a.data == b.data
                && a.inherited.is_none()
                && b.inherited.is_none()
                && a.writes.is_empty()
                && b.writes.is_empty())
    }

    pub(super) fn len(&self) -> usize {
        self.data.len() / self.layout.width()
    }

    // A known destination index can cause PE to rebuild a list as pushes.
    // Only extend a construction, never change the length seen by prior stores.
    pub(super) fn append(xs: &Value, value: &Value) -> R<Value> {
        let mut row = Self::new(xs)?;
        let r = Rc::make_mut(&mut row);
        let len = r.len();
        if r.inherited.is_some()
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
                ReadCell(read) => read.row.layout,
                RowText(src) => Layout::Packed(src.len()),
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
        let src = match value {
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
        if self.layout != Layout::Number {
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

    pub(super) fn encode(self: &Rc<Self>) -> R<String> {
        let mut plan = Plan::default();
        let offset = plan.row(self, 0)?;
        plan.point(offset);
        Ok(plan.finish(self.layout, self.data.len()))
    }
}

impl Read {
    pub(super) fn numeric(&self) -> bool {
        self.row.layout == Layout::Number
    }

    pub(super) fn split(&self) -> R<Value> {
        let Layout::Packed(width) = self.row.layout else {
            return reject("expected packed row");
        };
        Ok(Indexed(Rc::new(Row {
            layout: Layout::Packed(1),
            data: Rc::new(vec![0; width]),
            inherited: Some(self.clone()),
            writes: vec![],
        })))
    }

    pub(super) fn encode(&self) -> R<String> {
        let mut plan = Plan::default();
        plan.read(self, 0)?;
        Ok(plan.finish(self.row.layout, self.row.layout.width()))
    }
}

// Lay out each immutable snapshot once. The Slang stage receives word
// offsets, never pointers. A select leaves its source ready for a copy.
#[derive(Default)]
struct Plan {
    rows: HashMap<*const Row, usize>,
    words: Vec<i32>,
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
        let offset = self.row(&r.row, depth)?;
        let fallback = self.alloc(&r.fallback)?;
        let (slot, delta) = self.address(&r.index, depth)?;
        self.ops.push(format!(
            "select {offset} {} {slot} {delta} {} {fallback}",
            r.row.len(),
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
        let base = self.alloc(&row.data)?;
        self.rows.insert(Rc::as_ptr(row), base);
        let len = row.len();
        let width = row.layout.width();
        if let Some(parent) = &row.inherited {
            self.read(parent, depth + 1)?;
            self.ops.push(format!("store {base} 1 17 0 {len}"));
        }
        for write in &row.writes {
            match write {
                Write::Fill(addr, n) => {
                    let (slot, delta) = self.address(addr, depth)?;
                    self.ops
                        .push(format!("fill {base} {len} {slot} {delta} {n}"));
                }
                Write::Set(addr, src) => {
                    let (slot, delta) = self.address(addr, depth)?;
                    match src {
                        Source::Item(r) => self.read(r, depth + 1)?,
                        Source::Joined(xs) => {
                            let source = self.row(xs, depth + 1)?;
                            self.point(source);
                        }
                        Source::Literal(words) => {
                            let source = self.alloc(words)?;
                            self.point(source);
                        }
                    }
                    self.ops
                        .push(format!("store {base} {len} {slot} {delta} {width}"));
                }
            }
            if self.ops.len() > 1024 {
                return reject("too many row operations");
            }
        }
        Ok(base)
    }

    fn finish(self, layout: Layout, count: usize) -> String {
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
        format!(
            "rowplan {} {data} {} {} {mode} {count} 0",
            self.words.len(),
            self.ops.len(),
            self.ops.join(" ")
        )
    }
}
