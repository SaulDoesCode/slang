// RFC 1951 streams share a bounded output buffer across RFC 1952 members.
use crate::data::{crc32, BYTE_LIMIT};
type R<T> = Result<T, String>;
struct Bits<'a> {
    src: &'a [u8],
    at: usize,
}
impl Bits<'_> {
    fn get(&mut self, n: usize) -> R<usize> {
        let mut v = 0;
        for i in 0..n {
            let b = *self.src.get(self.at / 8).ok_or("short DEFLATE stream")?;
            v |= (((b >> (self.at % 8)) & 1) as usize) << i;
            self.at += 1;
        }
        Ok(v)
    }
    fn used(&self) -> usize {
        (self.at + 7) / 8
    }
}

// Canonical codes in length order. Huffman codes arrive high bit first.
struct Tree {
    counts: [usize; 16],
    symbols: Vec<usize>,
}
impl Tree {
    fn new(lengths: &[usize], complete: bool) -> R<Self> {
        let mut counts = [0; 16];
        let mut symbols = Vec::new();
        let mut free = 1usize;
        for len in 1..=15 {
            for (i, &n) in lengths.iter().enumerate() {
                if n == len {
                    counts[len] += 1;
                    symbols.push(i)
                }
            }
            free = (free * 2)
                .checked_sub(counts[len])
                .ok_or("oversubscribed Huffman tree")?;
        }
        if free != 0 && (complete || symbols.len() != counts[1]) {
            return Err("incomplete Huffman tree".into());
        }
        Ok(Self { counts, symbols })
    }
    fn read(&self, b: &mut Bits) -> R<usize> {
        let (mut index, mut code) = (0, 0);
        for &count in &self.counts[1..] {
            code = code * 2 + b.get(1)?;
            if code < count {
                return Ok(self.symbols[index + code]);
            }
            code -= count;
            index += count;
        }
        Err("invalid Huffman code".into())
    }
}
fn dynamic(b: &mut Bits) -> R<(Tree, Tree)> {
    let (nl, nd, nc) = (257 + b.get(5)?, 1 + b.get(5)?, 4 + b.get(4)?);
    if nl > 286 {
        return Err("invalid literal count".into());
    }
    let mut lens = [0; 19];
    for &i in &[
        16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15,
    ][..nc]
    {
        lens[i] = b.get(3)?
    }
    let tree = Tree::new(&lens, true)?;
    let mut codes = Vec::new();
    while codes.len() < nl + nd {
        let (v, n) = match tree.read(b)? {
            16 => (*codes.last().ok_or("missing previous code")?, 3 + b.get(2)?),
            17 => (0, 3 + b.get(3)?),
            18 => (0, 11 + b.get(7)?),
            v => (v, 1),
        };
        if codes.len() + n > nl + nd {
            return Err("long code repeat".into());
        }
        codes.resize(codes.len() + n, v);
    }
    if codes[256] == 0 {
        return Err("missing block terminator".into());
    }
    Ok((
        Tree::new(&codes[..nl], false)?,
        Tree::new(&codes[nl..], false)?,
    ))
}
fn stream(src: &[u8], out: &mut Vec<u8>, limit: usize) -> R<usize> {
    let start = out.len();
    let mut b = Bits { src, at: 0 };
    let mut fixed = None;
    loop {
        let last = b.get(1)?;
        let kind = b.get(2)?;
        if kind == 0 {
            b.at = b.used() * 8;
            let n = b.get(16)?;
            if n ^ b.get(16)? != 65535 || out.len() + n > limit {
                return Err("invalid or oversized stored block".into());
            }
            out.extend_from_slice(
                src.get(b.used()..b.used() + n)
                    .ok_or("short stored block")?,
            );
            b.at += 8 * n;
        } else {
            let trees;
            let (lit, dist) = match kind {
                1 => {
                    if fixed.is_none() {
                        let mut l = [8; 288];
                        l[144..256].fill(9);
                        l[256..280].fill(7);
                        fixed = Some((Tree::new(&l, true)?, Tree::new(&[5; 32], true)?))
                    }
                    fixed.as_ref().unwrap()
                }
                2 => {
                    trees = dynamic(&mut b)?;
                    &trees
                }
                _ => return Err("reserved block type".into()),
            };
            loop {
                let v = lit.read(&mut b)?;
                if v == 256 {
                    break;
                }
                if out.len() >= limit {
                    return Err("inflated data exceeds limit".into());
                }
                if v < 256 {
                    out.push(v as u8);
                    continue;
                }
                let i = v - 257;
                let base = *[
                    3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67,
                    83, 99, 115, 131, 163, 195, 227, 258,
                ]
                .get(i)
                .ok_or("reserved length")?;
                let len = base
                    + b.get(if i == 28 {
                        0
                    } else {
                        (i / 4).saturating_sub(1)
                    })?;
                let d = dist.read(&mut b)?;
                if d >= 30 {
                    return Err("reserved distance".into());
                }
                let extra = (d / 2).saturating_sub(1);
                let back = if d < 4 {
                    d + 1
                } else {
                    1 + ((2 + d % 2) << extra) + b.get(extra)?
                };
                if back > out.len() - start || out.len() + len > limit {
                    return Err("invalid or oversized DEFLATE match".into());
                }
                for _ in 0..len {
                    out.push(out[out.len() - back])
                }
            }
        }
        if last != 0 {
            return Ok(b.used());
        }
    }
}
pub fn raw(src: &[u8], limit: usize) -> R<Vec<u8>> {
    let mut out = Vec::new();
    if stream(src, &mut out, limit)? != src.len() {
        return Err("trailing DEFLATE data".into());
    }
    Ok(out)
}
pub fn gzip(src: &[u8]) -> R<Vec<u8>> {
    gzip_limit(src, BYTE_LIMIT)
}

pub fn gzip_limit(mut src: &[u8], limit: usize) -> R<Vec<u8>> {
    let mut out = Vec::new();
    loop {
        if src.len() < 18 || src[..3] != [31, 139, 8] || src[3] & 224 != 0 {
            return Err("invalid gzip header".into());
        }
        let flags = src[3];
        let mut p = 10;
        if flags & 4 != 0 {
            p += 2 + u16::from_le_bytes([src[10], src[11]]) as usize
        }
        for mask in [8, 16] {
            if flags & mask != 0 {
                p += 1 + src
                    .get(p..)
                    .and_then(|s| s.iter().position(|&v| v == 0))
                    .ok_or("short gzip string")?
            }
        }
        if flags & 2 != 0 {
            let check = src.get(p..p + 2).ok_or("short gzip checksum")?;
            if check != (crc32(src[..p].iter().copied()) as u16).to_le_bytes() {
                return Err("gzip header checksum".into());
            }
            p += 2;
        }
        let start = out.len();
        p += stream(
            src.get(p..).ok_or("short gzip header")?,
            &mut out,
            limit,
        )?;
        let tail = src.get(p..p + 8).ok_or("short gzip trailer")?;
        if tail[..4] != crc32(out[start..].iter().copied()).to_le_bytes()
            || tail[4..] != ((out.len() - start) as u32).to_le_bytes()
        {
            return Err("gzip checksum or length".into());
        }
        src = &src[p + 8..];
        if src.is_empty() {
            return Ok(out);
        }
    }
}
