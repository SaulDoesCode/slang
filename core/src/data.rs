// Commands shared by the machine, a standalone build and generated native Rust.
use crate::flat::Store;
use crate::json::J;
use std::collections::{BTreeMap, HashMap};
use std::io::{ErrorKind, Read, Write};
use std::net::{SocketAddr, TcpListener, TcpStream, UdpSocket};
use std::time::{Duration, Instant};

type Reply = Result<String, String>;

#[derive(Default)]
pub struct Data {
    search: ByteSearch,
    tcp: HashMap<String, Endpoint>,
    sockets: HashMap<String, UdpSocket>,
    stores: HashMap<String, Store>,
    pub(crate) query: Option<Store>,
}

fn io(e: std::io::Error) -> String {
    e.to_string()
}

// Independent nibble conversions allow vectorization without target intrinsics.
fn encode_hex(src: &[u8], dst: &mut [u8]) {
    fn digit(n: u8) -> u8 {
        b'0' + n + if n > 9 { 39 } else { 0 }
    }
    debug_assert_eq!(src.len() * 2, dst.len());
    for (&byte, pair) in src.iter().zip(dst.chunks_exact_mut(2)) {
        pair[0] = digit(byte >> 4);
        pair[1] = digit(byte & 15);
    }
}

pub(crate) fn hex(bytes: &[u8]) -> String {
    let mut out = vec![0; bytes.len() * 2];
    encode_hex(bytes, &mut out);
    String::from_utf8(out).unwrap()
}

fn valid_hex(s: &str) -> bool {
    // Reduce each block without an early exit on every digit.
    s.len() % 2 == 0
        && s.as_bytes().chunks(128).all(|block| {
            block.iter().fold(true, |ok, &b| {
                ok & ((b.wrapping_sub(b'0') < 10) | ((b | 32).wrapping_sub(b'a') < 6))
            })
        })
}

fn bytes(s: &str) -> Result<Vec<u8>, String> {
    if !valid_hex(s) {
        return Err("invalid hex".into());
    }
    Ok(decode_hex(s))
}

fn decode_hex(s: &str) -> Vec<u8> {
    hex_octets(s).collect()
}

// Call only after validating the entire source, including unused suffixes.
pub(crate) fn hex_octets(s: &str) -> impl Iterator<Item = u8> + '_ {
    fn value(c: u8) -> u8 {
        if c <= b'9' {
            c - b'0'
        } else {
            (c | 32) - b'a' + 10
        }
    }
    s.as_bytes()
        .chunks_exact(2)
        .map(|p| (value(p[0]) << 4) | value(p[1]))
}

// Byte strings cross the machine boundary as pairs of hex digits. Keep
// file effects separate from the page format and transaction policy.
pub(crate) const BYTE_LIMIT: usize = 16 << 20;
fn size(s: &str) -> Result<usize, String> {
    s.parse::<usize>()
        .ok()
        .filter(|n| *n <= BYTE_LIMIT)
        .ok_or_else(|| "invalid byte count".into())
}
pub(crate) fn octets(s: &str) -> Result<&str, String> {
    if s.len() > BYTE_LIMIT * 2 || !valid_hex(s) {
        return Err("invalid hex".into());
    }
    Ok(s)
}

fn read_bytes(path: &str, offset: &str, count: &str) -> Reply {
    use std::io::{Seek, SeekFrom};
    let mut f = std::fs::File::open(path).map_err(io)?;
    let start = offset.parse::<u64>().map_err(|_| "invalid offset")?;
    f.seek(SeekFrom::Start(start)).map_err(io)?;
    let n = size(count)?;
    let mut data = Vec::new();
    let cap = if n == 0 { BYTE_LIMIT + 1 } else { n };
    f.take(cap as u64).read_to_end(&mut data).map_err(io)?;
    if data.len() > BYTE_LIMIT || (n != 0 && data.len() != n) {
        return Err("invalid read length".into());
    }
    Ok(hex(&data))
}

// Both callers hold the sibling lock and pass validated hex. Stream the
// exact comparison even when a replacement has the same size and timestamp.
fn verify_base(file: &mut std::fs::File, base: &str) -> Result<(), String> {
    if file.metadata().map_err(io)?.len() != (base.len() / 2) as u64 {
        return Err("file changed".into());
    }
    let mut raw = [0; 8192];
    let mut encoded = [0; 16384];
    for chunk in base.as_bytes().chunks(encoded.len()) {
        let portion = &mut raw[..chunk.len() / 2];
        file.read_exact(portion).map_err(io)?;
        let actual = &mut encoded[..chunk.len()];
        encode_hex(portion, actual);
        if actual != chunk && !actual.eq_ignore_ascii_case(chunk) {
            return Err("file changed".into());
        }
    }
    let mut extra = [0];
    if file.read(&mut extra).map_err(io)? != 0 {
        return Err("file changed".into());
    }
    Ok(())
}

// All publication operations reserve the same sibling. The caller owns
// framing and must reopen on an uncertain write or sync failure.
fn append_bytes(path: &str, base: &str, suffix: &str) -> Reply {
    use std::fs::{self, OpenOptions};
    let base = octets(base)?;
    let extra = decode_hex(octets(suffix)?);
    let total = base.len() / 2 + extra.len();
    if total > BYTE_LIMIT {
        return Err("file too large".into());
    }
    let tmp = format!("{path}.pending");
    let lock = OpenOptions::new()
        .create_new(true)
        .write(true)
        .open(&tmp)
        .map_err(io)?;
    let result = (|| {
        let mut file = OpenOptions::new()
            .read(true)
            .append(true)
            .open(path)
            .map_err(io)?;
        verify_base(&mut file, base)?;
        file.write_all(&extra).map_err(io)?;
        file.sync_all().map_err(io)?;
        Ok(total.to_string())
    })();
    drop(lock);
    let _ = fs::remove_file(tmp);
    result
}

#[cfg(unix)]
fn sync_parent(path: &str) -> Result<(), String> {
    let dir = std::path::Path::new(path)
        .parent()
        .filter(|p| !p.as_os_str().is_empty())
        .unwrap_or_else(|| std::path::Path::new("."));
    std::fs::File::open(dir)
        .and_then(|d| d.sync_all())
        .map_err(io)
}

// Compare and publish under the same sibling lock. An existing lock
// belongs to its creator, even after a crash.
fn publish_bytes(path: &str, base: &str, next: &str) -> Reply {
    use std::fs::{self, OpenOptions};
    let expected = if base == "-" {
        None
    } else {
        Some(octets(base)?)
    };
    let next = decode_hex(octets(next)?);
    let tmp = format!("{path}.pending");
    let mut file = OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(&tmp)
        .map_err(io)?;
    let result = (|| {
        match std::fs::File::open(path) {
            Ok(mut f) => verify_base(&mut f, expected.ok_or("file exists")?)?,
            Err(e) if expected.is_none() && e.kind() == std::io::ErrorKind::NotFound => {}
            Err(e) => return Err(io(e)),
        }
        file.write_all(&next).map_err(io)?;
        file.sync_all().map_err(io)?;
        drop(file);
        if expected.is_none() {
            fs::hard_link(&tmp, path).map_err(io)?;
            let _ = fs::remove_file(&tmp);
        } else {
            fs::rename(&tmp, path).map_err(io)?;
        }
        Ok(String::new())
    })();
    if result.is_err() {
        let _ = fs::remove_file(&tmp);
    }
    #[cfg(unix)]
    if result.is_ok() {
        sync_parent(path)?;
    }
    result
}

// Compare while holding the same sibling lock as publish_bytes. The caller
// supplies the publication block and owns the recovery protocol. A failed
// write may leave staged data on disk, so callers must reread before retry.
fn patch_bytes(path: &str, base: &str, next: &str, width: &str, last: &str) -> Reply {
    use std::fs::{self, OpenOptions};
    use std::io::{Seek, SeekFrom};
    let old = decode_hex(octets(base)?);
    let new = decode_hex(octets(next)?);
    let width = size(width)?;
    let last = size(last)?;
    if width == 0 || old.len() != new.len() || old.len() % width != 0 || last >= old.len() / width {
        return Err("invalid block layout".into());
    }
    let tmp = format!("{path}.pending");
    let lock = OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(&tmp)
        .map_err(io)?;
    let result = (|| {
        let mut file = OpenOptions::new()
            .read(true)
            .write(true)
            .open(path)
            .map_err(io)?;
        let mut actual = Vec::new();
        (&mut file)
            .take(old.len() as u64 + 1)
            .read_to_end(&mut actual)
            .map_err(io)?;
        if actual != old {
            return Err("file changed".into());
        }
        drop(actual);
        let mut written = 0;
        for i in (0..old.len() / width)
            .filter(|&i| i != last)
            .chain(std::iter::once(last))
        {
            if i == last && written > 0 {
                file.sync_data().map_err(io)?;
            }
            let range = i * width..(i + 1) * width;
            if old[range.clone()] != new[range.clone()] {
                file.seek(SeekFrom::Start(range.start as u64)).map_err(io)?;
                file.write_all(&new[range]).map_err(io)?;
                written += 1;
            }
        }
        file.sync_all().map_err(io)?;
        Ok(written.to_string())
    })();
    drop(lock);
    let _ = fs::remove_file(tmp);
    result
}

