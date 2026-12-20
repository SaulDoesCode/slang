//! Recovered Flats query slot convention over the current snapshot store.
use crate::flat::Store;
use crate::json::J;
use crate::rt::{fmt_num, List, Program, Rt, Status, Val};

fn persistent(name: &str) -> bool {
    name.starts_with('^') && name.len() > 1 && !name.contains('\u{1}')
}

fn encode(v: &Val) -> String {
    match v {
        Val::N(x) => format!("n{}", fmt_num(*x)),
        _ => format!("t{}", v.text()),
    }
}

fn decode(s: &str) -> Result<Val, String> {
    if let Some(n) = s.strip_prefix('n') {
        return n
            .parse()
            .map(Val::N)
            .map_err(|_| "invalid saved number".into());
    }
    s.strip_prefix('t')
        .map(|t| Val::of(t.into()))
        .ok_or_else(|| "invalid saved value".into())
}

fn list(s: &str) -> Result<List, String> {
    if let Some(nums) = s.strip_prefix('N') {
        return nums
            .split_whitespace()
            .map(str::parse)
            .collect::<Result<Vec<_>, _>>()
            .map(List::nums_of)
            .map_err(|_| "invalid numeric list".into());
    }
    let mut tail = s.strip_prefix('V').ok_or("invalid list tag")?;
    let mut items = vec![];
    while !tail.is_empty() {
        let (len, bytes) = tail.split_once(' ').ok_or("missing item length")?;
        let size: usize = len.parse().map_err(|_| "invalid item length")?;
        items.push(decode(bytes.get(..size).ok_or("invalid item boundary")?)?);
        tail = &bytes[size..];
    }
    Ok(List::V(items.into()))
}

fn encode_list(xs: &List) -> String {
    if let Some(ns) = xs.nums() {
        return format!(
            "N{}",
            ns.iter()
                .copied()
                .map(fmt_num)
                .collect::<Vec<_>>()
                .join(" ")
        );
    }
    let mut s = String::from("V");
    for v in xs.to_vals() {
        let item = encode(&v);
        s.push_str(&format!("{} {item}", item.len()));
    }
    s
}

// Preserve the original stack shapes. The CLI streams one JSON record at a
// time so a prefix scan need not also accumulate an answer table.
fn record(rt: &mut Rt, tag: &str, cells: Vec<J>) {
    let line = J::Obj(vec![(tag.into(), J::Arr(cells))]).dump();
    rt.out.write_all(line.as_bytes());
    rt.out.write_all(b"\n");
}

fn cell(v: Val) -> J {
    match v {
        Val::N(n) => J::Num(n),
        v => J::Str(v.text().into_owned()),
    }
}

fn emit_key(rt: &mut Rt) {
    let key = rt.pop_text("emit_kv");
    let Some(db) = rt.data.query.as_mut() else {
        rt.fail("query handle unavailable".into())
    };
    let value = db.staged().get(&key).cloned().unwrap_or_default();
    record(rt, "row", vec![J::Str(key), J::Str(value)]);
}

fn bindings(rt: &mut Rt) {
    rt.add_native("cols", |rt| {
        let cells = rt
            .args
            .drain(..)
            .map(|v| J::Str(v.text().into_owned()))
            .collect();
        record(rt, "cols", cells);
    });
    rt.add_native("emit", |rt| {
        let cells = rt.args.drain(..).map(cell).collect();
        record(rt, "row", cells);
    });
    rt.add_native("emit_each", |rt| {
        for v in std::mem::take(&mut rt.args) {
            record(rt, "row", vec![cell(v)]);
        }
    });
    rt.add_native("emit_kv", emit_key);
    rt.add_native("emit_kvs", |rt| {
        for key in std::mem::take(&mut rt.args) {
            rt.args.push(key);
            emit_key(rt);
        }
    });
}

pub fn run(path: &str, space: &str, src: &str, args: Vec<String>, dry: bool) -> Result<(), String> {
    static PROGRAM: Program = Program::with_lib(crate::LIB);
    if space.is_empty() || space.contains('/') {
        return Err("expected one name space component".into());
    }
    let (mut db, existed) = Store::query(path)?;
    let prefix = format!("s/{space}/");
    let mut rt = Rt::new(&PROGRAM);
    rt.set_argv(args);
    for (key, value) in db
        .staged()
        .range(prefix.clone()..)
        .take_while(|(k, _)| k.starts_with(&prefix))
    {
        let mut rest = key[prefix.len()..].chars();
        let slot = rest.next();
        let name = rest.as_str();
        if !persistent(name) {
            continue;
        }
        let id = rt.it.sym(name);
        match slot {
            Some('n') => rt.nset(id, value.parse().map_err(|_| "invalid saved number")?),
            Some('m') => rt.mset(id, decode(value)?),
            Some('l') => rt.set_list(id, list(value)?),
            _ => continue,
        }
    }
    rt.data.query = Some(db);
    bindings(&mut rt);
    let status = rt.run_text(src);
    rt.flush();
    match status {
        Status::Done | Status::Exit(0) => (),
        Status::Error(e) => return Err(e),
        Status::Exit(n) => return Err(format!("query exited with {n}")),
        _ => return Err("query did not complete".into()),
    }
    if dry {
        return Ok(());
    }
    let mut db = rt.data.query.take().ok_or("lost transaction")?;
    let rows = db.staged();
    for (i, name) in rt.it.names.iter().enumerate() {
        if !persistent(name) {
            continue;
        }
        let slots = [
            ('m', rt.mem.get(i).and_then(Option::as_ref).map(encode)),
            ('n', rt.nums.get(i).copied().flatten().map(fmt_num)),
            (
                'l',
                rt.lists.get(i).and_then(Option::as_ref).map(encode_list),
            ),
        ];
        for (slot, value) in slots {
            let key = format!("{prefix}{slot}{name}");
            if let Some(v) = value {
                rows.insert(key, v);
            } else {
                rows.remove(&key);
            }
        }
    }
    db.finish(existed)
}
