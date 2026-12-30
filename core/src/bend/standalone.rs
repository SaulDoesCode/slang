//! Closed scalar and numeric map residue -> finite control tree -> Linux x86-64 ELF.
//! Only compiler values cross the assembler boundary. No source enters the image.
mod fold;
mod indexed;
mod loops;
pub use loops::{build_loops, compiler_source, emitter_source, EMITTER, OPERANDS};
mod series;
pub(super) mod walk;
use super::{
    ir::*,
    llvm, opt,
    pe::{Pe, SmallMaps},
};
use crate::rt::{fmt_num, Val};
use series::Series;
use std::collections::{HashMap, VecDeque};
use std::rc::Rc;

#[derive(Clone, PartialEq, Eq)]
enum Condition {
    Float(Rc<Series>, &'static str, u64),
    Line(u8, [u8; 8]),
    Argc(&'static str, u32),
    Pair(Rc<Series>, &'static str, Rc<Series>),
    Fold(Rc<Series>, &'static str, Option<i32>),
}

// Keep the stage protocol independent of x86 condition codes.
fn predicate(op: P, reverse: bool) -> R<&'static str> {
    Ok(match (op, reverse) {
        (P::NEq, _) => "eq",
        (P::Lt, false) | (P::Gt, true) => "lt",
        (P::Gt, false) | (P::Lt, true) => "gt",
        (P::Le, false) | (P::Ge, true) => "le",
        (P::Ge, false) | (P::Le, true) => "ge",
        _ => return reject("unsupported numeric predicate"),
    })
}

fn comparison(op: P, xs: &Rc<Series>, other: &Value, reverse: bool) -> R<Value> {
    let jump = predicate(op, reverse)?;
    let mut left = xs.clone();
    let rhs = match other {
        Num(n) if xs.is_float() && n.is_finite() => {
            return Ok(Test(Condition::Float(xs.clone(), jump, n.to_bits())))
        }
        _ if xs.is_float() => return reject("compare binary64 with a finite literal"),
        Reduced(right) if !right.is_float() => {
            let mut right = right.clone();
            Series::align(&mut left, &mut right)?;
            return Ok(Test(Condition::Pair(left, jump, right)));
        }
        Num(n) if n.is_finite() && n.fract() != 0.0 => {
            match Rc::make_mut(&mut left).threshold(*n) {
                Ok(k) => Some(k),
                Err(_) => return Ok(Test(Condition::Float(xs.clone(), jump, n.to_bits()))),
            }
        }
        Num(n) => Some(Rc::make_mut(&mut left).threshold(*n)?),
        Count if xs.is_fold() => None,
        _ => return reject("compare a reduction with an integer or argc"),
    };
    Ok(Test(Condition::Fold(left, jump, rhs)))
}

// Signed contributions from ordered reads. The ELF stage keeps one
// running total in r8 across syscalls, including canceled reads.
type Contributions = [i8; 8];
#[derive(Default)]
struct Queries {
    reads: Vec<Rc<str>>,
    printed: Option<Contributions>,
}
#[derive(Clone)]
enum Value {
    InputLine(u8),
    InputInteger(u8),
    InputFields(u8),
    HexReply,
    HexValid,
    LeReply(u8, u32),
    LeBytes(u8, u32),
    UintReply(Rc<Series>),
    Cursor(usize),
    Field(usize, u8),
    Digits(usize, u8),
    CursorLine(usize),
    Totals(u8, u8),
    Count,
    LoopIndex(u8, i32),
    Ordinal,
    ScaledCell(Rc<indexed::Read>, i32),
    CellSum(Rc<indexed::Read>, i32, Vec<Rc<indexed::Read>>),
    CellRemainder(Rc<indexed::Read>, i32, Vec<Rc<indexed::Read>>, u8),
    System(Contributions),
    SystemText(Contributions),
    SystemLine(Contributions),
    Unset,
    Scratch,
    Length(Rc<Series>),
    Reduced(Rc<Series>),
    Formatted(Rc<Series>),
    Array(Rc<Series>),
    Cells(Rc<Vec<Val>>),
    Item(Rc<Series>),
    LaneTest(Rc<Series>, &'static str, i32),
    Joined(Rc<Series>),
    Printed(Rc<Series>),
    Indexed(Rc<indexed::Row>),
    HasIndex(Rc<indexed::Row>, indexed::Address),
    Lookup(Rc<indexed::Row>, indexed::Address),
    ReadCell(Rc<indexed::Read>),
    CellEq(Rc<indexed::Read>, Rc<indexed::Read>),
    Chosen(Rc<indexed::Choice>),
    Group(Rc<indexed::GroupLookup>),
    RowText(Rc<indexed::Row>),
    RowLine(String),
    Num(f64),
    Text(String),
    Bool(bool),
    Test(Condition),
    // Exact integer a * (argc mod 256) + b, bounded before exit conversion.
    Linear(i64, i64),
}
use Value::*;
enum Stop {
    Split(Condition),
    Error(String),
}
type R<T> = Result<T, Stop>;
fn reject<T>(msg: &str) -> R<T> {
    Err(Stop::Error(format!("standalone: {msg}")))
}

// Once a branch fixes the index, apply the same negative indexing and
// out-of-range rules as the machine. Keep pending maps out of this path.
fn index(i: f64, len: usize) -> Option<usize> {
    let i = i as i64;
    let i = if i < 0 { i + len as i64 } else { i };
    usize::try_from(i).ok().filter(|&k| k < len)
}

impl Value {
    fn from_cell(cell: &Val) -> Self {
        match cell {
            Val::N(n) => Num(*n),
            v => Text(v.text().into_owned()),
        }
    }

    fn cell(self) -> R<Val> {
        match self {
            Num(n) => Ok(Val::N(n)),
            Text(s) => Ok(Val::R(s.into())),
            _ => reject("expected a resolved list item"),
        }
    }

    fn cells(self) -> R<Rc<Vec<Val>>> {
        match self {
            Cells(xs) => Ok(xs),
            Array(xs) => Ok(Rc::new(xs.literals()?.iter().map(|&n| Val::N(n.into())).collect())),
            _ => reject("expected a materialized list"),
        }
    }

    fn item(&self, i: f64) -> R<Option<Value>> {
        match self {
            Array(xs) => {
                let values = xs.literals()?;
                Ok(index(i, values.len()).map(|k| Num(values[k].into())))
            }
            Cells(xs) => Ok(index(i, xs.len()).map(|k| Self::from_cell(&xs[k]))),
            _ => reject("expected a materialized list"),
        }
    }
}

struct Path<'a> {
    plans: &'a walk::Plans<'a>,
    known: &'a [(Condition, bool)],
    funs: &'a [Option<Fun>],
    printed: Option<Tree>,
    vars: HashMap<u32, Value>,
    output: String,
    scan: walk::Scan,
    system: Queries,
}
impl Path<'_> {
    fn line_key(&self, line: u8, key: &str) -> R<Value> {
        if key.len() > 8 {
            return reject("input comparison literal exceeds eight bytes");
        }
        self.scan.use_line(line)?;
        let mut bytes = [255; 8];
        bytes[..key.len()].copy_from_slice(key.as_bytes());
        // Once this line matched a literal, every other spelling is
        // impossible. Avoid expanding a second decision tree for it.
        for (test, taken) in self.known {
            if let Condition::Line(slot, literal) = test {
                if *taken && *slot == line {
                    return Ok(Bool(*literal == bytes));
                }
            }
        }
        Ok(Test(Condition::Line(line, bytes)))
    }

    // The reader records a value outside u16 for malformed or overflowing
    // lines. Only the success path may use the narrower arithmetic bound.
    fn decimal_ok(line: u8, limit: u32) -> Value {
        let raw = Series::matches(series::SCAN_SLOTS[8 + line as usize], 65537);
        Test(Condition::Fold(Rc::new(raw), "lt", Some(limit as i32)))
    }

    fn expr(&self, ex: &Ex) -> R<Value> {
        match ex {
            Ex::Var(v) => self.vars.get(v).cloned().ok_or_else(|| {
                Stop::Error(format!(
                    "standalone: unavailable operand {v} (argument text is unsupported)"
                ))
            }),
            Ex::Str(s) => Ok(Text(s.to_string())),
            Ex::Num(n) => Ok(Num(*n)),
            Ex::Bool(b) => Ok(Bool(*b)),
            Ex::Strs(_) => reject("list operand"),
            Ex::App(P::ValidCount, args) => {
                if let [Ex::App(P::Fmt, inner)] = args.as_slice() {
                    if let [n] = inner.as_slice() {
                        match self.expr(n)? {
                            Count | Length(_) => return Ok(Bool(true)),
                            Reduced(xs) if xs.match_slot().is_some_and(|s| s < 8) => {
                                return Ok(Bool(true));
                            }
                            _ => {}
                        }
                    }
                }
                reject("unproven iteration count")
            }
            Ex::App(P::LPush, args) => {
                let [xs, x] = args.as_slice() else {
                    return reject("malformed list");
                };
                let mut list = self.expr(xs)?;
                let item = self.expr(x)?;
                if let (Array(data), Num(n)) = (&mut list, &item) {
                    Rc::make_mut(data).push(*n)?;
                    return Ok(list);
                }
                if matches!(list, Indexed(_)) || matches!(item, ReadCell(_) | RowText(_)) {
                    return indexed::Row::append(&list, &item);
                }
                let mut cells = list.cells()?;
                if cells.len() >= 4096 {
                    return reject("literal list too large");
                }
                Rc::make_mut(&mut cells).push(item.cell()?);
                Ok(Cells(cells))
            }
            Ex::App(op, args) => {
                let vs = args.iter().map(|a| self.expr(a)).collect::<R<Vec<_>>>()?;
                match (op, vs.as_slice()) {
                    (P::VT | P::VText | P::VOf, [InputLine(i)]) => Ok(InputLine(*i)),
                    (P::FxOk, [HexReply]) => Ok(HexValid),
                    (P::FxOk, [LeReply(i, limit)]) => Ok(Self::decimal_ok(*i, *limit)),
                    (P::FxVal, [LeReply(i, limit)]) => Ok(LeBytes(*i, *limit)),
                    (P::VOf | P::VText, [x @ LeBytes(..)]) => Ok(x.clone()),
                    (P::FxOk, [UintReply(_)]) => Ok(Bool(true)),
                    (P::FxVal, [UintReply(xs)]) => Ok(Formatted(xs.clone())),
                    (P::VOf, [Formatted(xs)]) => Ok(Reduced(xs.clone())),
                    (P::SplitWs, [InputLine(i)]) => {
                        if self.plans.columns {
                            self.scan.use_line(*i)?;
                            return Ok(Indexed(indexed::Row::column(*i)));
                        }
                        Ok(InputFields(*i))
                    }
                    (P::LLen, [InputFields(i)]) => self.scan.field_count(*i),
                    (P::VT, [Text(s)]) => Ok(Text(s.clone())),
                    (P::SEq | P::VEq, [InputLine(i), Text(key)] | [Text(key), InputLine(i)]) => {
                        self.line_key(*i, key)
                    }
                    (P::VEq, [InputLine(i), Num(n)] | [Num(n), InputLine(i)]) => {
                        self.line_key(*i, &crate::rt::fmt_num(*n))
                    }
                    (P::PxC, [Cursor(id), Num(i)]) if *i == 0.0 || *i == 1.0 => {
                        Ok(Field(*id, *i as u8))
                    }
                    (P::Fmt, [Field(id, i)]) => Ok(Digits(*id, *i)),
                    (P::Cat, [Text(prefix), Digits(a, 0), Text(space), Digits(b, 1)])
                        if prefix == "\n " && space == " " && a == b =>
                    {
                        Ok(CursorLine(*a))
                    }
                    (P::Cat, [Text(prefix), Formatted(a), Text(space), Formatted(b)])
                        if prefix == "\n " && space == " " =>
                    {
                        match (a.match_slot(), b.match_slot()) {
                            (Some(i), Some(j)) => Ok(Totals(i, j)),
                            _ => reject("expected two unmodified scan totals"),
                        }
                    }
                    (P::VX, []) => Ok(Unset),
                    (P::IsX, [Unset]) => Ok(Bool(true)),
                    (P::Sub, [LoopIndex(20, n), Num(1.)]) if *n > -2 => Ok(LoopIndex(20, n - 1)),
                    (P::IsX, [InputLine(_) | Num(_) | Text(_) | RowText(_) | ReadCell(_) | Chosen(_)]) => Ok(Bool(false)),
                    (P::VText, [Text(s)]) => Ok(Text(s.clone())),
                    (P::VOf, [Text(s)]) => Ok(Value::from_cell(&Val::of(s.clone()))),
                    (P::VNum, [InputLine(line)]) if self.plans.columns => {
                        self.scan.use_line(*line)?;
                        Ok(InputInteger(*line))
                    }
                    (P::VNum, [Text(s)]) => Ok(Num(crate::rt::parse_num(s))),
                    (P::SplitWs, [Text(s)]) => {
                        let mut cells = Vec::new();
                        for word in s.split_whitespace() {
                            if cells.len() >= 4096 {
                                return reject("literal list too large");
                            }
                            cells.push(Val::of(word.into()));
                        }
                        Ok(Cells(Rc::new(cells)))
                    }
                    (P::LHas | P::LGet, [InputFields(_), _]) => {
                        reject("indexed input needs standalone --i32-input")
                    }
                    (P::LHas, [xs, Num(i)]) if !matches!(xs, Indexed(_)) => Ok(Bool(xs.item(*i)?.is_some())),
                    (P::LGet, [xs, Num(i)]) if !matches!(xs, Indexed(_)) => Ok(xs.item(*i)?.unwrap_or_else(|| Text("404".into()))),
                    (P::LSet, [xs, Num(i), value]) if !matches!(xs, Indexed(_)) && !matches!(value, ReadCell(_) | RowText(_)) => {
                        let mut cells = xs.clone().cells()?;
                        let Some(k) = index(*i, cells.len()) else { return Ok(xs.clone()) };
                        Rc::make_mut(&mut cells)[k] = value.clone().cell()?;
                        Ok(Cells(cells))
                    }
                    (P::LHas | P::LGet, [xs, i]) => {
                        let row = indexed::Row::new(xs)?;
                        let addr = indexed::Address::new(i)?;
                        Ok(if *op == P::LHas { HasIndex(row, addr) } else { Lookup(row, addr) })
                    }
                    (P::LSet, [xs, i, value]) => {
                        let mut row = indexed::Row::new(xs)?;
                        Rc::make_mut(&mut row).update(indexed::Address::new(i)?, value)?;
                        Ok(Indexed(row))
                    }
                    (P::If, [HasIndex(a, i), Lookup(b, j), old]) if i == j && indexed::Row::same(a, b) => {
                        a.read(i.clone(), old)
                    }
                    (P::LLen, [Indexed(xs)]) if !xs.projected() => match xs.input {
                        Some(line) => self.scan.field_count(line),
                        None => Ok(Num(xs.len() as f64)),
                    },
                    (P::Join, [Indexed(xs), Text(sep)]) if sep == " " && !xs.matrix() && !xs.projected() => Ok(RowText(xs.clone())),
                    (P::VN, [Group(g)]) => Ok(Group(g.clone())),
                    (P::VN | P::VNum | P::Fmt, [ReadCell(r)]) if r.numeric() => Ok(ReadCell(r.clone())),
                    (P::SplitWs, [ReadCell(r)]) => r.split(),
                    (P::VOf | P::VText | P::VT, [v @ (RowText(_) | ReadCell(_))]) => Ok(v.clone()),
                    (P::Cat, [Text(start), ReadCell(r)]) if start == "\n " => Ok(RowLine(r.encode()?)),
                    (P::Cat, [Text(start), RowText(row)]) if start == "\n " => Ok(RowLine(row.encode()?)),
                    (P::LLen, [Cells(xs)]) => Ok(Num(xs.len() as f64)),
                    (P::Join, [Cells(xs), Text(sep)]) => {
                        let mut text = String::new();
                        for (i, v) in xs.iter().enumerate() {
                            if i > 0 { text.push_str(sep); }
                            text.push_str(&v.text());
                            if text.len() > 4096 { return reject("joined text too large"); }
                        }
                        Ok(Text(text))
                    }
                    (P::LLen, [Array(xs)]) => Ok(Length(xs.clone())),
                    (P::Add | P::Sub, [System(a), System(b)]) => {
                        let mut terms = *a;
                        for (x, y) in terms.iter_mut().zip(b) {
                            *x += if *op == P::Sub { -*y } else { *y };
                            if x.abs() > 1 {
                                return reject("repeated system coefficient");
                            }
                        }
                        Ok(System(terms))
                    }
                    (P::Fmt, [System(c)]) => Ok(SystemText(*c)),
                    (P::Cat, [Text(start), SystemText(c)]) if start == "\n " => Ok(SystemLine(*c)),
                    (P::Fmt | P::VText, [Reduced(xs)]) => Ok(Formatted(xs.clone())),
                    (P::Cat, [Text(start), Formatted(xs)]) if start == "\n " => {
                        Ok(Printed(xs.clone()))
                    }
                    (P::LNew, []) => Ok(Array(Rc::new(Series::empty()))),
                    (
                        P::VN | P::VNum,
                        [x @ (Num(_) | Item(_) | Count | Reduced(_) | System(_))],
                    ) => Ok(x.clone()),
                    (P::Join, [Array(xs), Text(sep)]) if sep == " " => {
                        xs.printable()?;
                        Ok(Joined(xs.clone()))
                    }
                    (P::VOf | P::VText, [Joined(xs)]) => Ok(Joined(xs.clone())),
                    (P::Cat, [Text(start), Joined(xs)]) if start == "\n " => {
                        Ok(Printed(xs.clone()))
                    }
                    (P::SEq, [Text(a), Text(b)]) => Ok(Bool(a == b)),
                    (P::Div, [Reduced(xs), rhs @ (Num(_) | Reduced(_))]) => {
                        Series::arithmetic(xs, *op, rhs)
                    }
                    (P::Div, [Num(x), Num(y)]) => Ok(Num(x / y)),
                    (P::NEq, [ReadCell(a), ReadCell(b)]) if a.numeric() && b.numeric() =>
                        Ok(CellEq(a.clone(), b.clone())),
                    (P::NEq, [Num(x), Num(y)]) => Ok(Bool(x == y)),
                    (P::Lt, [Num(x), Num(y)]) => Ok(Bool(x < y)),
                    (P::Gt, [Num(x), Num(y)]) => Ok(Bool(x > y)),
                    (P::Le, [Num(x), Num(y)]) => Ok(Bool(x <= y)),
                    (P::Ge, [Num(x), Num(y)]) => Ok(Bool(x >= y)),
                    (P::Add | P::Sub | P::Mul, [Reduced(xs), rhs]) => {
                        Series::arithmetic(xs, *op, rhs)
                    }
                    (P::NEq | P::Lt | P::Gt | P::Le | P::Ge, [Reduced(xs), other]) => {
                        comparison(*op, xs, other, false)
                    }
                    (P::NEq | P::Lt | P::Gt | P::Le | P::Ge, [other, Reduced(xs)]) => {
                        comparison(*op, xs, other, true)
                    }
                    (P::Add | P::Mul, [lhs, Reduced(xs)]) => Series::arithmetic(xs, *op, lhs),
                    (
                        P::NEq | P::Lt | P::Gt | P::Le | P::Ge,
                        [Item(xs), Num(n)] | [Num(n), Item(xs)],
                    ) => {
                        let mut data = xs.clone();
                        if xs.is_float() {
                            return reject("rounded item comparison");
                        }
                        let bound = Rc::make_mut(&mut data).threshold(*n)?;
                        Ok(LaneTest(
                            data,
                            predicate(*op, matches!(vs[0], Num(_)))?,
                            bound,
                        ))
                    }
                    (P::If, [LaneTest(xs, j, n), a, b]) => Series::choose(xs, j, *n, a, b),
                    (P::Add | P::Sub | P::Mul | P::Div, [Item(xs), rhs])
                    | (P::Add | P::Mul, [rhs, Item(xs)]) => Series::arithmetic(xs, *op, rhs),
                    (P::Fmt | P::VText, [Num(n)]) => Ok(Text(fmt_num(*n))),
                    // After a branch join, several print operands may
                    // become constant only on this particular path.
                    (P::Cat, parts) => {
                        let mut text = String::new();
                        for part in parts {
                            let Text(s) = part else {
                                return reject("expected constant text in concatenation");
                            };
                            if text.len() + s.len() > 4096 {
                                return reject("output exceeds 4096 bytes");
                            }
                            text.push_str(s);
                        }
                        Ok(Text(text))
                    }
                    (P::Not, [x]) => Ok(Bool(!self.decide(x)?)),
                    (P::If, [c, a, b]) => Ok(if self.decide(c)? { a } else { b }.clone()),
                    (P::Add, [Num(x), Num(y)]) => Ok(Num(x + y)),
                    (P::Sub, [Num(x), Num(y)]) => Ok(Num(x - y)),
                    (P::Mul, [Num(x), Num(y)]) => Ok(Num(x * y)),
                    // Signed i32 cells and a 16-bit stride keep the entire
                    // multiply-add exact in both f64 and signed 64-bit code.
                    (P::Mul, [ReadCell(a), Num(k)])
                        if a.numeric() && k.fract() == 0. && k.abs() <= 65535. =>
                        Ok(ScaledCell(a.clone(), *k as i32)),
                    (P::Add, [ScaledCell(a, k), ReadCell(b)]) if b.numeric() =>
                        Ok(CellSum(a.clone(), *k, vec![b.clone()])),
                    (P::Add, [CellSum(a, k, rest), ReadCell(b)]) if b.numeric() && rest.len() < 15 => {
                        let mut terms = rest.clone();
                        terms.push(b.clone());
                        Ok(CellSum(a.clone(), *k, terms))
                    }
                    (P::Mod, [value, Reduced(divisor)]) if divisor.match_slot().is_some_and(|s| s < 7) => {
                        let slot = divisor.match_slot().unwrap();
                        match value {
                            ReadCell(a) if a.numeric() => Ok(CellRemainder(a.clone(), 1, vec![], slot)),
                            CellSum(a, k, b) => Ok(CellRemainder(a.clone(), *k, b.clone(), slot)),
                            _ => reject("expected signed cells for a wrapped index"),
                        }
                    }
                    (P::Mod, [Count, Num(256.0)]) => Ok(Linear(1, 0)),
                    (P::Add | P::Mul | P::Sub, [Linear(a, b), Num(k)])
                        if k.fract() == 0. && k.abs() <= 65535. =>
                    {
                        let k = *k as i64;
                        let (a, b) = match op {
                            P::Add => (*a, b + k),
                            P::Sub => (*a, b - k),
                            _ => (a * k, b * k),
                        };
                        if a.abs() * 255 + b.abs() > i32::MAX as i64 {
                            return reject("unproven exit range");
                        }
                        Ok(Linear(a, b))
                    }
                    // Prove uniform comparisons on the actual residual values.
                    // No user declaration can narrow the reachable domain.
                    (
                        P::NEq | P::Lt | P::Gt | P::Le | P::Ge,
                        [Linear(..), Num(_)] | [Num(_), Linear(..)] | [Linear(..), Linear(..)],
                    ) => {
                        let eval = |v: &Value, residue: i64| match v {
                            Linear(a, b) => (a * residue + b) as f64,
                            Num(n) => *n,
                            _ => unreachable!(),
                        };
                        let test = |i| {
                            let (a, b) = (eval(&vs[0], i), eval(&vs[1], i));
                            match op {
                                P::NEq => a == b,
                                P::Lt => a < b,
                                P::Gt => a > b,
                                P::Le => a <= b,
                                P::Ge => a >= b,
                                _ => unreachable!(),
                            }
                        };
                        let first = test(0);
                        if (1..=255).all(|i| test(i) == first) {
                            Ok(Bool(first))
                        } else {
                            reject("argument residue comparison varies across its domain")
                        }
                    }
                    (_, [Count, Num(n)]) if n.fract() == 0. && (0.0..=2147483646.).contains(n) => {
                        let jump = predicate(*op, false)?;
                        Ok(Test(Condition::Argc(jump, *n as u32 + 1)))
                    }
                    _ => reject(&format!("unsupported operands for {op:?}")),
                }
            }
        }
    }
    fn decide(&self, value: &Value) -> R<bool> {
        match value {
            Bool(b) => Ok(*b),
            Test(t) => self
                .known
                .iter()
                .find(|(k, _)| k == t)
                .map(|x| x.1)
                .ok_or_else(|| Stop::Split(t.clone())),
            _ => reject("expected a condition"),
        }
    }
    // The conditional move evaluates both sides. Never speculate effects,
    // recursive calls or a branch with multiple live outputs.
    fn lane_arm(&self, arm: &Block) -> R<Value> {
        let mut path = Path {
            plans: self.plans,
            known: self.known,
            funs: &[],
            printed: None,
            vars: self.vars.clone(),
            output: String::new(),
            scan: Default::default(),
            system: Default::default(),
        };
        for stmt in &arm.stmts {
            match stmt {
                Stmt::Let(id, _, x) => {
                    path.vars.insert(*id, path.expr(x)?);
                }
                Stmt::Branch { c, t, e, outs } => {
                    let (LaneTest(xs, j, n), [(id, _)]) = (path.expr(c)?, outs.as_slice()) else {
                        return reject("expected nested lane selector");
                    };
                    let a = path.lane_arm(t)?;
                    let b = path.lane_arm(e)?;
                    path.vars.insert(*id, Series::choose(&xs, j, n, &a, &b)?);
                }
                _ => return reject("expected pure lane arithmetic"),
            }
        }
        if let End::Yield(values) = &arm.end {
            if let [x] = values.as_slice() {
                return path.expr(x);
            }
        }
        reject("expected one lane value")
    }

    fn block(&mut self, block: &Block) -> R<Result<Vec<Value>, Value>> {
        for s in &block.stmts {
            match s {
                Stmt::ReadLine(v, _) => {
                    if !self.output.is_empty() || self.printed.is_some() || !self.system.reads.is_empty() {
                        return reject("read input before output or system queries");
                    }
                    self.vars.insert(*v, InputLine(self.scan.read()?));
                }
                Stmt::Args(_, n) => {
                    self.vars.insert(*n, Count);
                }
                Stmt::Let(v, _, ex) => {
                    self.vars.insert(*v, self.expr(ex)?);
                }
                Stmt::Call { f, args, outs } => {
                    let vals = if let Some(plan) = self.plans.get(self.funs, *f) {
                        let values = args.iter().map(|x| self.expr(x)).collect::<R<Vec<_>>>()?;
                        self.scan.repeat(&plan, &values)?
                    } else {
                        self.counted_loop(*f, args)?
                    };
                    if vals.len() != outs.len() {
                        return reject("loop arity");
                    }
                    for ((id, _), val) in outs.iter().zip(vals) {
                        self.vars.insert(*id, val);
                    }
                }
                Stmt::Map { f, xs, args, outs } => {
                    let [(id, _)] = outs.as_slice() else {
                        return reject("map needs one result");
                    };
                    self.vars.insert(*id, self.map(*f, xs, args)?);
                }
                Stmt::Write(x) => {
                    let text = match self.expr(x)? {
                        Totals(i, j) => {
                            self.scan.print_totals(i, j)?;
                            continue;
                        }
                        CursorLine(id) => {
                            self.scan.print(id)?;
                            continue;
                        }
                        SystemLine(c) if self.output.is_empty() && self.printed.is_none() => {
                            if self.system.printed.replace(c).is_some() {
                                return reject("expected one printed system expression");
                            }
                            continue;
                        }
                        Text(text) if self.printed.is_none() => text,
                        Printed(xs) if self.printed.is_none() && self.output.is_empty() => {
                            self.printed = Some(Tree::Print(xs));
                            continue;
                        }
                        RowLine(row) if self.printed.is_none() && self.output.is_empty() => {
                            self.printed = Some(Tree::Row(row));
                            continue;
                        }
                        _ => {
                            return reject("expected a single numeric list print or constant text")
                        }
                    };
                    if self.output.len() + text.len() > 4096 {
                        return reject("output exceeds 4096 bytes");
                    }
                    self.output.push_str(&text);
                }
                Stmt::Branch { c, t, e, outs } => {
                    let cond = self.expr(c)?;
                    if let LaneTest(xs, j, n) = cond {
                        let [(id, _)] = outs.as_slice() else {
                            return reject("expected one lane choice result");
                        };
                        let a = self.lane_arm(t)?;
                        let b = self.lane_arm(e)?;
                        self.vars.insert(*id, Series::choose(&xs, j, n, &a, &b)?);
                        continue;
                    }
                    let arm = if matches!(cond, HexValid) {
                        if !self.output.is_empty() || self.printed.is_some() || !self.system.reads.is_empty() {
                            return reject("validate the input before effects");
                        }
                        self.scan.invalid_hex(e)?;
                        t
                    } else if self.decide(&cond)? { t } else { e };
                    let vals = match self.block(arm)? {
                        Ok(v) => v,
                        Err(exit) => return Ok(Err(exit)),
                    };
                    if outs.len() != vals.len() {
                        return reject("branch arity");
                    }
                    for ((v, _), val) in outs.iter().zip(vals) {
                        self.vars.insert(*v, val);
                    }
                }
                Stmt::Fx("data", Ex::App(P::Pack, args), Ex::Str(word), id) => {
                    let args = args.iter().map(|x| self.expr(x)).collect::<R<Vec<_>>>()?;
                    let reply = match (word.as_ref(), args.as_slice()) {
                        // Only the status can escape. The live reader checks
                        // the same digits, parity and 16 MiB input bound.
                        ("byte_hist", [InputLine(0)]) if self.scan.lines == 1 => HexReply,
                        ("byte_le", [InputLine(i), Text(size)]) if matches!(size.as_str(), "1" | "2") => {
                            self.scan.use_line(*i)?;
                            LeReply(*i, if size == "1" { 256 } else { 65536 })
                        }
                        ("byte_uint", [LeBytes(i, limit)]) => {
                            if !self.decide(&Self::decimal_ok(*i, *limit))? {
                                return reject("check byte_le success before byte_uint");
                            }
                            let mode = series::SCAN_SLOTS[8 + *i as usize];
                            UintReply(Rc::new(Series::matches(mode, u64::from(*limit - 1))))
                        }
                        _ => return reject("unsupported standalone data operation"),
                    };
                    self.vars.insert(*id, reply);
                }
                Stmt::Fx("byte_walk", Ex::App(P::Pack, args), Ex::Str(data), id) => {
                    let args = args.iter().map(|x| self.expr(x)).collect::<R<Vec<_>>>()?;
                    let cursor = self.scan.step(data, &args)?;
                    self.vars.insert(*id, Cursor(cursor));
                }
                Stmt::Fx("sys", Ex::Str(word), _, id)
                    if self.system.printed.is_none()
                        && self.system.reads.len() < 8
                        && matches!(
                            word.as_ref(),
                            "sys_pid" | "sys_mono_ms" | "sys_unix" | "sys_unix_ms"
                        ) =>
                {
                    let mut c = [0; 8];
                    c[self.system.reads.len()] = 1;
                    self.system.reads.push(word.clone());
                    self.vars.insert(*id, System(c));
                }
                Stmt::Fx(name, ..) => return reject(&format!("effect {name}")),
                _ => return reject("unsupported input, worker or parallel call"),
            }
        }
        match &block.end {
            End::Yield(xs) => Ok(Ok(xs.iter().map(|x| self.expr(x)).collect::<R<_>>()?)),
            End::Exit(x) => Ok(Err(self.expr(x)?)),
            End::Fail(Ex::Str(msg)) => reject(msg),
            _ => reject("unresolved termination"),
        }
    }
    fn leaf(&mut self, block: &Block) -> R<Tree> {
        let result = self.block(block)?;
        // Row plans are lazy. A discarded or duplicated snapshot must
        // never erase or replay an observable input operation.
        if self.scan.streaming.get()
            && !matches!(&self.printed, Some(Tree::Row(row)) if row.split_whitespace().filter(|op| *op == "nextline").count() == 1)
        {
            return reject("streamed row must reach output exactly once");
        }
        if let Some(row) = self.scan.finish()? {
            if matches!(&result,Ok(v) if v.is_empty())
                && self.output.is_empty()
                && self.printed.is_none()
                && self.system.reads.is_empty()
            {
                return Ok(Tree::Row(row));
            }
            return reject("byte_walk requires only cursor output and normal termination");
        }
        if !self.system.reads.is_empty() {
            if let (Some(terms), Ok(v)) = (self.system.printed, &result) {
                if v.is_empty() && self.output.is_empty() && self.printed.is_none() {
                    let reads = &self.system.reads;
                    if reads.len() == 1 && terms[0] == 1 {
                        return Ok(Tree::Row(format!("loop 0 range 0 {}", reads[0])));
                    }
                    let mut row = format!("loop 0 range 0 queries {}", reads.len());
                    for (word, c) in reads.iter().zip(terms) {
                        row.push_str(&format!(" {word} {c}"));
                    }
                    return Ok(Tree::Row(row));
                }
            }
            return reject("standalone requires one printed system expression");
        }
        let rc = match result {
            Ok(v) if v.is_empty() => {
                if let Some(output) = self.printed.take() {
                    return Ok(output);
                }
                0
            }
            Err(_) if self.printed.is_some() => return reject("explicit exit after list output"),
            Err(Num(n)) => n as i32 as u8,
            Err(Linear(a, b)) if self.output.is_empty() => {
                return Ok(Tree::Row(format!("affine {} {}", a as u8, (b - a) as u8)))
            }
            _ => return reject("unsupported exit value"),
        };
        let hex: String = self.output.bytes().map(|b| format!("{b:02x}")).collect();
        Ok(Tree::Row(format!("leaf {rc} {} {hex}", self.output.len())))
    }
}

// Prune equal continuations before deciding which registers are live.
// Otherwise a deleted guard could leave a child reading an uninitialized fold.
#[derive(PartialEq, Eq)]
enum Tree {
    Scan(String, Box<Tree>),
    Row(String),
    Print(Rc<Series>),
    Branch(Condition, Box<Tree>, Box<Tree>),
}
type Saved<'a> = (Option<&'a Series>, Option<&'a Series>);
enum Output<'a> {
    Float(&'a str, u32, u64),
    FpLeft,
    FpRight(&'a str),
    Left,
    Pair(&'a str, u32),
    Print,
    Arm,
    Guard(&'a str, Option<i32>, u32),
}
impl Tree {
    fn emit(self, saved: Saved, rows: &mut VecDeque<String>) {
        match self {
            Tree::Scan(row, next) => {
                next.emit((None, None), rows);
                rows.push_back(row);
            }
            Tree::Row(row) => rows.push_back(row),
            Tree::Print(xs) => {
                xs.prepare(saved, rows);
                rows.push_back(xs.row(saved, Output::Print));
            }
            Tree::Branch(ref test, yes, no) => {
                let row = match test {
                    Condition::Line(i, key) => {
                        yes.emit(saved, rows);
                        no.emit(saved, rows);
                        format!("linekey {i} {}", crate::data::hex(key))
                    }
                    Condition::Argc(j, n) => {
                        yes.emit(saved, rows);
                        no.emit(saved, rows);
                        format!("branch {j} {n}")
                    }
                    Condition::Float(xs, _, _)
                    | Condition::Fold(xs, _, _)
                    | Condition::Pair(_, _, xs) => {
                        let prior = if let Condition::Pair(left, _, _) = test {
                            Some(left.as_ref())
                        } else {
                            saved.1
                        };
                        let next = (Some(xs.as_ref()), prior);
                        // A nonzero join field carries the common denominator.
                        // Share conversion and IO even when the arms start on different grids.
                        let joined = match (yes.as_ref(), no.as_ref()) {
                            (Tree::Print(a), Tree::Print(b)) => Series::join(a.clone(), b.clone()),
                            _ => None,
                        };
                        let join = if let Some((a, b, d)) = joined {
                            rows.push_back(a.row(next, Output::Arm));
                            rows.push_back(b.row(next, Output::Arm));
                            d
                        } else {
                            yes.emit(next, rows);
                            no.emit(next, rows);
                            0
                        };
                        match test {
                            Condition::Pair(left, j, right) => {
                                rows.push_back(left.row(saved, Output::Left));
                                right.row((None, Some(left)), Output::Pair(j, join))
                            }
                            Condition::Float(_, j, n) => {
                                xs.prepare(saved, rows);
                                xs.row(saved, Output::Float(j, join, *n))
                            }
                            Condition::Fold(_, j, k) => xs.row(saved, Output::Guard(j, *k, join)),
                            _ => unreachable!(),
                        }
                    }
                };
                rows.push_back(row);
            }
        }
    }
}

fn tree(
    plans: &walk::Plans,
    funs: &[Option<Fun>],
    main: &Block,
    known: &mut Vec<(Condition, bool)>,
    budget: &mut usize,
    counted: Option<u8>,
) -> Result<Tree, String> {
    if *budget == 0 || known.len() > 32 {
        return Err("standalone: decision budget exceeded".into());
    }
    *budget -= 1;
    let mut path = Path {
        plans,
        known,
        funs,
        printed: None,
        vars: HashMap::new(),
        output: String::new(),
        scan: Default::default(),
        system: Default::default(),
    };
    // Emit the read exactly once, before the first decision following it.
    // Earlier branches (e.g. argc) may bypass the scan altogether.
    let result = path.leaf(main);
    if counted.is_some_and(|lines| path.scan.lines != lines) {
        return Err("standalone: read all lines before branching on input".into());
    }
    let prefix = if counted.is_some() { None } else { path.scan.tally() };
    let counted = counted.or_else(|| prefix.as_ref().map(|_| path.scan.lines));
    drop(path);
    let tree = match result {
        Ok(row) => row,
        Err(Stop::Error(e)) => return Err(e),
        Err(Stop::Split(t)) => {
            known.push((t.clone(), true));
            let yes = tree(plans, funs, main, known, budget, counted)?;
            known.last_mut().unwrap().1 = false;
            let no = tree(plans, funs, main, known, budget, counted)?;
            known.pop();
            if yes != no {
                Tree::Branch(t, Box::new(yes), Box::new(no))
            } else {
                yes
            }
        }
    };
    Ok(match prefix {
        Some(row) => Tree::Scan(row, Box::new(tree)),
        None => tree,
    })
}

fn lower(
    src: &str,
    stages: Option<&std::path::Path>,
    keep_maps: bool,
    columns: bool,
) -> Result<VecDeque<String>, String> {
    let lib = crate::LIB
        .iter()
        .map(|(p, s)| (p.to_string(), s.to_string()))
        .collect();
    let mut pe = Pe::new(lib, src);
    pe.native = true;
    pe.standalone = true;
    pe.small_maps = if keep_maps {
        SmallMaps::Preserve
    } else {
        SmallMaps::Track
    };
    pe.scanner = stages.map(std::path::Path::to_path_buf);
    let result = pe.run_main(src);
    if let Some(error) = pe.scan_error.take() {
        return Err(error);
    }
    let mut main = result?;
    let mut owned: Vec<_> = std::mem::take(&mut pe.funs)
        .into_iter()
        .map(|f| f.fun.map(std::rc::Rc::unwrap_or_clone))
        .collect();
    super::constants::run(&mut owned, &mut main);
    opt::run(&mut owned, &mut main, &mut pe.tys);
    super::choices::run(&mut main, &mut owned, &mut pe.tys, &mut pe.fork_at);
    let expanded = pe.small_maps == SmallMaps::Expanded;
    drop(pe);
    let mut plans = walk::Plans::new(stages);
    plans.columns = columns;
    let result = tree(&plans, &owned, &main, &mut Vec::new(), &mut 127, None);
    // Preserve fully folded small lists (including non-integer results).
    // If expansion left individual parallel calls, keep the original map
    // instead. Both forms must pass the same closed-program checks.
    if result.is_err() && expanded {
        drop((result, plans, owned, main));
        return lower(src, stages, true, columns);
    }
    let mut rows = VecDeque::new();
    result?.emit((None, None), &mut rows);
    if columns {
        let mut found = false;
        for row in &mut rows {
            if let Some(n) = row.strip_prefix("fields ") {
                *row = format!("columns {n}");
                found = true;
            }
        }
        if !found || rows.iter().any(|s| s.starts_with("livewalk ")) {
            return Err("standalone: expected split input lines for --i32-input".into());
        }
    }
    Ok(rows)
}

pub fn build(src: &str, stages: Option<&std::path::Path>) -> Result<Vec<u8>, String> {
    assemble(lower(src, stages, false, false)?, stages)
}

pub fn build_columns(src: &str, stages: Option<&std::path::Path>) -> Result<Vec<u8>, String> {
    assemble(lower(src, stages, false, true)?, stages)
}

// Specialize the existing Slang selector for the walk protocols. Only the
// two proven terminal forms can feed the packed-cell writer. Reject any
// change in output shape instead of silently printing a partial response.
pub fn build_unit() -> Result<Vec<u8>, String> {
    build_cells(false)
}

pub fn build_cells(weighted: bool) -> Result<Vec<u8>, String> {
    let mode = if weighted { "weighted" } else { "unit" };
    let walk = llvm::WALK.source;
    let (prefix, _) = walk.split_once("} choose$").ok_or("missing walk selector")?;
    let (_, body) = prefix.rsplit_once("\n{ ").ok_or("missing selector body")?;
    let src = format!("{mode} protocol@ {{ {body}}} choose$\n{}", include_str!("unit.s"));
    let mut rows = lower(&src, None, false, false)?;
    let mut seen = [0; 3];
    for row in &mut rows {
        let (slot, replacement) = match row.as_str() {
            "fields 3" if weighted => (0, "weightfields 5"),
            "fields 3" => (0, "maskfields 3"),
            "leaf 0 3 0a2030" => (1, "unitcells compact"),
            "loop 0 range 0 decimal2" if weighted => (2, "unitcells weighted"),
            "loop 0 range 0 decimal2" => (2, "unitcells wide"),
            "leaf 2 0 " => continue,
            s if s.starts_with("guard ") || s.starts_with("linekey ") => continue,
            _ => return Err(format!("unexpected {mode} selector row {row}")),
        };
        seen[slot] += 1;
        *row = replacement.into();
    }
    if seen != [1, i32::from(!weighted), 1] {
        return Err("incomplete walk selector".into());
    }
    assemble(rows, None)
}

// Link a Slang emitter with the shared register setup, decimal I/O,
// branch fixups and ELF writer. No external assembler is required.
macro_rules! walk_image {
    ($name:literal, $source:literal $(, $extra:literal)*) => {{
        let stage = llvm::Stage {
            name: $name,
            source: concat!(
                include_str!("walk-start.s"), "\n",
                include_str!($source), "\n",
                $(include_str!($extra), "\n",)*
                include_str!("walk-finish.s"), "\n",
                include_str!("elf.s")
            ),
        };
        link(None, stage, VecDeque::from(["0".into()]))
    }};
}

pub fn build_plan() -> Result<Vec<u8>, String> {
    walk_image!("walk-plan", "plan.s")
}

pub fn build_refine() -> Result<Vec<u8>, String> {
    walk_image!("walk-refine", "refine.s", "signed.s")
}

fn assemble(mut rows: VecDeque<String>, stages: Option<&std::path::Path>) -> Result<Vec<u8>, String> {
    // Old external assemblers silently treated unknown scan modes as
    // unchecked scans. Require an explicit response for extended programs.
    if rows.iter().any(|row| row.split_ascii_whitespace().nth(9) == Some("scanerrors")) {
        rows.push_front("elf7".into());
    } else if rows.iter().any(|row| row.split_ascii_whitespace().any(|w| w == "sumcell" || w == "wrapindex")) {
        rows.push_front("elf6".into());
    } else if rows.iter().any(|row| row.split_ascii_whitespace().any(|w| w == "picknext")) {
        rows.push_front("elf5".into());
    } else if rows.iter().any(|row| row.split_ascii_whitespace().any(|w| w == "seekrow")) {
        rows.push_front("elf4".into());
    } else if rows.iter().any(|row| row.split_ascii_whitespace().any(|w| w == "seekgroup")) {
        rows.push_front("elf3".into());
    } else if rows.iter().any(|row| row.split_ascii_whitespace().any(|word|
        matches!(word, "failmsg" | "pickeq" | "seed")))
    {
        rows.push_front("elf2".into());
    }
    rows.push_front(rows.len().to_string());
    link(stages, llvm::ELF, rows)
}

fn link(stages: Option<&std::path::Path>, stage: llvm::Stage, rows: VecDeque<String>) -> Result<Vec<u8>, String> {
    let protocol = match rows.get(1).map(String::as_str) {
        Some("elf7") => Some("s3elf7"),
        Some("elf6") => Some("s3elf6"),
        Some("elf5") => Some("s3elf5"),
        Some("elf4") => Some("s3elf4"),
        Some("elf3") => Some("s3elf3"),
        Some("elf2") => Some("s3elf2"),
        _ => None,
    };
    let output = llvm::run_stage(stages, stage, rows).map_err(|e| match e {
        llvm::Failure::Compiler(e) | llvm::Failure::Unsupported(e) => e,
    })?;
    // A normal assembler response is a single hex string. Preserve the
    // external stage protocol for whitespace-separated chunks as well.
    let compact;
    let mut hex = output.trim();
    if let Some(marker) = protocol {
        hex = hex.strip_prefix(marker)
            .ok_or("incompatible ELF stage, rebuild with s3 stages --standalone")?.trim_start();
    }
    if hex.contains(char::is_whitespace) {
        compact = hex.split_whitespace().collect::<String>();
        hex = &compact;
    }
    if !hex.is_ascii() || hex.len() % 2 != 0 {
        return Err("invalid ELF stage output".into());
    }
    let bytes = (0..hex.len())
        .step_by(2)
        .map(|i| u8::from_str_radix(&hex[i..i + 2], 16))
        .collect::<Result<Vec<_>, _>>()
        .map_err(|e| e.to_string())?;
    checked_image(bytes)
}

fn checked_image(bytes: Vec<u8>) -> Result<Vec<u8>, String> {
    if bytes.len() < 120
        || !bytes.starts_with(b"\x7fELF")
        || u64::from_le_bytes(bytes[96..104].try_into().unwrap()) != bytes.len() as u64
    {
        return Err("ELF stage length mismatch".into());
    }
    Ok(bytes)
}

#[cfg(all(test, unix))]
#[test]
fn distinct_scan_errors_require_a_new_assembler() {
    use std::{fs, os::unix::fs::PermissionsExt};
    let dir = std::env::temp_dir().join(format!("s3-elf7-{}", std::process::id()));
    fs::create_dir(&dir).unwrap();
    let exe = dir.join("elf");
    fs::write(&exe, "#!/bin/sh\nwhile read -r line; do :; done\necho s3elf6\n").unwrap();
    fs::set_permissions(&exe, fs::Permissions::from_mode(0o700)).unwrap();
    let src = include_str!("../../../examples/byte-resume.s");
    let rows = lower(src, None, false, false).unwrap();
    let result = assemble(rows, Some(&dir));
    fs::remove_dir_all(dir).unwrap();
    assert!(result.unwrap_err().contains("incompatible ELF stage"));
}
