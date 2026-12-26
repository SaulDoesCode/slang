//! A materialized numeric row and its ordered, checked overwrites.
//! Slots 0..15 follow SCAN_SLOTS, 16 is argc and 17 is a constant.
use super::*;
use std::fmt::Write;

#[derive(Clone, Copy, PartialEq, Eq)]
pub(super) struct Address(u8, i32);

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
            Count => Ok(Self(16, -1)),
            Num(n) => Ok(Self(17, series::integer(*n)?)),
            Reduced(xs) => {
                let (slot, offset) = xs.index_slot()?;
                Ok(Self(slot, offset))
            }
            _ => reject("unsupported runtime list index"),
        }
    }
}

#[derive(Clone, PartialEq, Eq)]
pub(super) struct Row {
    data: Rc<Vec<i32>>,
    writes: Vec<(&'static str, Address, i32)>,
}

impl Row {
    pub(super) fn new(xs: &Value) -> R<Rc<Self>> {
        let data = match xs {
            Indexed(row) => return Ok(row.clone()),
            Array(xs) => xs.literals()?.to_vec(),
            Cells(xs) => xs.iter().map(|v| number(&Value::from_cell(v))).collect::<R<_>>()?,
            _ => return reject("expected materialized numeric row"),
        };
        if data.len() > 4096 {
            return reject("runtime list exceeds 4096 cells");
        }
        Ok(Rc::new(Self { data: Rc::new(data), writes: vec![] }))
    }

    pub(super) fn len(&self) -> usize {
        self.data.len()
    }

    pub(super) fn update(&mut self, i: Address, value: &Value) -> R<()> {
        self.push("set", i, number(value)?)
    }

    pub(super) fn fill(&mut self, count: &Value, value: i32) -> R<()> {
        match count {
            Count => (),
            Reduced(xs) if xs.match_slot().is_some_and(|s| s < 8) => (),
            _ => return reject("unproven list fill count"),
        }
        self.push("fill", Address::new(count)?, value)
    }

    fn push(&mut self, kind: &'static str, i: Address, value: i32) -> R<()> {
        if self.writes.len() >= 128 {
            return reject("runtime list exceeds 128 updates");
        }
        self.writes.push((kind, i, value));
        Ok(())
    }

    pub(super) fn encode(&self, read: Option<(Address, &Value)>) -> R<String> {
        let bytes: Vec<_> = self.data.iter().flat_map(|x| x.to_le_bytes()).collect();
        let data = if bytes.is_empty() { "-".into() } else { crate::data::hex(&bytes) };
        let mut row = format!("indexed {} {data} {}", self.len(), self.writes.len());
        for &(kind, Address(slot, offset), value) in &self.writes {
            write!(row, " {kind} {slot} {offset} {value}").unwrap();
        }
        match read {
            Some((Address(slot, offset), old)) => {
                write!(row, " get {slot} {offset} {}", number(old)?).unwrap();
            }
            None => row.push_str(" all 0"),
        }
        Ok(row)
    }
}