// A batch copies source blocks and overlays bounded literal ranges. The
// guard covers a caller-selected file prefix. Publish the last block last.
fn batch_bytes(path: &str, prefix: &str, width: &str, plan: &str) -> Reply {
    use std::fs::{self, OpenOptions};
    use std::io::{Seek, SeekFrom};
    fn field(input: &mut &[u8]) -> Result<usize, String> {
        let word = input.get(..2).ok_or("short block plan")?;
        *input = &input[2..];
        Ok(u16::from_le_bytes([word[0], word[1]]) as usize)
    }
    let guard = decode_hex(octets(prefix)?);
    let width = size(width)?;
    let raw = decode_hex(octets(plan)?);
    if !(1..=65535).contains(&width) || guard.is_empty() || raw.is_empty() {
        return Err("invalid block layout".into());
    }
    let mut plan = raw.as_slice();
    let mut commands = Vec::new();
    let mut written = std::collections::HashSet::new();
    while !plan.is_empty() {
        let src = field(&mut plan)?;
        let dst = field(&mut plan)?;
        if written.contains(&src) || !written.insert(dst) || commands.len() >= 4096 {
            return Err("overlapping block plan".into());
        }
        let count = field(&mut plan)?;
        let mut patches = Vec::new();
        if count > width {
            return Err("invalid patch count".into());
        }
        for _ in 0..count {
            let pos = field(&mut plan)?;
            let len = field(&mut plan)?;
            if len == 0 || pos + len > width || len > plan.len() {
                return Err("invalid patch range".into());
            }
            patches.push((pos, &plan[..len]));
            plan = &plan[len..];
        }
        commands.push((src, dst, patches));
    }
    let tmp = format!("{path}.pending");
    let lock = OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(&tmp)
        .map_err(io)?;
    let result = (|| {
        let mut file = OpenOptions::new()
            .read(true)
            .write(true)
            .open(path)
            .map_err(io)?;
        let length = file.metadata().map_err(io)?.len();
        let blocks = length / width as u64;
        if length % width as u64 != 0
            || commands
                .iter()
                .any(|&(src, dst, _)| src as u64 >= blocks || dst as u64 > blocks)
        {
            return Err("block outside file".into());
        }
        let mut block = vec![0; width];
        for chunk in guard.chunks(width) {
            file.read_exact(&mut block[..chunk.len()]).map_err(io)?;
            if chunk != &block[..chunk.len()] {
                return Err("file changed".into());
            }
        }
        let mut old = vec![0; width];
        let mut count = 0;
        for (i, (src, dst, patches)) in commands.iter().enumerate() {
            file.seek(SeekFrom::Start((*src * width) as u64))
                .map_err(io)?;
            file.read_exact(&mut block).map_err(io)?;
            for &(pos, data) in patches {
                block[pos..pos + data.len()].copy_from_slice(data);
            }
            if i + 1 == commands.len() && count > 0 {
                file.sync_data().map_err(io)?;
            }
            let offset = (*dst * width) as u64;
            if offset < length {
                file.seek(SeekFrom::Start(offset)).map_err(io)?;
                file.read_exact(&mut old).map_err(io)?;
                if old == block {
                    continue;
                }
            }
            file.seek(SeekFrom::Start(offset)).map_err(io)?;
            file.write_all(&block).map_err(io)?;
            count += 1;
        }
        file.sync_all().map_err(io)?;
        Ok(count.to_string())
    })();
    drop(lock);
    let _ = fs::remove_file(tmp);
    result
}

// Sample one eight-byte window every 16 bytes. Removing the first
// byte's mask gives the same key for all 256 XOR views of a window.
// Every needle of at least 23 bytes contains a complete sampled window.
#[derive(Default)]
struct ByteSearch {
    recent: Vec<SampledBytes>,
}

#[derive(Default)]
struct SampledBytes {
    source: String,
    decoded: Vec<u8>,
    heads: Vec<u32>,
    links: Vec<u32>,
}

impl SampledBytes {
    const STEP: usize = 16;
    const BUCKETS: usize = 16384;

    fn bucket(window: &[u8]) -> usize {
        let bits = u64::from_le_bytes(window[..8].try_into().unwrap());
        let key = bits ^ (window[0] as u64 * 0x0101010101010101);
        (key.wrapping_mul(0x9e3779b97f4a7c15) >> 50) as usize
    }

    fn append(&mut self, tail: &str) -> Result<(), String> {
        if tail.is_empty() {
            return Ok(());
        }
        // Decode before touching the cached prefix. Bad hex must not poison it.
        let extra = bytes(tail)?;
        self.decoded.extend_from_slice(&extra);
        self.source.push_str(tail);
        self.heads.resize(Self::BUCKETS, 0);
        while self.links.len() * Self::STEP + 8 <= self.decoded.len() {
            let bucket = Self::bucket(&self.decoded[self.links.len() * Self::STEP..]);
            self.links.push(self.heads[bucket]);
            self.heads[bucket] = self.links.len() as u32;
        }
        Ok(())
    }

    fn probe(&self, needle: &[u8], masked: bool) -> Option<isize> {
        let mut best = usize::MAX;
        // Very repetitive windows can form long chains. Hand those to the
        // linear search so the first match remains exact even on adversarial data.
        let mut remaining = (self.decoded.len() / needle.len()).clamp(16, 256);
        for skip in 0..Self::STEP {
            let mut entry = self.heads[Self::bucket(&needle[skip..])];
            while entry != 0 {
                remaining = remaining.checked_sub(1)?;
                let i = entry as usize - 1;
                entry = self.links[i];
                let Some(start) = (i * Self::STEP).checked_sub(skip) else {
                    continue;
                };
                if start >= best {
                    continue;
                }
                let Some(candidate) = self.decoded.get(start..start + needle.len()) else {
                    continue;
                };
                let mask = candidate[0] ^ needle[0];
                let equal = if mask == 0 {
                    candidate == needle
                } else {
                    masked && candidate.iter().zip(needle).all(|(a, b)| a ^ b == mask)
                };
                if equal {
                    if start == 0 {
                        return Some(0);
                    }
                    best = start;
                }
            }
        }
        Some(if best == usize::MAX {
            -1
        } else {
            best as isize
        })
    }
}

impl ByteSearch {
    fn find(&mut self, source: &str, pattern: &str, masked: bool) -> Result<Option<isize>, String> {
        // Three independently growing streams cover raw, squared and cubed
        // data. Larger inputs retain the streaming matcher and allocate no index.
        if !(8192..=2 * 1024 * 1024).contains(&source.len())
            || pattern.len() < 46
            || pattern.len() > source.len()
        {
            return Ok(None);
        }
        let needle = bytes(pattern)?;
        let index = self
            .recent
            .iter()
            .enumerate()
            .filter(|(_, item)| source.starts_with(&item.source))
            .max_by_key(|(_, item)| item.source.len())
            .map(|(i, _)| i);
        let mut item = index.map(|i| self.recent.remove(i)).unwrap_or_default();
        item.append(&source[item.source.len()..])?;
        let found = item.probe(&needle, masked).unwrap_or_else(|| {
            search_bytes(needle, masked, item.decoded.len(), |i, j| {
                item.decoded[i..j].iter().copied()
            })
        });
        if self.recent.len() == 3 {
            self.recent.pop();
        }
        self.recent.insert(0, item);
        Ok(Some(found))
    }
}

// Count candidate starts, not bytes. Each partition reads the following
// overlap bytes too, so a match spanning the cut belongs to its left side.
const PROBE_STARTS: usize = 32768;
fn search_width(
    starts: usize,
    overlap: usize,
    sample_ns: u128,
    launch_ns: u128,
    cpus: usize,
) -> usize {
    let cost = |n: usize| sample_ns * n as u128 / (PROBE_STARTS + overlap) as u128;
    let serial = cost(starts + overlap);
    let mut best = serial;
    let mut width = 1;
    for n in 2..=cpus.min(8) {
        let chunk = (starts + n - 1) / n;
        if chunk < PROBE_STARTS.max(overlap * 4) {
            break;
        }
        let time = cost(chunk + overlap) + launch_ns * (n - 1) as u128;
        if time < best {
            best = time;
            width = n;
        }
    }
    // Require at least 25% headroom for contention and timing noise.
    if best * 4 < serial * 3 {
        width
    } else {
        1
    }
}

fn parallel_find(
    starts: usize,
    width: usize,
    overlap: usize,
    find: &(impl Fn(usize, usize) -> isize + Sync),
) -> isize {
    use std::sync::atomic::{AtomicUsize, Ordering};
    let cutoff = AtomicUsize::new(starts);
    // Later ranges can stop once an earlier range succeeds. Recheck at
    // block boundaries so there is no atomic operation per byte.
    let scan = |lo: usize, hi: usize| {
        let block = (64 * 1024).max(8 * overlap);
        for start in (lo..hi).step_by(block) {
            if start >= cutoff.load(Ordering::Relaxed) {
                break;
            }
            let hit = find(start, hi.min(start + block));
            if hit >= 0 {
                cutoff.fetch_min(start, Ordering::Relaxed);
                return hit;
            }
        }
        -1
    };
    std::thread::scope(|scope| {
        let scan = &scan;
        let mut tasks = Vec::new();
        // The caller searches the earliest range. A failed launch leaves
        // a contiguous prefix for it to finish, even after earlier launches.
        let mut end = starts;
        for i in (1..width).rev() {
            let start = starts * i / width;
            let Ok(task) =
                std::thread::Builder::new().spawn_scoped(scope, move || scan(start, end))
            else {
                break;
            };
            tasks.push(task);
            end = start;
        }
        let first = scan(0, end);
        if first >= 0 {
            return first;
        }
        tasks
            .into_iter()
            .rev()
            .map(|t| t.join().unwrap())
            .find(|&v| v >= 0)
            .unwrap_or(-1)
    })
}

fn adaptive_find(
    starts: usize,
    overlap: usize,
    find: impl Fn(usize, usize) -> isize + Sync,
) -> isize {
    if cfg!(target_arch = "wasm32") || starts < 16 * PROBE_STARTS || overlap > starts / 8 {
        return find(0, starts);
    }
    let began = Instant::now();
    let early = find(0, PROBE_STARTS);
    if early >= 0 {
        return early;
    }
    let sample = began.elapsed().as_nanos();
    let remaining = starts - PROBE_STARTS;
    let tail = |lo, hi| find(PROBE_STARTS + lo, PROBE_STARTS + hi);
    with_search_width(remaining, overlap, sample, 8, |width| {
        if width == 1 {
            tail(0, remaining)
        } else {
            parallel_find(remaining, width, overlap, &tail)
        }
    })
}

fn with_search_width<T>(
    remaining: usize,
    overlap: usize,
    sample: u128,
    limit: usize,
    run: impl FnOnce(usize) -> T,
) -> T {
    use std::sync::atomic::{AtomicBool, Ordering};
    use std::sync::OnceLock;
    static LAUNCH: OnceLock<u128> = OnceLock::new();
    static BUSY: AtomicBool = AtomicBool::new(false);
    if limit < 2 {
        return run(1);
    }
    let cap = std::env::var("S3_SEARCH_THREADS")
        .ok()
        .and_then(|s| s.parse::<usize>().ok())
        .unwrap_or(8);
    let cpus = limit
        .min(cap)
        .min(std::thread::available_parallelism().map_or(1, |n| n.get()));
    if cpus < 2 || BUSY.swap(true, Ordering::Relaxed) {
        return run(1);
    }
    struct Permit;
    impl Drop for Permit {
        fn drop(&mut self) {
            BUSY.store(false, Ordering::Relaxed);
        }
    }
    let permit = Permit;
    let launch = *LAUNCH.get_or_init(|| {
        let start = Instant::now();
        if let Ok(worker) = std::thread::Builder::new().spawn(|| ()) {
            worker.join().unwrap();
        }
        start.elapsed().as_nanos().max(1)
    });
    let width = search_width(remaining, overlap, sample, launch, cpus);
    if width == 1 {
        drop(permit);
    }
    run(width)
}

