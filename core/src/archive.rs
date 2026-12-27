// Read-only archive inspection. Validate the entire input before returning any bytes.
use crate::{
    data::{crc32, hex, BYTE_LIMIT},
    inflate,
    json::J,
};
use std::collections::BTreeMap;
type R<T> = Result<T, String>;
struct Reader<'a> {
    want: Option<&'a str>,
    found: Option<String>,
    entries: Vec<J>,
    names: BTreeMap<String, bool>,
    total: usize,
    limit: usize,
}
impl Reader<'_> {
    fn add(&mut self, name: &str, dir: bool, data: &[u8], packed: usize, method: &str) -> R<()> {
        let name = if dir {
            name.strip_suffix('/').unwrap_or(name)
        } else {
            name
        };
        if name.len() > 4096
            || name.contains(['\\', ':', '\0'])
            || name.split('/').any(|s| matches!(s, "" | "." | ".."))
            || self.names.insert(name.into(), dir).is_some()
        {
            return Err("unsafe or duplicate archive path".into());
        }
        self.total += data.len();
        if self.total > self.limit || (dir && !data.is_empty()) {
            return Err("invalid member size".into());
        }
        if !dir && self.want == Some(name) {
            self.found = Some(hex(data))
        }
        if self.want.is_none() {
            self.entries.push(
                J::obj()
                    .with("name", J::Str(name.into()))
                    .with("directory", J::Bool(dir))
                    .with("size", J::Num(data.len() as f64))
                    .with("packed", J::Num(packed as f64))
                    .with("method", J::Str(method.into())),
            );
        }
        Ok(())
    }
}
pub fn read(src: &[u8], want: Option<&str>) -> R<String> {
    read_limit(src, want, BYTE_LIMIT)
}

// Read binary input directly. An archive need not pass through a hex
// intermediate twice its size. Bound both input and total expansion.
pub fn file(word: &str, args: &[&str]) -> R<String> {
    use std::io::Read;
    let limit = args.last().unwrap().parse::<usize>().ok()
        .filter(|n| (1..=isize::MAX as usize / 2).contains(n))
        .ok_or("invalid archive budget")?;
    let mut input = Vec::new();
    std::fs::File::open(args[0]).map_err(|e| e.to_string())?
        .take(limit as u64 + 1).read_to_end(&mut input).map_err(|e| e.to_string())?;
    if input.len() > limit {
        return Err("archive input exceeds budget".into());
    }
    match word {
        "fs_gunzip" => inflate::gzip_limit(&input, limit).map(|data| hex(&data)),
        "fs_archive" => read_limit(&input, None, limit),
        "fs_member" => read_limit(&input, Some(args[1]), limit),
        _ => Err("unknown archive operation".into()),
    }
}

