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

use super::{reject, Value::*, R};
use std::rc::Rc;

#[derive(Default)]
pub(super) struct Scan {
    data: Option<Rc<str>>,
    start: (usize, usize),
    runs: usize,
    printed: usize,
}
impl Scan {
    pub(super) fn step(&mut self, data: &Rc<str>, args: &[super::Value]) -> R<usize> {
        match (self.data.as_ref(), args) {
            (None, [Num(p), Num(s)]) => {
                let mut fields = data.split_whitespace();
                let states = fields.next().and_then(index).unwrap_or(0);
                let length = fields.next().and_then(index).unwrap_or(0);
                if !(0.0..=length as f64).contains(p)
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
        if self.printed != self.runs {
            return reject("print the byte_walk offset and state together");
        }
        Ok(self
            .data
            .as_ref()
            .map(|d| format!("walk {} {} {} {d}", self.start.0, self.start.1, self.runs)))
    }
}