fn search_bytes<Input: Iterator<Item = u8>>(
    mut needle: Vec<u8>,
    masked: bool,
    len: usize,
    read: impl Fn(usize, usize) -> Input + Sync,
) -> isize {
    let overlap = needle.len() - 1;
    // Adjacent XOR differences agree iff a single byte mask maps
    // the entire substring. Stream the haystack through the same KMP.

    if masked {
        differences(&mut needle);
    }
    let links = prefix_links(&needle);
    adaptive_find(len - overlap, overlap, |start, end| {
        first_match(&needle, &links, masked, start, read(start, end + overlap))
    })
}

fn differences(needle: &mut Vec<u8>) {
    for i in 1..needle.len() {
        needle[i - 1] ^= needle[i];
    }
    needle.pop();
}

fn prefix_links(needle: &[u8]) -> Vec<u32> {
    let mut links = vec![0u32; needle.len()];
    let mut j = 0;
    for i in 1..needle.len() {
        while j > 0 && needle[j] != needle[i] {
            j = links[j - 1] as usize;
        }
        j += usize::from(needle[j] == needle[i]);
        links[i] = j as u32;
    }
    links
}

fn first_match(
    needle: &[u8],
    links: &[u32],
    masked: bool,
    start: usize,
    input: impl Iterator<Item = u8>,
) -> isize {
    let mut j = 0;
    let mut previous = 0;
    for (i, b) in input.enumerate() {
        let b = if masked {
            let delta = previous ^ b;
            previous = b;
            if i == 0 {
                continue;
            }
            delta
        } else {
            b
        };
        while j > 0 && needle[j] != b {
            j = links[j - 1] as usize;
        }
        j += usize::from(needle[j] == b);
        if j == needle.len() {
            return (start + i + 1 - j - usize::from(masked)) as isize;
        }
    }
    -1
}