fn read_limit(src: &[u8], want: Option<&str>, limit: usize) -> R<String> {
    let mut r = Reader {
        limit,
        want,
        found: None,
        entries: vec![],
        names: BTreeMap::new(),
        total: 0,
    };
    let kind = if src.starts_with(&[31, 139]) {
        tar(&inflate::gzip_limit(src, limit)?, &mut r)?;
        "tar.gz"
    } else if src.starts_with(b"PK\x03\x04") || src.starts_with(b"PK\x05\x06") {
        zip(src, &mut r)?;
        "zip"
    } else {
        tar(src, &mut r)?;
        "tar"
    };
    for (name, dir) in &r.names {
        if !dir {
            let prefix = format!("{}/", name);
            if r.names
                .range(prefix.clone()..)
                .next()
                .is_some_and(|(n, _)| n.starts_with(&prefix))
            {
                return Err("archive path conflict".into());
            }
        }
    }
    if want.is_some() {
        return r.found.ok_or_else(|| "member not found".into());
    }
    Ok(J::obj()
        .with("format", J::Str(kind.into()))
        .with("entries", J::Arr(r.entries))
        .dump())
}
fn take(s: &[u8], p: usize, n: usize) -> R<&[u8]> {
    s.get(p..)
        .and_then(|v| v.get(..n))
        .ok_or_else(|| "truncated archive".into())
}
fn text(s: &[u8]) -> R<&str> {
    std::str::from_utf8(s).map_err(|_| "invalid UTF-8 path".into())
}
// Fixed-width fields are read only after taking a full record.
fn short(s: &[u8], p: usize) -> usize {
    u16::from_le_bytes(s[p..p + 2].try_into().unwrap()) as usize
}
fn long(s: &[u8], p: usize) -> usize {
    u32::from_le_bytes(s[p..p + 4].try_into().unwrap()) as usize
}
fn zip(s: &[u8], r: &mut Reader) -> R<()> {
    let end = (s.len().saturating_sub(65557)..s.len().saturating_sub(21))
        .rev()
        .find(|&p| s[p..].starts_with(b"PK\x05\x06") && p + 22 + short(s, p + 20) == s.len())
        .ok_or("missing ZIP directory")?;
    let e = &s[end..];
    let mut p = long(e, 16);
    let count = short(e, 10);
    if long(e, 4) != 0 || short(e, 8) != count || p > end || long(e, 12) != end - p {
        return Err("invalid or multi-disk ZIP".into());
    }
    let local = &s[..p];
    let mut spans = BTreeMap::new();
    for _ in 0..count {
        let h = take(&s[..end], p, 46)?;
        let (flags, method, packed, size) = (short(h, 8), short(h, 10), long(h, 20), long(h, 24));
        if !h.starts_with(b"PK\x01\x02")
            || flags & !0x80e != 0
            || short(h, 34) != 0
            || !matches!(method, 0 | 8)
            || size > r.limit - r.total
        {
            return Err("unsupported or oversized ZIP entry".into());
        }
        let name = take(s, p + 46, short(h, 28))?;
        p += 46 + name.len() + short(h, 30) + short(h, 32);
        let pos = long(h, 42);
        let l = take(local, pos, 30)?;
        if !l.starts_with(b"PK\x03\x04")
            || l[6..10] != h[8..12]
            || take(local, pos + 30, short(l, 26))? != name
            || (flags & 8 == 0 && l[14..26] != h[16..28])
        {
            return Err("ZIP header mismatch".into());
        }
        let start = pos + 30 + name.len() + short(l, 28);
        let body = take(local, start, packed)?;
        let mut stop = start + packed;
        if flags & 8 != 0 {
            if local[stop..].starts_with(b"PK\x07\x08") {
                stop += 4
            }
            if take(local, stop, 12)? != &h[16..28] {
                return Err("ZIP descriptor mismatch".into());
            }
            stop += 12;
        }
        if spans
            .range(..stop)
            .next_back()
            .is_some_and(|(_, &end)| end > pos)
        {
            return Err("overlapping ZIP members".into());
        }
        spans.insert(pos, stop);
        let inflated;
        let data = if method == 8 {
            inflated = inflate::raw(body, size)?;
            &inflated[..]
        } else {
            body
        };
        if data.len() != size || crc32(data.iter().copied()) as usize != long(h, 16) {
            return Err("ZIP checksum or length".into());
        }
        let dir = name.ends_with(b"/");
        if h[5] == 3 && !matches!(h[41] >> 4, 0 | 4 | 8) {
            return Err("unsupported ZIP file type".into());
        }
        r.add(
            text(name)?,
            dir,
            data,
            packed,
            if method == 8 { "deflate" } else { "store" },
        )?;
    }
    if p != end {
        return Err("invalid ZIP layout".into());
    }
    Ok(())
}
fn octal(v: &[u8]) -> R<usize> {
    let n = text(v)?.trim_matches([' ', '\0']);
    usize::from_str_radix(n, 8).map_err(|_| "invalid tar number".into())
}
fn field(v: &[u8]) -> R<&str> {
    text(v.split(|&b| b == 0).next().unwrap())
}
fn pax(mut data: &[u8]) -> R<Option<String>> {
    let mut path = None;
    while !data.is_empty() {
        let space = data
            .iter()
            .position(|&b| b == 32)
            .ok_or("invalid pax record")?;
        let n = text(&data[..space])?
            .parse()
            .map_err(|_| "invalid pax length")?;
        let record = text(take(data, 0, n)?)?
            .strip_suffix('\n')
            .ok_or("invalid pax terminator")?;
        let (key, value) = record
            .get(space + 1..)
            .and_then(|v| v.split_once('='))
            .ok_or("invalid pax key")?;
        match key {
            "path" => path = Some(value.into()),
            "mtime" | "atime" | "ctime" | "uid" | "gid" | "uname" | "gname" => (),
            _ => return Err("unsupported pax key".into()),
        }
        data = &data[n..];
    }
    Ok(path)
}
fn tar(mut s: &[u8], r: &mut Reader) -> R<()> {
    let mut next = None;
    loop {
        let h = take(s, 0, 512)?;
        if h.iter().all(|&b| b == 0) {
            if s.len() < 1024 || s.len() % 512 != 0 || s.iter().any(|&b| b != 0) || next.is_some() {
                return Err("invalid tar ending".into());
            }
            return Ok(());
        }
        let sum: usize = h
            .iter()
            .enumerate()
            .map(|(i, &b)| {
                if (148..156).contains(&i) {
                    32
                } else {
                    b as usize
                }
            })
            .sum();
        if sum != octal(&h[148..156])? {
            return Err("tar header checksum".into());
        }
        let n = octal(&h[124..136])?;
        let body = take(s, 512, n)?;
        let end = 512 + ((n + 511) / 512) * 512;
        if take(s, 512 + n, end - 512 - n)?.iter().any(|&b| b != 0) {
            return Err("invalid tar padding".into());
        }
        s = &s[end..];
        if h[156] == b'x' && next.is_none() {
            next = Some(pax(body)?);
            continue;
        }
        if !matches!(h[156], 0 | b'0' | b'5') {
            return Err("unsupported tar file type".into());
        }
        let mut name = field(&h[..100])?.to_owned();
        if &h[257..263] == b"ustar\0" && h[345] != 0 {
            name = format!("{}/{}", field(&h[345..500])?, name)
        }
        r.add(
            &next.take().flatten().unwrap_or(name),
            h[156] == b'5',
            body,
            n,
            "store",
        )?;
    }
}