// Borrow the machine's value text only for this call. Workers never see
// the mutable lists or any Rc, and share one immutable KMP failure table.
pub(crate) fn find_rows(
    rows: &[std::borrow::Cow<'_, str>],
    pattern: &str,
    masked: bool,
) -> Result<Vec<f64>, String> {
    let mut needle = decode_hex(octets(pattern)?);
    // Eligibility depends on the original width. A one-byte XOR
    // pattern matches at zero only when the row is nonempty.
    let required = needle.len();
    if masked {
        differences(&mut needle);
    }
    let cost = |s: &std::borrow::Cow<'_, str>| s.len() / 2;
    let links = if rows.iter().any(|s| cost(s) >= required) {
        prefix_links(&needle)
    } else {
        Vec::new()
    };
    let scan = |batch: &[std::borrow::Cow<'_, str>]| -> Result<Vec<f64>, String> {
        batch
            .iter()
            .map(|row| {
                let row = octets(row)?;
                Ok(if row.len() / 2 < required {
                    -1.0
                } else if needle.is_empty() {
                    0.0
                } else {
                    first_match(&needle, &links, masked, 0, hex_octets(row)) as f64
                })
            })
            .collect()
    };
    scan_rows(rows, !needle.is_empty(), scan)
}

// One bit per pattern preserves duplicates without materializing a list
// of every suffix hit. A row can retire each bit only once.
#[derive(Default)]
struct SearchNode {
    // Every non-root node has exactly one incoming edge. Store it here,
    // linking siblings by index. Zero is never a child and ends the chain.
    first: u32,
    sibling: u32,
    fail: u32,
    byte: u8,
    repeats: bool,
    hits: u64,
}

fn child_for(nodes: &[SearchNode], parent: usize, byte: u8) -> Option<usize> {
    let mut child = nodes[parent].first as usize;
    while child != 0 {
        if nodes[child].byte == byte {
            return Some(child);
        }
        child = nodes[child].sibling as usize;
    }
    None
}

#[inline]
fn advance(nodes: &[SearchNode], root: &[usize; 256], mut state: usize, byte: u8) -> usize {
    while state != 0 {
        if nodes[state].repeats && nodes[state].byte == byte {
            return state;
        }
        if let Some(next) = child_for(nodes, state, byte) {
            return next;
        }
        state = nodes[state].fail as usize;
    }
    root[byte as usize]
}

// Keep a third recent pattern set only when all three fit in 2 MiB. Rows and offsets always belong to the current call.
#[derive(Default)]
pub(crate) struct BatchCache([Option<Box<PreparedBatch>>; 3]);

struct PreparedBatch {
    patterns: Vec<String>,
    masked: bool,
    nodes: Vec<SearchNode>,
    root: [usize; 256],
    widths: [usize; 64],
    adjacent: Box<[u64; 1024]>,
    filter_pairs: bool,
}

impl PreparedBatch {
    // Every non-root transition (including a suffix retry) needs an
    // adjacent pair in some pattern. Otherwise only the root can match.
    fn step(&self, state: usize, previous: u8, byte: u8) -> usize {
        let pair = u16::from_be_bytes([previous, byte]) as usize;
        if self.adjacent[pair >> 6] & (1u64 << (pair & 63)) == 0 {
            self.root[byte as usize]
        } else {
            advance(&self.nodes, &self.root, state, byte)
        }
    }

    fn retained_bytes(&self) -> usize {
        use std::mem::{size_of, size_of_val};
        size_of_val(self) + size_of_val(&*self.adjacent) + self.nodes.capacity() * size_of::<SearchNode>()
            + self.patterns.capacity() * size_of::<String>()
            + self.patterns.iter().map(String::capacity).sum::<usize>()
    }
}

fn prepare_batch(patterns: &[std::borrow::Cow<'_, str>], masked: bool) -> Result<Box<PreparedBatch>, String> {
    let mut nodes = vec![SearchNode::default()];
    let mut widths = [0; 64];
    let mut adjacent = Box::new([0u64; 1024]);
    let mut total = 0;
    for (id, pattern) in patterns.iter().enumerate() {
        total += pattern.len();
        if total > 131072 {
            return Err("batch patterns exceed 64 KiB".into());
        }
        let mut word = decode_hex(octets(pattern)?);
        widths[id] = word.len();
        if masked {
            differences(&mut word);
        }
        for pair in word.windows(2) {
            let index = u16::from_be_bytes([pair[0], pair[1]]) as usize;
            adjacent[index >> 6] |= 1u64 << (index & 63);
        }
        let mut at = 0;
        for b in word {
            at = child_for(&nodes, at, b).unwrap_or_else(|| {
                // The 64 KiB pattern limit bounds the largest index at 65,536.
                let next = nodes.len();
                nodes.push(SearchNode {
                    byte: b, sibling: nodes[at].first, ..SearchNode::default()
                });
                nodes[at].first = next as u32;
                next
            });
        }
        nodes[at].hits |= 1 << id;
    }
    // A trie just beyond a growth boundary can reserve almost twice its
    // live storage. Compact once before charging it to the rotation cache.
    if nodes.capacity() > nodes.len() + nodes.len() / 4 {
        nodes.shrink_to_fit();
    }
    // Full cached queries favor the plain walk by three-sixteenths
    // coverage on uniform and skewed inputs (time_skewed_batches).
    // Small sets cannot reach the threshold even without duplicates.
    const DENSE: u32 = 12 * 1024;
    let filter_pairs = total / 2 < DENSE as usize
        || adjacent.iter().map(|word| word.count_ones()).sum::<u32>() < DENSE;
    let root = link_batch(&mut nodes);
    Ok(Box::new(PreparedBatch {
        patterns: patterns.iter().map(|p| p.to_string()).collect(),
        masked, nodes, root, widths, adjacent, filter_pairs,
    }))
}

fn link_batch(nodes: &mut [SearchNode]) -> [usize; 256] {
    let mut root = [0; 256];
    let mut queue = std::collections::VecDeque::new();
    let mut child = nodes[0].first as usize;
    while child != 0 {
        root[nodes[child].byte as usize] = child;
        queue.push_back(child);
        child = nodes[child].sibling as usize;
    }
    while let Some(parent) = queue.pop_front() {
        // A repeated byte can return to this prefix through its suffix.
        // Cache that self-loop once, particularly for wide sibling lists.
        let byte = nodes[parent].byte;
        let suffix = nodes[parent].fail as usize;
        nodes[parent].repeats = child_for(nodes, suffix, byte) == Some(parent)
            && child_for(nodes, parent, byte).is_none();
        let mut child = nodes[parent].first as usize;
        while child != 0 {
            let suffix = advance(nodes, &root, nodes[parent].fail as usize, nodes[child].byte);
            nodes[child].fail = suffix as u32;
            if suffix != 0 {
                nodes[child].hits |= nodes[suffix].hits;
            }
            queue.push_back(child);
            child = nodes[child].sibling as usize;
        }
    }
    root
}

#[cfg(test)]
pub(crate) fn find_many_rows(
    rows: &[std::borrow::Cow<'_, str>],
    patterns: &[std::borrow::Cow<'_, str>],
    masked: bool,
) -> Result<Vec<f64>, String> {
    BatchCache::default().search(rows, patterns, masked)
}

impl BatchCache {
    pub(crate) fn search(
        &mut self,
        rows: &[std::borrow::Cow<'_, str>],
        patterns: &[std::borrow::Cow<'_, str>],
        masked: bool,
    ) -> Result<Vec<f64>, String> {
        let count = patterns.len();
        if !(1..=64).contains(&count) || rows.len() > (1 << 20) / count {
            return Err("batch size out of range".into());
        }
        // Compare contents, including duplicates and order. A list may be
        // mutated in place or overwritten by an aliased destination.
        let matches = |p: &PreparedBatch| p.masked == masked && p.patterns == patterns;
        if let Some(i) = self.0.iter().position(|slot| slot.as_deref().is_some_and(matches)) {
            self.0[..=i].rotate_right(1);
        } else {
            let prepared = prepare_batch(patterns, masked)?;
            self.0.rotate_right(1);
            self.0[0] = Some(prepared);
            if self.0[2].is_some()
                && self.0.iter().flatten().map(|p| p.retained_bytes()).sum::<usize>() > 2 << 20
            {
                self.0[2] = None;
            }
        }
        let trie = self.0[0].as_deref().unwrap();
        if trie.filter_pairs {
            trie.search_rows::<true>(rows)
        } else {
            trie.search_rows::<false>(rows)
        }
    }
}

impl PreparedBatch {
    fn search_rows<const FILTER: bool>(
        &self,
        rows: &[std::borrow::Cow<'_, str>],
    ) -> Result<Vec<f64>, String> {
        let count = self.patterns.len();
        let Self { nodes, widths, .. } = self;
        let scan = |batch: &[std::borrow::Cow<'_, str>]| -> Result<Vec<f64>, String> {
            let mut out = vec![-1.; batch.len() * count];
            for (row, offsets) in batch.iter().zip(out.chunks_exact_mut(count)) {
                let row = octets(row)?;
                let mut pending = 0u64;
                for (id, slot) in offsets.iter_mut().enumerate() {
                    if widths[id] > row.len() / 2 {
                        continue;
                    }
                    if nodes[0].hits & (1 << id) != 0 {
                        *slot = 0.;
                    } else {
                        pending |= 1 << id;
                    }
                }
                let mut previous = 0;
                let mut last_symbol = 0;
                let mut state = 0;
                for (pos, byte) in hex_octets(row).enumerate() {
                    if pending == 0 {
                        break;
                    }
                    let symbol = if self.masked {
                        let delta = byte ^ previous;
                        previous = byte;
                        if pos == 0 {
                            continue;
                        }
                        delta
                    } else {
                        byte
                    };
                    state = if FILTER {
                        self.step(state, last_symbol, symbol)
                    } else {
                        advance(nodes, &self.root, state, symbol)
                    };
                    last_symbol = symbol;
                    let mut hits = nodes[state].hits & pending;
                    pending ^= hits;
                    while hits != 0 {
                        let id = hits.trailing_zeros() as usize;
                        offsets[id] = (pos + 1 - widths[id]) as f64;
                        hits &= hits - 1;
                    }
                }
            }
            Ok(out)
        };
        scan_rows(rows, nodes.len() > 1, scan)
    }
}

fn scan_rows<'a>(
    rows: &[std::borrow::Cow<'a, str>],
    parallel: bool,
    scan: impl Fn(&[std::borrow::Cow<'a, str>]) -> Result<Vec<f64>, String> + Sync,
) -> Result<Vec<f64>, String> {
    let cost = |s: &std::borrow::Cow<'_, str>| s.len() / 2;
    let total = rows
        .iter()
        .map(cost)
        .try_fold(0usize, usize::checked_add)
        .ok_or("row size overflow")?;
    if cfg!(target_arch = "wasm32") || rows.len() < 3 || total < 16 * PROBE_STARTS || !parallel {
        return scan(rows);
    }
    let mut bytes = 0;
    let mut split = 0;
    while bytes < PROBE_STARTS {
        bytes += cost(&rows[split]);
        split += 1;
    }
    let began = Instant::now();
    let mut results = scan(&rows[..split])?;
    let sample = began.elapsed().as_nanos() * PROBE_STARTS as u128 / bytes as u128;
    let rest = &rows[split..];
    // Near-immediate hits only pay for hex validation. Dispatching that
    // bandwidth-bound workload regresses small and medium batches.
    if results.iter().all(|&offset| (0.0..64.0).contains(&offset)) {
        results.extend(scan(rest)?);
        return Ok(results);
    }
    let remaining = total - bytes;
    // A single dominant value cannot be split at a row boundary.
    let largest = rest.iter().map(cost).max().unwrap_or(0).max(1);
    let limit = remaining / largest;
    let tail = with_search_width(remaining, 0, sample, limit, |width| {
        if width == 1 {
            return scan(rest);
        }
        let mut cuts = vec![0];
        let mut consumed = 0;
        for (i, row) in rest.iter().enumerate() {
            consumed += cost(row);
            if cuts.len() < width && consumed >= (remaining / width) * cuts.len() {
                cuts.push(i + 1);
            }
        }
        cuts.push(rest.len());
        std::thread::scope(|scope| {
            let mut jobs = Vec::new();
            let mut end = rest.len();
            for pair in cuts.windows(2).rev().take(width - 1) {
                let slice = &rest[pair[0]..pair[1]];
                let scan = &scan;
                let Ok(job) = std::thread::Builder::new().spawn_scoped(scope, move || scan(slice))
                else {
                    break;
                };
                jobs.push(job);
                end = pair[0];
            }
            let mut out = scan(&rest[..end])?;
            for job in jobs.into_iter().rev() {
                out.extend(job.join().unwrap()?);
            }
            Ok(out)
        })
    })?;
    results.extend(tail);
    Ok(results)
}

pub(crate) fn slice_valid_hex(s: &str, offset: &str, count: &str) -> Reply {
    let first = offset.parse::<usize>().ok().filter(|&n| n <= s.len() / 2)
        .ok_or("slice out of bounds")? * 2;
    let end = first + size(count)? * 2;
    s.get(first..end)
        .map(str::to_ascii_lowercase)
        .ok_or_else(|| "slice out of bounds".into())
}

pub(crate) use crate::pix::crc32;

fn binary(word: &str, a: &[&str]) -> Reply {
    match word {
        "byte_read" => return read_bytes(a[0], a[1], a[2]),
        "byte_batch" => return batch_bytes(a[0], a[1], a[2], a[3]),
        "byte_patch" => return patch_bytes(a[0], a[1], a[2], a[3], a[4]),
        "byte_append" => return append_bytes(a[0], a[1], a[2]),
        "byte_publish" => return publish_bytes(a[0], a[1], a[2]),
        "byte_le" => {
            let v = a[0]
                .parse::<u32>()
                .map_err(|_| "invalid unsigned integer")?;
            let n = size(a[1])?;
            if !(1..=4).contains(&n) || u64::from(v) >= (1u64 << (8 * n)) {
                return Err("integer does not fit".into());
            }
            return Ok(hex(&v.to_le_bytes()[..n]));
        }
        _ => {}
    }
    // These consumers scan or return a bounded slice of an existing value.
    let s = match word {
        "byte_len" | "byte_crc" | "byte_crc_extend" | "byte_slice" if valid_hex(a[0]) => a[0],
        _ => octets(a[0])?,
    };
    match word {
        "byte_archive" => crate::archive::read(&decode_hex(s), None),
        "byte_member" => crate::archive::read(&decode_hex(s), Some(a[1])),
        "byte_inflate" => crate::inflate::raw(&decode_hex(s), BYTE_LIMIT).map(|v| hex(&v)),
        "byte_gunzip" => crate::inflate::gzip(&decode_hex(s)).map(|v| hex(&v)),
        "byte_deflate" => {
            let out = crate::pix::deflate(&decode_hex(s), Vec::new());
            if out.len() > BYTE_LIMIT {
                return Err("compressed output too large".into());
            }
            Ok(hex(&out))
        }
        "byte_hist" => {
            let mut counts = [0u32; 256];
            for byte in hex_octets(s) {
                counts[byte as usize] += 1;
            }
            Ok(counts
                .iter()
                .enumerate()
                .filter(|(_, count)| **count != 0)
                .map(|(byte, count)| format!("{byte} {count}"))
                .collect::<Vec<_>>()
                .join(" "))
        }
        "byte_len" => Ok((s.len() / 2).to_string()),
        "byte_square" | "byte_power" => {
            let width = if word == "byte_square" {
                2
            } else {
                size(a[1])?
            };
            if !(1..=8).contains(&width) {
                return Err("invalid byte power".into());
            }
            let len = s.len() / 2 * width;
            if len > BYTE_LIMIT {
                return Err(if width == 2 {
                    "square output too large"
                } else {
                    "power output too large"
                }
                .into());
            }
            let mut out = Vec::with_capacity(len);
            for b in hex_octets(s) {
                out.extend_from_slice(&u64::from(b).pow(width as u32).to_le_bytes()[..width]);
            }
            Ok(hex(&out))
        }
        "byte_view" => {
            let mode = size(a[1])?;
            if mode > 511 {
                return Err("invalid byte transform".into());
            }
            let mut buf = decode_hex(s);
            if mode >= 256 {
                buf.reverse();
            }
            for byte in &mut buf {
                *byte ^= mode as u8;
            }
            Ok(hex(&buf))
        }
        "byte_find" | "byte_xfind" => {
            // Search decoded bytes so an odd nibble cannot match. Keep the
            // failure links proportional to the needle even on repeated data.
            let pattern = octets(a[1])?;
            if pattern.is_empty() {
                return Ok("0".into());
            }
            if pattern.len() > s.len() {
                return Ok("-1".into());
            }
            let masked = word == "byte_xfind";
            if masked && pattern.len() == 2 {
                return Ok("0".into());
            }
            if !masked && pattern.len() == s.len() {
                return Ok(if s.eq_ignore_ascii_case(pattern) {
                    "0"
                } else {
                    "-1"
                }
                .into());
            }
            Ok(
                search_bytes(decode_hex(pattern), masked, s.len() / 2, |i, j| {
                    hex_octets(&s[2 * i..2 * j])
                })
                .to_string(),
            )
        }
        "byte_slice" => slice_valid_hex(s, a[1], a[2]),
        "byte_pad" => {
            let n = size(a[1])? * 2;
            if n < s.len() {
                return Err("padding would truncate".into());
            }
            Ok(s.to_ascii_lowercase() + &"0".repeat(n - s.len()))
        }
        "byte_uint" => {
            if s.is_empty() || s.len() > 8 {
                return Err("expected one to four bytes".into());
            }
            let mut buf = [0; 4];
            for (slot, byte) in buf.iter_mut().zip(hex_octets(s)) {
                *slot = byte;
            }
            Ok(u32::from_le_bytes(buf).to_string())
        }
        "byte_crc_extend" => {
            let seed = a[1].parse::<u32>().map_err(|_| "invalid CRC-32")?;
            Ok(crate::pix::extend_crc32(seed, hex_octets(s)).to_string())
        }
        "byte_crc" => {
            Ok(crc32(hex_octets(s)).to_string())
        }
        "byte_cmp" | "byte_common" => {
            // Equal-width hex pairs sort in unsigned byte order after
            // case folding. Avoid allocating two decoded buffers per probe.
            let digits = |b: u8| b.to_ascii_lowercase();
            let x = s.bytes().map(digits);
            let other = octets(a[1])?;
            if word == "byte_common" && (s.starts_with(other) || other.starts_with(s)) {
                return Ok((s.len().min(other.len()) / 2).to_string());
            }
            let y = other.bytes().map(digits);
            if word == "byte_cmp" {
                Ok((x.cmp(y) as i8).to_string())
            } else {
                Ok((x.zip(y).take_while(|(a, b)| a == b).count() / 2).to_string())
            }
        }
        _ => Err("unknown byte operation".into()),
    }
}

const MAX_FRAME: usize = 1 << 20;

fn timeout(ms: &str) -> Result<Duration, String> {
    ms.parse::<u32>()
        .ok()
        .filter(|&n| n > 0)
        .map(|n| Duration::from_millis(n.into()))
        .ok_or_else(|| "expected positive timeout in ms".into())
}

fn remaining(end: Instant) -> Result<Duration, String> {
    end.checked_duration_since(Instant::now())
        .filter(|d| !d.is_zero())
        .ok_or_else(|| "timeout".into())
}

fn net_error(err: std::io::Error) -> String {
    match err.kind() {
        ErrorKind::TimedOut | ErrorKind::WouldBlock => "timeout".into(),
        _ => io(err),
    }
}

// A single absolute deadline covers the length prefix and the payload, even
// if the sender keeps making partial progress.
fn receive(s: &mut TcpStream, end: Instant, mut buf: &mut [u8]) -> Result<(), String> {
    while !buf.is_empty() {
        s.set_read_timeout(Some(remaining(end)?)).map_err(io)?;
        match s.read(buf) {
            Ok(0) => return Err("eof".into()),
            Ok(n) => buf = &mut buf[n..],
            Err(e) if e.kind() == ErrorKind::Interrupted => continue,
            Err(e) => return Err(net_error(e)),
        }
    }
    Ok(())
}

fn read_frame(s: &mut TcpStream, end: Instant, limit: usize) -> Reply {
    let mut size = [0; 4];
    receive(s, end, &mut size)?;
    let len = u32::from_be_bytes(size) as usize;
    if len > limit {
        return Err("frame too large".into());
    }
    let mut body = vec![0; len];
    receive(s, end, &mut body)?;
    String::from_utf8(body).map_err(|_| "invalid UTF-8".into())
}

fn write_frame(s: &mut TcpStream, end: Instant, text: &str) -> Reply {
    let mut frame = Vec::with_capacity(4 + text.len());
    frame.extend_from_slice(&(text.len() as u32).to_be_bytes());
    frame.extend_from_slice(text.as_bytes());
    let mut rest = &frame[..];
    while !rest.is_empty() {
        s.set_write_timeout(Some(remaining(end)?)).map_err(io)?;
        match s.write(rest) {
            Ok(0) => return Err("closed".into()),
            Ok(n) => rest = &rest[n..],
            Err(e) if e.kind() == ErrorKind::Interrupted => continue,
            Err(e) => return Err(net_error(e)),
        }
    }
    Ok(text.len().to_string())
}

enum Endpoint {
    Listener(TcpListener),
    Stream(TcpStream),
}

impl Data {
    fn framed(&mut self, word: &str, a: &[&str]) -> Reply {
        match word {
            "tcp_close" => self
                .tcp
                .remove(a[0])
                .map(|_| String::new())
                .ok_or_else(|| "unknown endpoint".into()),
            "tcp_send" | "tcp_recv" => {
                let end = Instant::now() + timeout(a[2])?;
                let Some(Endpoint::Stream(s)) = self.tcp.get_mut(a[0]) else {
                    return Err("unknown stream".into());
                };
                let result = if word == "tcp_send" {
                    if a[1].len() > MAX_FRAME {
                        return Err("frame too large".into());
                    }
                    write_frame(s, end, a[1])
                } else {
                    let limit = a[1]
                        .parse::<usize>()
                        .ok()
                        .filter(|&n| n <= MAX_FRAME)
                        .ok_or("expected frame limit from 0 to 1048576")?;
                    read_frame(s, end, limit)
                };
                // A partial transfer cannot be retried at a known frame boundary.
                if result.is_err() {
                    self.tcp.remove(a[0]);
                }
                result
            }
            _ => {
                if self.tcp.contains_key(a[1]) {
                    return Err("endpoint already open".into());
                }
                if word == "tcp_listen" {
                    let addr = a[0].parse::<SocketAddr>().map_err(|_| "expected IP:port")?;
                    let listener = TcpListener::bind(addr).map_err(io)?;
                    listener.set_nonblocking(true).map_err(io)?;
                    let local = listener.local_addr().map_err(io)?;
                    self.tcp.insert(a[1].into(), Endpoint::Listener(listener));
                    return Ok(local.to_string());
                }
                let wait = timeout(a[2])?;
                let stream = if word == "tcp_connect" {
                    let addr = a[0].parse::<SocketAddr>().map_err(|_| "expected IP:port")?;
                    TcpStream::connect_timeout(&addr, wait).map_err(net_error)?
                } else {
                    let Some(Endpoint::Listener(l)) = self.tcp.get(a[0]) else {
                        return Err("unknown listener".into());
                    };
                    let end = Instant::now() + wait;
                    loop {
                        remaining(end)?;
                        match l.accept() {
                            Ok((s, _)) => break s,
                            Err(e) if e.kind() == ErrorKind::WouldBlock => {
                                std::thread::sleep(remaining(end)?.min(Duration::from_millis(1)));
                            }
                            Err(e) if e.kind() == ErrorKind::Interrupted => continue,
                            Err(e) => return Err(io(e)),
                        }
                    }
                };
                stream.set_nonblocking(false).map_err(io)?;
                stream.set_nodelay(true).map_err(io)?;
                let peer = stream.peer_addr().map_err(io)?;
                self.tcp.insert(a[1].into(), Endpoint::Stream(stream));
                Ok(peer.to_string())
            }
        }
    }
}

impl Data {
    pub fn call(&mut self, word: &str, a: &[&str]) -> Reply {
        match word {
            "byte_find" | "byte_xfind" => {
                match self.search.find(a[0], a[1], word == "byte_xfind")? {
                    Some(pos) => Ok(pos.to_string()),
                    None => binary(word, a),
                }
            }
            "fs_archive" | "fs_member" | "fs_gunzip" => crate::archive::file(word, a),
            "fs_names" => crate::paths::names(a[0]),
            w if w.starts_with("byte_") => binary(w, a),
            "to_hex" => Ok(hex(a[0].as_bytes())),
            "from_hex" => String::from_utf8(bytes(a[0])?).map_err(|_| "invalid UTF-8".into()),
            "tcp_listen" | "tcp_connect" | "tcp_accept" | "tcp_send" | "tcp_recv" | "tcp_close" => {
                self.framed(word, a)
            }
            "udp_bind" => {
                if self.sockets.contains_key(a[1]) {
                    return Err("socket already open".into());
                }
                let s = UdpSocket::bind(a[0]).map_err(io)?;
                let addr = s.local_addr().map_err(io)?.to_string();
                self.sockets.insert(a[1].to_owned(), s);
                Ok(addr)
            }
            "udp_close" => self
                .sockets
                .remove(a[0])
                .map(|_| String::new())
                .ok_or_else(|| "unknown socket".into()),
            "udp_send" | "udp_recv" => {
                let socket = self.sockets.get(a[0]).ok_or("unknown socket")?;
                if word == "udp_send" {
                    let data = bytes(a[2])?;
                    return socket
                        .send_to(&data, a[1])
                        .map(|n| n.to_string())
                        .map_err(io);
                }
                socket.set_read_timeout(Some(timeout(a[1])?)).map_err(io)?;
                // Read one whole datagram, including zero-length messages.
                let mut buf = vec![0; 65535];
                let (n, peer) = socket.recv_from(&mut buf).map_err(|e| match e.kind() {
                    std::io::ErrorKind::WouldBlock | std::io::ErrorKind::TimedOut => {
                        "timeout".to_string()
                    }
                    _ => io(e),
                })?;
                Ok(J::obj()
                    .with("peer", peer.to_string().into())
                    .with("len", n.into())
                    .with("hex", hex(&buf[..n]).into())
                    .dump())
            }
            "db_open" => {
                if self.stores.contains_key(a[1]) {
                    return Err("store already open".into());
                }
                let db = Store::open(a[0])?;
                self.stores.insert(a[1].into(), db);
                Ok(String::new())
            }
            "db_close" => self
                .stores
                .remove(a[0])
                .map(|_| String::new())
                .ok_or_else(|| "unknown store".into()),
            w if w.starts_with("db_") => self
                .stores
                .get_mut(a[0])
                .ok_or("unknown store")?
                .call(w, &a[1..]),
            _ => json(word, a),
        }
    }
}

fn pointer(p: &str) -> Result<Vec<String>, String> {
    if p.is_empty() {
        return Ok(Vec::new());
    }
    p.strip_prefix('/')
        .ok_or("invalid pointer")?
        .split('/')
        .map(|token| {
            let mut s = String::new();
            let mut chars = token.chars();
            while let Some(c) = chars.next() {
                s.push(if c == '~' {
                    match chars.next() {
                        Some('0') => '~',
                        Some('1') => '/',
                        _ => return Err("invalid pointer".into()),
                    }
                } else {
                    c
                });
            }
            Ok(s)
        })
        .collect()
}

fn index(key: &str) -> Result<usize, String> {
    if key.is_empty()
        || !key.bytes().all(|x| x.is_ascii_digit())
        || (key.starts_with('0') && key.len() > 1)
    {
        return Err("invalid index".into());
    }
    key.parse().map_err(|_| "missing".into())
}

fn at<'a>(mut j: &'a mut J, path: &[String]) -> Result<&'a mut J, String> {
    for k in path {
        j = match j {
            J::Arr(a) => a.get_mut(index(k)?),
            J::Obj(m) => m.iter_mut().find(|(key, _)| key == k).map(|(_, v)| v),
            _ => None,
        }
        .ok_or("missing")?;
    }
    Ok(j)
}

// Objects use the last value for a repeated key. Sort once for deterministic output.
fn normalize(j: &mut J) {
    match j {
        J::Obj(m) => {
            *m = std::mem::take(m)
                .into_iter()
                .collect::<BTreeMap<_, _>>()
                .into_iter()
                .collect();
            for (_, v) in m {
                normalize(v)
            }
        }
        J::Arr(a) => a.iter_mut().for_each(normalize),
        _ => {}
    }
}

fn parse(t: &str) -> Result<J, String> {
    let mut j = J::strict(t).map_err(|_| "invalid JSON")?;
    normalize(&mut j);
    Ok(j)
}

fn json(word: &str, a: &[&str]) -> Reply {
    if word == "json_quote" {
        return Ok(J::from(a[0]).dump());
    }
    let mut j = parse(a[0])?;
    let path = pointer(a[1])?;
    if word == "json_set" {
        let value = parse(a[2])?;
        if let Some((key, parent)) = path.split_last() {
            match at(&mut j, parent)? {
                J::Arr(v) if key == "-" => v.push(value),
                J::Arr(v) => *v.get_mut(index(key)?).ok_or("missing")? = value,
                obj @ J::Obj(_) => obj.set(key, value),
                _ => return Err("missing".into()),
            }
            normalize(&mut j);
            let text = j.dump();
            J::strict(&text).map_err(|_| "invalid JSON")?;
            return Ok(text);
        }
        return Ok(value.dump());
    }
    let v = at(&mut j, &path)?;
    match word {
        "json_get" => Ok(v.dump()),
        "json_text" => v
            .str()
            .map(str::to_owned)
            .ok_or_else(|| "expected string".into()),
        "json_keys" => match v {
            J::Obj(m) => Ok(J::Arr(m.iter().map(|(k, _)| J::from(k.clone())).collect()).dump()),
            _ => Err("expected object".into()),
        },
        "json_type" => Ok(match v {
            J::Str(_) => "string",
            J::Obj(_) => "object",
            J::Arr(_) => "array",
            J::Bool(_) => "boolean",
            J::Num(_) => "number",
            J::Null => "null",
        }
        .into()),
        _ => Err("unknown command".into()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn hex_blocks_match_reference_and_reject_invalid_digits() {
        let input: Vec<_> = (0..=255u8).cycle().take(16385).collect();
        let reference: String = input.iter().map(|b| format!("{b:02x}")).collect();
        assert_eq!(hex(&input), reference);
        assert_eq!(bytes(&reference.to_ascii_uppercase()).unwrap(), input);
        for b in 0..=127u8 {
            let mut block = vec![b'0'; 130];
            for i in [0, 127, 128, 129] {
                block[i] = b;
                assert_eq!(
                    valid_hex(std::str::from_utf8(&block).unwrap()),
                    b.is_ascii_hexdigit()
                );
                block[i] = b'0';
            }
        }
        assert!(!valid_hex("0"));
        assert!(!valid_hex("é"));
    }

    #[test]
    fn exact_guards_detect_same_length_edits_across_blocks() {
        let path = std::env::temp_dir().join(format!("s3-guard-{}", std::process::id()));
        let name = path.to_str().unwrap();
        let input = vec![0xab; 16385];
        let base = "aB".repeat(input.len());
        for i in [0, 8191, 8192, 16383, 16384] {
            let mut changed = input.clone();
            changed[i] ^= 1;
            std::fs::write(&path, &changed).unwrap();
            assert_eq!(append_bytes(name, &base, "00").unwrap_err(), "file changed");
            assert_eq!(
                publish_bytes(name, &base, "00").unwrap_err(),
                "file changed"
            );
            assert_eq!(std::fs::read(&path).unwrap(), changed);
        }
        std::fs::write(&path, input).unwrap();
        append_bytes(name, &base, "FF").unwrap();
        publish_bytes(name, &(base + "ff"), "42").unwrap();
        assert_eq!(std::fs::read(&path).unwrap(), [0x42]);
        std::fs::remove_file(path).unwrap();
    }

    #[test]
    fn search_dispatch_accounts_for_launch_cost_and_duplicate_work() {
        let n = 64 * PROBE_STARTS;
        assert_eq!(search_width(n, 3, 100, 10, 1), 1);
        assert_eq!(search_width(n, 3, 100, 10000, 8), 1);
        assert_eq!(search_width(n, n / 4, 100, 1, 8), 1);
        assert_eq!(search_width(n, 3, 100, 1, 32), 8);
        assert_eq!(search_width(n, 3, 100, 1, 3), 3);
        assert_eq!(
            adaptive_find(n, 3, |lo, hi| {
                assert_eq!((lo, hi), (0, PROBE_STARTS));
                7
            }),
            7
        );
    }

    #[test]
    fn partitions_preserve_first_match_across_boundaries() {
        let needle = [3, 8, 7, 9, 1, 6];
        for mask in [0, 0x92] {
            for pos in [0, 254, 255, 256, 511, 768, 1023] {
                let mut data = vec![0; 1024 + needle.len() - 1];
                for i in [1023, pos] {
                    data[i..i + needle.len()].copy_from_slice(&needle.map(|b| b ^ mask));
                }
                let find = |start, end| {
                    let slice = &data[start..end + needle.len() - 1];
                    let hit = search_bytes(needle.to_vec(), mask != 0, slice.len(), |i, j| {
                        slice[i..j].iter().copied()
                    });
                    if hit < 0 {
                        -1
                    } else {
                        hit + start as isize
                    }
                };
                assert_eq!(
                    parallel_find(1024, 4, needle.len() - 1, &find),
                    pos as isize
                );
            }
        }
    }

    #[test]
    fn large_hex_search_respects_probe_seam_and_invalid_tail() {
        let mut data = vec![0; 1 << 20];
        let p = PROBE_STARTS - 2;
        data[p..p + 4].copy_from_slice(&[1, 2, 3, 4]);
        let mut source = hex(&data);
        for (word, pattern) in [("byte_find", "01020304"), ("byte_xfind", "FEFDFCFB")] {
            assert_eq!(binary(word, &[&source, pattern]).unwrap(), p.to_string());
            assert_eq!(binary(word, &[&source, "ff1234"]).unwrap(), "-1");
        }
        source.push_str("0x");
        assert!(binary("byte_find", &[&source, "01020304"]).is_err());
    }

    #[test]
    #[ignore = "run optimized with --nocapture for local timing"]
    fn time_large_search() {
        for word in ["byte_find", "byte_xfind"] {
            for kib in [64, 256, 1024, 4096] {
                let s = "00".repeat(kib * 1024);
                let mut samples = Vec::new();
                for i in 0..14 {
                    let start = Instant::now();
                    assert_eq!(binary(word, &[&s, "01020304"]).unwrap(), "-1");
                    if i > 0 {
                        samples.push(start.elapsed().as_micros());
                    }
                }
                samples.sort_unstable();
                println!("{word} {kib} KiB median {} us", samples[6]);
            }
        }
    }

    #[test]
    #[ignore = "run optimized with --nocapture for local timing"]
    fn time_batch_search() {
        let rows = vec![std::borrow::Cow::Owned("00".repeat(16384)); 256];
        let patterns: Vec<_> = (1..=8).map(|i| format!("1234{i:02x}").into()).collect();
        for masked in [false, true] {
            let mut times = Vec::new();
            for _ in 0..13 {
                let start = Instant::now();
                let hits = find_many_rows(&rows, &patterns, masked).unwrap();
                times.push(start.elapsed().as_micros());
                assert_eq!(hits, vec![-1.; 256 * 8]);
            }
            times.sort_unstable();
            println!(
                "8 patterns, 256 x 16 KiB, masked={masked}, median {} us",
                times[6]
            );
        }
    }

    // Separate probes, not a decomposition of wall time. The real search
    // interleaves decoding with traversal and may finish before the suffix.
    #[test]
    #[ignore = "run optimized with --nocapture for local timing"]
    fn time_batch_components() {
        use std::hint::black_box;
        let mut seed = 731u32;
        let data: Vec<u8> = (0..1 << 20).map(|_| {
            seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
            (seed >> 24) as u8
        }).collect();
        let text = hex(&data);
        let rows = [std::borrow::Cow::Borrowed(text.as_str())];
        let checksum: u64 = data.iter().map(|&v| u64::from(v)).sum();
        for early in [false, true] {
            let stride = if early { 32 } else { data.len() / 64 };
            let patterns: Vec<_> = (0..64).map(|id| {
                let at = stride * id;
                std::borrow::Cow::Owned(hex(&data[at..at + 32]))
            }).collect();
            let expected: Vec<_> = (0..64).map(|id| (id * stride) as f64).collect();
            let mut cache = BatchCache::default();
            let trie = prepare_batch(&patterns, false).unwrap();
            // Profile outside timed sections up to the final match. A
            // root retry after failure counts as a second edge probe.
            let (mut state, mut seen) = (0, 0u64);
            let (mut misses, mut retries, mut direct, mut visited) = (0, 0, 0, 0);
            for &byte in &data {
                visited += 1;
                let mut probe = state;
                while probe != 0 && child_for(&trie.nodes, probe, byte).is_none() {
                    retries += 1;
                    probe = trie.nodes[probe].fail as usize;
                }
                if probe != 0 { direct += 1; }
                state = advance(&trie.nodes, &trie.root, state, byte);
                if state == 0 { misses += 1; }
                seen |= trie.nodes[state].hits;
                if seen == u64::MAX { break; }
            }
            println!("early={early} bytes={visited} root_misses={misses} failures={retries} nonroot_edges={direct}");
            let mut times = [vec![], vec![], vec![], vec![]];
            for round in 0..16 {
                for offset in 0..4 {
                    let test = (round + offset) % 4;
                    let start = Instant::now();
                    match test {
                        0 => { black_box(octets(black_box(&text)).unwrap()); }
                        1 => {
                            let total: u64 = hex_octets(black_box(&text)).map(u64::from).sum();
                            assert_eq!(total, checksum);
                        }
                        2 => {
                            let mut state = 0;
                            let mut seen = 0u64;
                            let mut previous = 0;
                            for &byte in black_box(&data) {
                                state = trie.step(state, previous, byte);
                                previous = byte;
                                seen |= trie.nodes[state].hits;
                                if seen == u64::MAX { break; }
                            }
                            assert_eq!(seen, u64::MAX);
                        }
                        _ => assert_eq!(cache.search(&rows, &patterns, false).unwrap(), expected),
                    }
                    if round != 0 { times[test].push(start.elapsed()); }
                }
            }
            for (label, mut samples) in ["validate", "decode + sum", "decoded walk", "cached query"]
                .iter().zip(times)
            {
                samples.sort_unstable();
                println!("early={early} {label} {:.4} ms", samples[7].as_secs_f64() * 1000.);
            }
        }
    }

    #[test]
    fn batch_cache_tracks_patterns_and_reads_current_rows() {
        let mut cache = BatchCache::default();
        let mut patterns = ["0102".into(), "00".into(), "0102".into()];
        let mut rows = ["000102".into()];
        assert_eq!(cache.search(&rows, &patterns, false).unwrap(), [1., 0., 1.]);
        let nodes = cache.0[0].as_ref().unwrap().nodes.as_ptr();
        rows[0] = "fefd".into();
        assert_eq!(cache.search(&rows, &patterns, false).unwrap(), [-1.; 3]);
        assert_eq!(cache.0[0].as_ref().unwrap().nodes.as_ptr(), nodes);
        assert_eq!(cache.search(&rows, &patterns, true).unwrap(), [0.; 3]);
        let masked = cache.0[0].as_ref().unwrap().nodes.as_ptr();
        assert!(cache.search(&rows, &["bad".into()], false).is_err());
        assert_eq!(cache.search(&rows, &patterns, false).unwrap(), [-1.; 3]);
        assert_eq!(cache.0[0].as_ref().unwrap().nodes.as_ptr(), nodes);
        assert_eq!(cache.0[1].as_ref().unwrap().nodes.as_ptr(), masked);
        patterns.swap(0, 1);
        rows[0] = "000102".into();
        assert_eq!(cache.search(&rows, &patterns, true).unwrap(), [0., 1., 1.]);
        assert_eq!(cache.0[1].as_ref().unwrap().nodes.as_ptr(), nodes);
        patterns[1] = "bad".into();
        assert!(cache.search(&rows, &patterns, true).is_err());
        patterns[1] = "0001".into();
        assert_eq!(cache.search(&rows, &patterns, true).unwrap(), [0., 0., 1.]);
        rows[0] = "zz".into();
        assert!(cache.search(&rows, &patterns, true).is_err());
    }

    #[test]
    #[ignore = "run optimized with --nocapture for local timing"]
    fn time_repeated_batch() {
        let patterns: Vec<std::borrow::Cow<'_, str>> = (1..=64)
            .map(|i| format!("{i:02x}ab").repeat(16).into()).collect();
        let mut reversed = patterns.clone();
        reversed.reverse();
        for masked in [false, true] {
            for dense in [false, true] {
                let mut rows = vec!["00".repeat(16).into(); 64];
                rows[0] = "00".repeat(4096).into();
                if dense {
                    rows = vec![patterns.join("").into(); 8];
                }
                let mut rotated = patterns.clone();
                rotated.rotate_left(17);
                let sets = [&patterns, &reversed, &rotated];
                let expected = sets.map(|set| {
                    let offsets = find_many_rows(&rows, set, masked).unwrap();
                    assert!(offsets.iter().all(|x| (*x >= 0.) == dense));
                    offsets
                });
                for mode in ["cold", "repeat", "alternate", "rotate3"] {
                    let mut cache = BatchCache::default();
                    let mut samples = Vec::new();
                    for i in 0..33 {
                        let j = match mode { "alternate" => i % 2, "rotate3" => i % 3, _ => 0 };
                        let start = Instant::now();
                        let hits = if mode == "cold" {
                            find_many_rows(&rows, sets[j], masked)
                        } else {
                            cache.search(&rows, sets[j], masked)
                        }.unwrap();
                        if i >= 2 {
                            samples.push(start.elapsed().as_nanos());
                        }
                        assert_eq!(hits, expected[j]);
                    }
                    samples.sort_unstable();
                    println!("masked={masked} dense={dense} {mode} median {} ns", samples[15]);
                }
            }
        }
    }

    #[test]
    #[ignore = "measure failure links and retained heap with --release --nocapture"]
    fn time_batch_links() {
        for suffix in [false, true] {
            let mut seed = 71u32;
            let patterns: Vec<_> = (0..64).map(|_| {
                let mut word = [0u8; 256];
                for b in &mut word {
                    seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
                    *b = (seed >> 24) as u8;
                }
                if suffix { word[16..].fill(97); }
                hex(&word).into()
            }).collect();
            let mut batch = prepare_batch(&patterns, false).unwrap();
            let heap = batch.retained_bytes();
            let mut samples = Vec::new();
            for _ in 0..31 {
                for node in &mut batch.nodes { node.fail = 0; }
                let start = Instant::now();
                let root = link_batch(&mut batch.nodes);
                samples.push(start.elapsed().as_nanos());
                assert_eq!(root, batch.root);
            }
            samples.sort_unstable();
            println!("suffix={suffix} nodes={} retained={heap} bytes links={} ns",
                batch.nodes.len(), samples[15]);
        }
    }

    #[test]
    #[ignore = "measure rotating XOR working sets with --release --nocapture"]
    fn time_batch_mixed_rotation() {
        for large in [500, 520, 1024] {
            let mut seed = 71u32;
            let sets = [128, 256, large].map(|width| {
                (0..64).map(|_| {
                    let mut word = vec![0; width];
                    for b in &mut word {
                        seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
                        *b = (seed >> 24) as u8;
                    }
                    std::borrow::Cow::Owned(hex(&word))
                }).collect::<Vec<_>>()
            });
            let sizes = sets.each_ref().map(|s| prepare_batch(s, true).unwrap().retained_bytes());
            let rows = sets.each_ref().map(|s| {
                let data = decode_hex(&s.join(""));
                vec![std::borrow::Cow::Owned(hex(&data.iter().map(|b| b ^ 42).collect::<Vec<_>>()))]
            });
            let mut cache = BatchCache::default();
            let mut times = vec![];
            for i in 0..36 {
                let j = i % 3;
                let start = Instant::now();
                let hits = cache.search(&rows[j], &sets[j], true).unwrap();
                if i >= 3 { times.push(start.elapsed().as_nanos()); }
                let width = sets[j][0].len() / 2;
                for (id, hit) in hits.iter().enumerate() {
                    assert_eq!(*hit, (id * width) as f64);
                }
            }
            times.sort_unstable();
            let total = sizes.iter().sum::<usize>();
            assert_eq!(cache.0[2].is_some(), total <= 2 << 20);
            println!("mixed XOR width={large} bytes={total} slots={} median={} ns",
                cache.0.iter().flatten().count(), times[16]);
        }
    }

    #[test]
    fn batch_rotation_promotes_exact_keys_and_limits_large_sets() {
        let mut cache = BatchCache::default();
        for key in ["11", "22", "33", "11", "44"] {
            cache.search(&[], &[key.into()], false).unwrap();
        }
        let order = cache.0.iter().flatten().map(|p| p.patterns[0].as_str()).collect::<Vec<_>>();
        assert_eq!(order, ["44", "11", "33"]);
        for key in ["aa", "bb", "cc"] {
            cache.search(&[], &[key.repeat(65536).into()], false).unwrap();
        }
        assert!(cache.0[2].is_none());
        assert!(cache.0[1].as_ref().unwrap().patterns[0].starts_with("bb"));
    }

    fn all_pairs() -> Vec<u8> {
        // One occurrence of every adjacent pair, apart from cut points.
        let mut pairs = Vec::new();
        for a in 0..=255u8 {
            pairs.push(a);
            for b in (u16::from(a) + 1)..=255 {
                pairs.extend([a, b as u8]);
            }
        }
        pairs
    }

    #[test]
    fn dense_pairs_and_repeated_prefixes_match_independent_searches() {
        let pairs = all_pairs();
        let rows = ["00000000000102ff".into(), hex(&pairs).into()];
        for keys in [
            vec![hex(&pairs[..32768]).into(), "0102".into(), "02".into(), "0102".into()],
            vec!["000001".into(), "000002".into(), "000003".into(), "0000".into()],
        ] {
            let trie = prepare_batch(&keys, false).unwrap();
            assert_eq!(trie.filter_pairs, keys[0].len() < 32768);
            let actual = find_many_rows(&rows, &keys, false).unwrap();
            for (id, key) in keys.iter().enumerate() {
                for (row, offset) in find_rows(&rows, key, false).unwrap().iter().enumerate() {
                    assert_eq!(actual[row * keys.len() + id], *offset);
                }
            }
            assert!(find_many_rows(&["0000010203zz".into()], &keys, false).is_err());
        }
    }

    // Compare complete queries on the same warm plan, including hex
    // validation, cache-key comparison and first-offset materialization.
    #[test]
    #[ignore = "measure with --release --nocapture"]
    fn time_skewed_batches() {
        use std::borrow::Cow;
        fn encode(symbols: &[u8], masked: bool) -> Cow<'static, str> {
            if !masked {
                return hex(symbols).into();
            }
            // Make the XOR differences exactly the unmasked test stream.
            let mut input = vec![0u8];
            for symbol in symbols {
                input.push(input.last().unwrap() ^ symbol);
            }
            hex(&input).into()
        }
        let pairs = all_pairs();
        let mut seed = 731u32;
        for bias in [Some(0u8), Some(224), None] {
            let data: Vec<u8> = (0..8 * 32768).map(|i| {
                seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
                let byte = (seed >> 24) as u8;
                match bias {
                    Some(base) if i % 5 != 0 => base + (byte & 7),
                    _ => byte,
                }
            }).collect();
            for masked in [false, true] {
                let rows: Vec<_> = data.chunks_exact(32768).map(|r| encode(r, masked)).collect();
                for width in [32, 128, 192, 200, 224, 240, 272] {
                    let mut keys: Vec<_> = pairs.chunks_exact(width).take(64)
                        .map(|p| encode(p, masked)).collect();
                    keys[0] = encode(&data[137..137 + width], masked);
                    let mut cache = BatchCache::default();
                    let expected = cache.search(&rows, &keys, masked).unwrap();
                    assert_eq!(expected[0], 137.0);
                    for (id, key) in keys.iter().enumerate() {
                        for (row, offset) in find_rows(&rows, key, masked).unwrap().iter().enumerate() {
                            assert_eq!(expected[row * keys.len() + id], *offset);
                        }
                    }
                    let plan = cache.0[0].as_ref().unwrap();
                    let count: u32 = plan.adjacent.iter().map(|bits| bits.count_ones()).sum();
                    assert_eq!(plan.filter_pairs, count < 12288);
                    let mut times = [vec![], vec![]];
                    for trial in 0..9 {
                        for i in [trial % 2, 1 - trial % 2] {
                            cache.0[0].as_mut().unwrap().filter_pairs = i == 1;
                            let start = Instant::now();
                            let result = cache.search(&rows, &keys, masked).unwrap();
                            times[i].push(start.elapsed());
                            assert_eq!(result, expected);
                        }
                    }
                    let [direct, filter] = times.map(|mut samples| {
                        samples.sort();
                        samples[4].as_secs_f64() * 1000.0
                    });
                    eprintln!("bias={bias:?} masked={masked} pairs={count} direct={direct:.3} ms filter={filter:.3} ms");
                }
            }
        }
    }

    // Compare both dispatch paths over identical decoded symbols. The
    // checksum includes intermediate states to expose suffix mistakes.
    #[test]
    #[ignore = "measure with --release --nocapture"]
    fn time_pair_filter() {
        use std::hint::black_box;
        fn walk<const FILTER: bool>(trie: &PreparedBatch, data: &[u8], width: usize) -> u64 {
            let mut total = 0u64;
            for row in data.chunks(width) {
                let (mut state, mut previous) = (0, 0);
                for &symbol in row {
                    state = if FILTER {
                        trie.step(state, previous, symbol)
                    } else {
                        advance(&trie.nodes, &trie.root, state, symbol)
                    };
                    previous = symbol;
                    total += state as u64;
                }
            }
            total
        }
        let pairs = all_pairs();
        let mut seed = 731u32;
        let data: Vec<_> = (0..1 << 20).map(|_| {
            seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
            (seed >> 24) as u8
        }).collect();
        let repeated = vec![0; 1 << 16];
        let shared: Vec<_> = (1..=64).map(|b| format!("{}{b:02x}", "00".repeat(31)).into()).collect();
        let sparse: Vec<_> = data[..2048].chunks(32).map(|p| hex(p).into()).collect();
        let quarter: Vec<_> = pairs[..16640].chunks(260).map(|p| hex(p).into()).collect();
        let dense: Vec<_> = pairs.chunks(1024).map(|p| hex(p).into()).collect();
        let half: Vec<_> = pairs[..32768].chunks(512).map(|p| hex(p).into()).collect();
        for (label, keys, input, width) in [
            ("sparse", &sparse, &data, data.len()),
            ("short", &sparse, &data, 32),
            ("quarter", &quarter, &data, data.len()),
            ("half", &half, &data, data.len()),
            ("dense", &dense, &data, data.len()),
            ("shared", &shared, &repeated, repeated.len()),
        ] {
            let trie = prepare_batch(keys, false).unwrap();
            let expected = walk::<false>(&trie, input, width);
            let mut times = [vec![], vec![]];
            for round in 0..10 {
                for i in [round % 2, 1 - round % 2] {
                    let start = Instant::now();
                    let result = if i == 1 {
                        walk::<true>(black_box(&trie), black_box(input), width)
                    } else {
                        walk::<false>(black_box(&trie), black_box(input), width)
                    };
                    let elapsed = start.elapsed().as_secs_f64() * 1000.;
                    assert_eq!(result, expected);
                    if round > 0 { times[i].push(elapsed); }
                }
            }
            for t in &mut times { t.sort_by(f64::total_cmp); }
            println!("{label} plain {:.3} ms filtered {:.3} ms", times[0][4], times[1][4]);
        }
    }

    #[test]
    fn adjacent_filter_preserves_every_suffix_retry() {
        let patterns = ["00010001".into(), "01000102".into(), "0102".into(),
                        "00".into(), "ff0001".into(), "0102".into()];
        for masked in [false, true] {
            let trie = prepare_batch(&patterns, masked).unwrap();
            // A nonempty state's incoming edge is the previous symbol.
            for (state, node) in trie.nodes.iter().enumerate() {
                for byte in 0..=255 {
                    assert_eq!(trie.step(state, node.byte, byte),
                               advance(&trie.nodes, &trie.root, state, byte));
                }
            }
            // Early hits must still validate the remainder of the row.
            let rows = ["0001000102ff0001zz".into()];
            assert!(find_many_rows(&rows, &patterns, masked).is_err());
        }
    }

    #[test]
    fn batch_last_edge_and_suffix_outputs() {
        let long = "ab".repeat(65536);
        assert_eq!(find_many_rows(&[long.as_str().into()], &[long.as_str().into()], false).unwrap(), [0.]);
        let pats = ["010203".into(), "0203".into(), "03".into(), "0203".into(), "04".into()];
        assert_eq!(find_many_rows(&["01020304".into()], &pats, false).unwrap(), [0., 1., 2., 1., 3.]);
    }

    #[test]
    fn batches_match_independent_searches() {
        let mut patterns: Vec<std::borrow::Cow<'_, str>> =
            ["", "00", "01", "0102", "0203", "010203", "0203", "ff00"]
                .into_iter()
                .map(Into::into)
                .collect();
        patterns.resize(64, "010203".into());
        let mut rows: Vec<std::borrow::Cow<'_, str>> = (0..72)
            .map(|i| format!("{}010203fefdfc", "00".repeat(i * 260)).into())
            .collect();
        rows.extend(["".into(), "01".into(), "0203".into(), "fefdfc".into()]);
        for masked in [true, false] {
            let actual = find_many_rows(&rows, &patterns, masked).unwrap();
            for (i, word) in patterns.iter().enumerate() {
                let expected = find_rows(&rows, word, masked).unwrap();
                assert!(actual
                    .chunks_exact(64)
                    .zip(expected)
                    .all(|(r, x)| r[i] == x));
            }
        }
        assert!(find_many_rows(&rows, &[], false).is_err());
        patterns.push("00".into());
        assert!(find_many_rows(&rows, &patterns, false).is_err());
        assert!(find_many_rows(&[], &["bad".into()], true).is_err());
        assert!(find_many_rows(&[], &["ff".repeat(65537).into()], true).is_err());
    }

    #[test]
    fn masked_rows_share_the_needle_but_reset_at_each_boundary() {
        let mut rows: Vec<std::borrow::Cow<'_, str>> = (0..64)
            .map(|i| format!("{}fefdfc{}", "00".repeat(i * 137), "00".repeat(16384)).into())
            .collect();
        let expected: Vec<_> = (0..64).map(|i| (i * 137) as f64).collect();
        assert_eq!(find_rows(&rows, "010203", true).unwrap(), expected);
        rows[63].to_mut().push_str("zz");
        assert!(find_rows(&rows, "010203", true).is_err());
        let small = ["".into(), "fe".into(), "fdfc".into(), "fefdfc".into()];
        for (pattern, offsets) in [
            ("", [0., 0., 0., 0.]),
            ("ab", [-1., 0., 0., 0.]),
            ("010203", [-1., -1., -1., 0.]),
            ("010204", [-1.; 4]),
        ] {
            assert_eq!(find_rows(&small, pattern, true).unwrap(), offsets);
        }
    }

    #[test]
    fn independent_rows_keep_order_and_validate_every_suffix() {
        let mut rows: Vec<std::borrow::Cow<'_, str>> = (0..64)
            .map(|i| format!("{}ff01{}", "00".repeat(i * 37), "00".repeat(16000)).into())
            .collect();
        let expected: Vec<_> = (0..64).map(|i| (i * 37) as f64).collect();
        assert_eq!(find_rows(&rows, "ff01", false).unwrap(), expected);
        assert_eq!(find_rows(&rows, "0100ff", false).unwrap(), vec![-1.; 64]);
        rows[63].to_mut().push_str("xy");
        assert!(find_rows(&rows, "ff01", false).is_err());
    }

    #[test]
    #[ignore = "run optimized with --nocapture for local timing"]
    fn time_row_search() {
        let data = "00".repeat(16384);
        let rows = vec![std::borrow::Cow::Owned(data); 256];
        for (pattern, masked) in [
            ("0000", false),
            ("00ff", false),
            ("0000", true),
            ("00ff", true),
        ] {
            let mut samples = Vec::new();
            for i in 0..14 {
                let start = Instant::now();
                let hits = find_rows(&rows, pattern, masked).unwrap();
                let us = start.elapsed().as_micros();
                assert_eq!(hits, vec![if pattern == "0000" { 0. } else { -1. }; 256]);
                if i == 0 {
                    println!("first {us} us");
                } else {
                    samples.push(us);
                }
            }
            samples.sort_unstable();
            println!(
                "256 x 16 KiB {pattern} masked={masked} median {} us",
                samples[6]
            );
        }
    }

    #[test]
    fn sampled_windows_match_linear_search_after_growth_and_eviction() {
        let mut d = Data::default();
        let mut seed = 9003u32;
        let mut input: Vec<u8> = (0..10000)
            .map(|_| {
                seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
                (seed >> 24) as u8
            })
            .collect();
        for n in [4097, 4119, 8192, 10000] {
            let s = hex(&input[..n]);
            for skip in 0..16 {
                for (word, mask) in [("byte_xfind", 0x67), ("byte_find", 0)] {
                    let pos = n - 23 - skip;
                    let key = hex(&input[pos..pos + 23]
                        .iter()
                        .map(|b| b ^ mask)
                        .collect::<Vec<_>>());
                    assert_eq!(d.call(word, &[&s, &key]), binary(word, &[&s, &key]));
                }
            }
        }
        assert_eq!(d.search.recent.len(), 1);
        let source = hex(&input);
        let key = hex(&input[9011..9123]);
        assert!(d
            .call("byte_find", &[&format!("{source}xz"), &key])
            .is_err());
        input.copy_within(9011..9123, 23);
        assert_eq!(d.call("byte_find", &[&hex(&input), &key]).unwrap(), "23");
        let s = format!("{}ff", "00".repeat(10000));
        let k = format!("{}55", "aa".repeat(63));
        assert_eq!(d.call("byte_xfind", &[&s, &k]).unwrap(), "9937");
        for fill in 0..5 {
            let s = hex(&vec![fill; 12000]);
            let k = hex(&[fill; 64]);
            assert_eq!(d.call("byte_find", &[&s, &k]).unwrap(), "0");
            assert!(d.search.recent.len() <= 3);
        }
        assert_eq!(d.call("byte_find", &[&source, &key]).unwrap(), "9011");
    }

    fn pair() -> (TcpStream, TcpStream) {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let sender = TcpStream::connect(listener.local_addr().unwrap()).unwrap();
        (sender, listener.accept().unwrap().0)
    }

    #[test]
    fn framed_errors_and_reuse() {
        let mut data = Data::default();
        let addr = data.call("tcp_listen", &["127.0.0.1:0", "srv"]).unwrap();
        assert_eq!(
            data.call("tcp_accept", &["srv", "rx", "5"]).unwrap_err(),
            "timeout"
        );
        assert!(data.call("tcp_connect", &[&addr, "tx", "0"]).is_err());
        data.call("tcp_connect", &[&addr, "tx", "500"]).unwrap();
        data.call("tcp_accept", &["srv", "rx", "500"]).unwrap();
        assert!(data.call("tcp_recv", &["rx", "1048577", "500"]).is_err());
        assert_eq!(
            data.call("tcp_recv", &["rx", "10", "10"]).unwrap_err(),
            "timeout"
        );
        assert!(!data.tcp.contains_key("rx"));
        assert!(data.tcp.contains_key("srv"));
    }

    #[test]
    fn incomplete_oversized_and_invalid_frames() {
        for (wire, error) in [
            (&b"\0\0"[..], "eof"),
            (b"\0\0\0\x02x", "eof"),
            (b"\0\0\0\x01\xff", "invalid UTF-8"),
            (b"\xff\xff\xff\xff", "frame too large"),
        ] {
            let (mut tx, mut rx) = pair();
            tx.write_all(wire).unwrap();
            drop(tx);
            assert_eq!(
                read_frame(&mut rx, Instant::now() + Duration::from_secs(1), 8).unwrap_err(),
                error
            );
        }
    }

    #[test]
    fn trickle_does_not_restart_the_deadline() {
        let (mut tx, mut rx) = pair();
        tx.write_all(&12u32.to_be_bytes()).unwrap();
        let writer = std::thread::spawn(move || {
            for _ in 0..12 {
                std::thread::sleep(Duration::from_millis(15));
                if tx.write_all(b"x").is_err() {
                    break;
                }
            }
        });
        let end = Instant::now() + Duration::from_millis(75);
        assert_eq!(read_frame(&mut rx, end, 12).unwrap_err(), "timeout");
        drop(rx);
        writer.join().unwrap();
    }
}
