// The canvas the pixel words draw on, and its files: PNG and BMP. One file, std only, used by the
// machine and written into every program s3 native builds.
//
// A colour value is 1..256 (1 the darkest, 256 the brightest), stored as the byte value - 1.
// Coordinates are 0-based, as list indices are. A pixel outside the canvas is not written.

pub struct Canvas {
    pub w: usize,
    pub h: usize,
    /// r g b per pixel, row after row
    pub px: Vec<u8>,
    /// the rows written since the last frame was shown: dy0..dy1
    pub dy0: usize,
    pub dy1: usize,
}

/// The most pixels a canvas holds.
pub const PIX_MAX: usize = 1 << 28;

/// A colour value as its byte: the whole part, 1..256, less one.
#[inline]
pub fn pix_byte(c: f64) -> u8 {
    if c.is_nan() || c < 1.0 {
        0
    } else if c >= 256.0 {
        255
    } else {
        (c.floor() as i64 - 1) as u8
    }
}

/// The canvas bytes in bands of whole pixels, one band a core, from 65,536 pixels up: `f`
/// gets each band's first pixel and its bytes; the bands share nothing.
pub fn pix_bands<F: Fn(usize, &mut [u8]) + Sync>(px: &mut [u8], f: F) {
    let n = px.len() / 3;
    let th = if n < 1 << 16 { 1 } else { std::thread::available_parallelism().map_or(1, |t| t.get()) };
    if th < 2 {
        return f(0, px);
    }
    let per = (n + th - 1) / th;
    std::thread::scope(|s| {
        for (k, band) in px.chunks_mut(per * 3).enumerate() {
            let f = &f;
            s.spawn(move || f(k * per, band));
        }
    });
}

/// A colour value's byte with no branch, for kernels: the same as pix_byte.
#[inline(always)]
pub fn pxq(c: f64) -> u8 {
    (c.max(1.0).min(256.0).floor() - 1.0) as u8
}

/// A coordinate's whole part when it lies in 0..n.
#[inline]
pub fn pix_at(c: f64, n: usize) -> Option<usize> {
    if c.is_nan() || c < 0.0 {
        return None;
    }
    let i = c.floor();
    if i < n as f64 {
        Some(i as usize)
    } else {
        None
    }
}

impl Canvas {
    pub fn new() -> Canvas {
        Canvas { w: 256, h: 256, px: vec![0; 256 * 256 * 3], dy0: 0, dy1: 256 }
    }
    #[inline]
    fn touch(&mut self, y0: usize, y1: usize) {
        if y0 < self.dy0 {
            self.dy0 = y0;
        }
        if y1 > self.dy1 {
            self.dy1 = y1;
        }
    }
    /// A new size; the pixels that fit stay, the rest of the canvas is colour 1 1 1.
    pub fn size(&mut self, w: f64, h: f64) -> Result<(), String> {
        let side = |x: f64| if x.is_nan() || x < 1.0 { 1usize } else if x > 65535.0 { 65535 } else { x.floor() as usize };
        let (w, h) = (side(w), side(h));
        if w * h > PIX_MAX {
            return Err(format!("#px: {} {} is more than {} pixels", w, h, PIX_MAX));
        }
        let mut px = vec![0u8; w * h * 3];
        for y in 0..h.min(self.h) {
            let n = w.min(self.w) * 3;
            px[y * w * 3..y * w * 3 + n].copy_from_slice(&self.px[y * self.w * 3..y * self.w * 3 + n]);
        }
        self.w = w;
        self.h = h;
        self.px = px;
        self.dy0 = 0;
        self.dy1 = h;
        Ok(())
    }
    pub fn fill(&mut self, r: f64, g: f64, b: f64) {
        let c = [pix_byte(r), pix_byte(g), pix_byte(b)];
        pix_bands(&mut self.px, |_, band| {
            for p in band.chunks_exact_mut(3) {
                p.copy_from_slice(&c);
            }
        });
        self.touch(0, self.h);
    }
    #[inline]
    pub fn set(&mut self, x: f64, y: f64, r: f64, g: f64, b: f64) {
        if let (Some(x), Some(y)) = (pix_at(x, self.w), pix_at(y, self.h)) {
            let i = (y * self.w + x) * 3;
            self.px[i] = pix_byte(r);
            self.px[i + 1] = pix_byte(g);
            self.px[i + 2] = pix_byte(b);
            self.touch(y, y + 1);
        }
    }
    /// The part of the rectangle that lies on the canvas.
    pub fn rect(&mut self, x: f64, y: f64, w: f64, h: f64, r: f64, g: f64, b: f64) {
        let span = |a: f64, n: f64, m: usize| -> (usize, usize) {
            if a.is_nan() || n.is_nan() {
                return (0, 0);
            }
            let a0 = a.floor().max(0.0);
            let a1 = (a.floor() + n.floor()).min(m as f64);
            if a1 <= a0 {
                (0, 0)
            } else {
                (a0 as usize, a1 as usize)
            }
        };
        let (x0, x1) = span(x, w, self.w);
        let (y0, y1) = span(y, h, self.h);
        let c = [pix_byte(r), pix_byte(g), pix_byte(b)];
        if y1 > y0 && x1 > x0 {
            self.touch(y0, y1);
        }
        let w = self.w;
        let rows = |band: &mut [u8]| {
            for row in band.chunks_exact_mut(w * 3) {
                for p in row[x0 * 3..x1 * 3].chunks_exact_mut(3) {
                    p.copy_from_slice(&c);
                }
            }
        };
        let area = &mut self.px[y0 * w * 3..y1 * w * 3];
        let th = if (x1 - x0) * (y1 - y0) < 1 << 16 { 1 } else { std::thread::available_parallelism().map_or(1, |t| t.get()) };
        if th < 2 {
            rows(area);
        } else {
            // bands of whole rows, one a core
            let per = (y1 - y0 + th - 1) / th;
            std::thread::scope(|s| {
                for band in area.chunks_mut(per * w * 3) {
                    let rows = &rows;
                    s.spawn(move || rows(band));
                }
            });
        }
    }
    /// r g b at x y, as colour values; 1 1 1 off the canvas.
    pub fn get(&self, x: f64, y: f64) -> [f64; 3] {
        match (pix_at(x, self.w), pix_at(y, self.h)) {
            (Some(x), Some(y)) => {
                let i = (y * self.w + x) * 3;
                [self.px[i] as f64 + 1.0, self.px[i + 1] as f64 + 1.0, self.px[i + 2] as f64 + 1.0]
            }
            _ => [1.0, 1.0, 1.0],
        }
    }
    /// The canvas from three lists of colour values, row after row; a pixel past the end of
    /// a list keeps its value in that channel.
    pub fn image(&mut self, r: &[f64], g: &[f64], b: &[f64]) {
        let n = self.w * self.h;
        if r.len() >= n && g.len() >= n && b.len() >= n {
            // all three channels in one pass, the byte of each value without a branch
            pix_bands(&mut self.px, |at, band| {
                for (k, p) in band.chunks_exact_mut(3).enumerate() {
                    let i = at + k;
                    p[0] = pxq(r[i]);
                    p[1] = pxq(g[i]);
                    p[2] = pxq(b[i]);
                }
            });
            self.touch(0, self.h);
            return;
        }
        for (ch, xs) in [r, g, b].iter().enumerate() {
            for (i, c) in xs.iter().take(n).enumerate() {
                self.px[i * 3 + ch] = pix_byte(*c);
            }
        }
        let n = r.len().max(g.len()).max(b.len()).min(n);
        if n > 0 {
            self.touch(0, (n + self.w - 1) / self.w);
        }
    }
    /// One channel from a list of colour values, row after row.
    pub fn channel(&mut self, ch: usize, xs: &[f64]) {
        let n = xs.len().min(self.w * self.h);
        pix_bands(&mut self.px[..n * 3], |at, band| {
            for (k, p) in band.chunks_exact_mut(3).enumerate() {
                p[ch] = pxq(xs[at + k]);
            }
        });
        self.wrote(n);
    }
    /// The first n pixels were written.
    pub fn wrote(&mut self, n: usize) {
        if n > 0 {
            self.touch(0, (n + self.w - 1) / self.w);
        }
    }
    /// Pixels baked when the program was built: a rectangle w h at x y, four bytes a pixel
    /// (r g b and 1 where the pixel is set), written as two letters a byte from a to p.
    pub fn blit(&mut self, x: f64, y: f64, w: f64, h: f64, data: &str) {
        let d = data.as_bytes();
        let (w, h) = (w as usize, h as usize);
        let byte = |i: usize| ((d[2 * i] - b'a') << 4) | (d[2 * i + 1] - b'a');
        for j in 0..h {
            for i in 0..w {
                let k = (j * w + i) * 4;
                if byte(k + 3) == 1 {
                    self.set(x + i as f64, y + j as f64, byte(k) as f64 + 1.0, byte(k + 1) as f64 + 1.0, byte(k + 2) as f64 + 1.0);
                }
            }
        }
    }
    /// The canvas as a file, by the path's ending: .bmp, else PNG.
    pub fn file(&self, path: &str) -> Vec<u8> {
        if path.to_ascii_lowercase().ends_with(".bmp") {
            self.bmp()
        } else {
            self.png()
        }
    }
    pub fn bmp(&self) -> Vec<u8> {
        let row = (self.w * 3 + 3) / 4 * 4;
        let size = 54 + row * self.h;
        let mut o = Vec::with_capacity(size);
        let u32le = |o: &mut Vec<u8>, x: u32| o.extend_from_slice(&x.to_le_bytes());
        o.extend_from_slice(b"BM");
        u32le(&mut o, size as u32);
        u32le(&mut o, 0);
        u32le(&mut o, 54);
        u32le(&mut o, 40);
        u32le(&mut o, self.w as u32);
        u32le(&mut o, self.h as u32);
        o.extend_from_slice(&[1, 0, 24, 0]);
        u32le(&mut o, 0);
        u32le(&mut o, (row * self.h) as u32);
        u32le(&mut o, 2835);
        u32le(&mut o, 2835);
        u32le(&mut o, 0);
        u32le(&mut o, 0);
        for y in (0..self.h).rev() {
            let s = &self.px[y * self.w * 3..(y + 1) * self.w * 3];
            for p in s.chunks_exact(3) {
                o.extend_from_slice(&[p[2], p[1], p[0]]);
            }
            o.resize(o.len() + row - self.w * 3, 0);
        }
        o
    }
    pub fn png(&self) -> Vec<u8> {
        // each row filtered with the filter whose bytes sum least as signed values
        let stride = self.w * 3;
        let mut raw = Vec::with_capacity((stride + 1) * self.h);
        let mut cand = vec![0u8; stride];
        for y in 0..self.h {
            let cur = &self.px[y * stride..(y + 1) * stride];
            let prev: Option<&[u8]> = if y > 0 { Some(&self.px[(y - 1) * stride..y * stride]) } else { None };
            let mut best = (u64::MAX, 0u8);
            for f in 0..5u8 {
                png_filter(f, cur, prev, &mut cand);
                let s: u64 = cand.iter().map(|&b| (b as i8).unsigned_abs() as u64).sum();
                if s < best.0 {
                    best = (s, f);
                }
            }
            png_filter(best.1, cur, prev, &mut cand);
            raw.push(best.1);
            raw.extend_from_slice(&cand);
        }
        let mut o = vec![0x89, b'P', b'N', b'G', 0x0d, 0x0a, 0x1a, 0x0a];
        let mut ihdr = Vec::new();
        ihdr.extend_from_slice(&(self.w as u32).to_be_bytes());
        ihdr.extend_from_slice(&(self.h as u32).to_be_bytes());
        ihdr.extend_from_slice(&[8, 2, 0, 0, 0]);
        png_chunk(&mut o, b"IHDR", &ihdr);
        png_chunk(&mut o, b"IDAT", &zlib(&raw));
        png_chunk(&mut o, b"IEND", &[]);
        o
    }
}

fn png_filter(f: u8, cur: &[u8], prev: Option<&[u8]>, out: &mut [u8]) {
    for i in 0..cur.len() {
        let a = if i >= 3 { cur[i - 3] } else { 0 };
        let b = prev.map_or(0, |p| p[i]);
        let c = if i >= 3 { prev.map_or(0, |p| p[i - 3]) } else { 0 };
        out[i] = match f {
            0 => cur[i],
            1 => cur[i].wrapping_sub(a),
            2 => cur[i].wrapping_sub(b),
            3 => cur[i].wrapping_sub(((a as u16 + b as u16) / 2) as u8),
            _ => {
                let p = a as i16 + b as i16 - c as i16;
                let (pa, pb, pc) = ((p - a as i16).abs(), (p - b as i16).abs(), (p - c as i16).abs());
                let pr = if pa <= pb && pa <= pc { a } else if pb <= pc { b } else { c };
                cur[i].wrapping_sub(pr)
            }
        };
    }
}

pub(crate) fn crc32(bytes: impl Iterator<Item = u8>) -> u32 {
    extend_crc32(0, bytes)
}

pub(crate) fn extend_crc32(previous: u32, bytes: impl Iterator<Item = u8>) -> u32 {
    // Generate once at compile time. Keep decoding streaming so a
    // checkpoint checksum never needs a second image allocation.
    const CRC: [u32; 256] = {
        let mut table = [0; 256];
        let mut n = 0;
        while n < table.len() {
            let mut v = n as u32;
            let mut bit = 0;
            while bit < 8 {
                v = (v >> 1) ^ (0xedb88320 & (0u32.wrapping_sub(v & 1)));
                bit += 1;
            }
            table[n] = v;
            n += 1;
        }
        table
    };
    let mut crc = !previous;
    for b in bytes {
        crc = (crc >> 8) ^ CRC[(crc as u8 ^ b) as usize];
    }
    !crc
}

fn png_chunk(o: &mut Vec<u8>, kind: &[u8; 4], data: &[u8]) {
    o.extend_from_slice(&(data.len() as u32).to_be_bytes());
    o.extend_from_slice(kind);
    o.extend_from_slice(data);
    o.extend_from_slice(&crc32(kind.iter().chain(data).copied()).to_be_bytes());
}

/// Bits written low bit first, as deflate reads them.
struct Bits {
    o: Vec<u8>,
    acc: u64,
    n: u32,
}

impl Bits {
    fn put(&mut self, v: u32, n: u32) {
        self.acc |= (v as u64) << self.n;
        self.n += n;
        while self.n >= 8 {
            self.o.push(self.acc as u8);
            self.acc >>= 8;
            self.n -= 8;
        }
    }
    /// A Huffman code, written high bit first.
    fn code(&mut self, c: u32, n: u32) {
        let mut r = 0;
        for i in 0..n {
            r |= ((c >> i) & 1) << (n - 1 - i);
        }
        self.put(r, n);
    }
    fn lit(&mut self, b: u32) {
        match b {
            0..=143 => self.code(0x30 + b, 8),
            144..=255 => self.code(0x190 + b - 144, 9),
            256..=279 => self.code(b - 256, 7),
            _ => self.code(0xc0 + b - 280, 8),
        }
    }
}

const LEN_BASE: [u16; 29] = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258];
const LEN_EXTRA: [u8; 29] = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0];
const DIST_BASE: [u16; 30] = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577];
const DIST_EXTRA: [u8; 30] = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13];

/// Emit one DEFLATE block of fixed codes, matches found through a hash of three bytes
/// with chains 32 long in a window of 32768.
pub(crate) fn deflate(d: &[u8], prefix: Vec<u8>) -> Vec<u8> {
    let mut b = Bits { o: prefix, acc: 0, n: 0 };
    b.put(1, 1);
    b.put(1, 2);
    const WIN: usize = 32768;
    let mut head = vec![usize::MAX; 1 << 15];
    let mut prev = vec![usize::MAX; WIN];
    let hash = |i: usize| ((d[i] as usize) << 10 ^ (d[i + 1] as usize) << 5 ^ d[i + 2] as usize) & 0x7fff;
    let mut i = 0;
    let insert = |i: usize, head: &mut Vec<usize>, prev: &mut Vec<usize>| {
        if i + 2 < d.len() {
            let h = hash(i);
            prev[i % WIN] = head[h];
            head[h] = i;
        }
    };
    while i < d.len() {
        let mut best = (0usize, 0usize);
        if i + 2 < d.len() {
            let mut j = head[hash(i)];
            let mut chain = 0;
            while j != usize::MAX && i - j <= WIN && chain < 32 {
                let max = (d.len() - i).min(258);
                let mut l = 0;
                while l < max && d[j + l] == d[i + l] {
                    l += 1;
                }
                if l > best.0 {
                    best = (l, i - j);
                    if l == max {
                        break;
                    }
                }
                let p = prev[j % WIN];
                if p == usize::MAX || p >= j {
                    break;
                }
                j = p;
                chain += 1;
            }
        }
        if best.0 >= 3 {
            let (l, dist) = best;
            let k = LEN_BASE.iter().rposition(|&x| x as usize <= l).unwrap();
            b.lit(257 + k as u32);
            b.put((l - LEN_BASE[k] as usize) as u32, LEN_EXTRA[k] as u32);
            let k = DIST_BASE.iter().rposition(|&x| x as usize <= dist).unwrap();
            b.code(k as u32, 5);
            b.put((dist - DIST_BASE[k] as usize) as u32, DIST_EXTRA[k] as u32);
            for k in 0..l {
                insert(i + k, &mut head, &mut prev);
            }
            i += l;
        } else {
            b.lit(d[i] as u32);
            insert(i, &mut head, &mut prev);
            i += 1;
        }
    }
    b.lit(256);
    if b.n > 0 {
        b.o.push(b.acc as u8);
    }
    b.o
}

fn zlib(d: &[u8]) -> Vec<u8> {
    let mut out = deflate(d, vec![0x78, 0x01]);
    let (mut s1, mut s2) = (1u32, 0u32);
    for &x in d {
        s1 = (s1 + x as u32) % 65521;
        s2 = (s2 + s1) % 65521;
    }
    out.extend_from_slice(&((s2 << 16) | s1).to_be_bytes());
    out
}

/// A live view's end of the program: frames out, the viewer's input in. The program finds
/// its viewer in S_FRAMES, the path of a Unix socket; with none, `px>` shows nothing.
pub struct Show {
    #[cfg(unix)]
    sock: Option<std::os::unix::net::UnixStream>,
    tried: bool,
    start: Option<std::time::Instant>,
    last: Option<std::time::Instant>,
    pub tick: u64,
    paused: bool,
    steps: u64,
    stop: bool,
    inbuf: Vec<u8>,
    pub mx: f64,
    pub my: f64,
    pub mb: f64,
    pub key: String,
    pub keys: String,
}

impl Show {
    pub fn new() -> Show {
        Show { #[cfg(unix)] sock: None, tried: false, start: None, last: None, tick: 0, paused: false, steps: 0, stop: false, inbuf: Vec::new(), mx: -1.0, my: -1.0, mb: 0.0, key: String::new(), keys: String::new() }
    }
    #[cfg(unix)]
    fn line(&mut self, l: &str) {
        let mut w = l.split('\t');
        match w.next().unwrap_or("") {
            "pause" => self.paused = true,
            "go" => self.paused = false,
            "step" => {
                self.paused = true;
                self.steps += 1;
            }
            "stop" => self.stop = true,
            "in" => {
                let n: Vec<f64> = w.next().unwrap_or("").split(' ').map(|x| x.parse().unwrap_or(0.0)).collect();
                self.mx = *n.first().unwrap_or(&-1.0);
                self.my = *n.get(1).unwrap_or(&-1.0);
                self.mb = *n.get(2).unwrap_or(&0.0);
                let k = w.next().unwrap_or("");
                if !k.is_empty() {
                    self.key = k.to_string();
                }
                self.keys = w.next().unwrap_or("").to_string();
            }
            _ => {}
        }
    }
    /// What the viewer sent: every whole line, without waiting unless `wait`.
    #[cfg(unix)]
    fn read(&mut self, wait: bool) -> bool {
        use std::io::Read;
        let Some(s) = self.sock.as_mut() else { return false };
        let _ = s.set_nonblocking(!wait);
        let mut b = [0u8; 4096];
        let got = match s.read(&mut b) {
            Ok(0) => {
                self.stop = true;
                return false;
            }
            Ok(n) => n,
            Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => return false,
            Err(_) => {
                self.stop = true;
                return false;
            }
        };
        self.inbuf.extend_from_slice(&b[..got]);
        while let Some(i) = self.inbuf.iter().position(|&c| c == b'\n') {
            let l: Vec<u8> = self.inbuf.drain(..=i).collect();
            let l = String::from_utf8_lossy(&l[..l.len() - 1]).into_owned();
            self.line(&l);
        }
        true
    }
    /// Shows the canvas's changed rows as a frame, takes in what the viewer sent, and waits for
    /// the next of `hz` steps a second. The answer: whether a viewer is on, the step, the
    /// seconds since the first frame, the pointer, its buttons, the key pressed since the last
    /// frame and the keys held.
    pub fn show(&mut self, c: &mut Canvas, hz: f64) -> (bool, f64, f64) {
        #[cfg(unix)]
        {
            use std::io::Write;
            if !self.tried {
                self.tried = true;
                if let Ok(p) = std::env::var("S_FRAMES") {
                    self.sock = std::os::unix::net::UnixStream::connect(p).ok();
                }
            }
            if self.sock.is_some() && !self.stop {
                let now = std::time::Instant::now();
                let start = *self.start.get_or_insert(now);
                let work = self.last.map_or(0.0, |l| now.duration_since(l).as_secs_f64() * 1000.0);
                let (y0, y1) = if c.dy0 < c.dy1 { (c.dy0, c.dy1.min(c.h)) } else { (0, 0) };
                // the header, then the rows straight from the canvas
                let rows = &c.px[y0 * c.w * 3..y1 * c.w * 3];
                let mut head = Vec::with_capacity(24);
                for x in [(20 + rows.len()) as u32, c.w as u32, c.h as u32, y0 as u32, (y1 - y0) as u32] {
                    head.extend_from_slice(&x.to_le_bytes());
                }
                head.extend_from_slice(&(work as f32).to_le_bytes());
                let s = self.sock.as_mut().unwrap();
                let _ = s.set_nonblocking(false);
                if s.write_all(&head).and_then(|_| s.write_all(rows)).is_err() {
                    self.stop = true;
                }
                c.dy0 = c.h;
                c.dy1 = 0;
                self.key.clear();
                while self.read(false) {}
                while self.paused && self.steps == 0 && !self.stop {
                    self.read(true);
                }
                if self.steps > 0 {
                    self.steps -= 1;
                }
                if hz > 0.0 && !self.paused {
                    let due = start + std::time::Duration::from_secs_f64((self.tick + 1) as f64 / hz);
                    let now = std::time::Instant::now();
                    if due > now {
                        std::thread::sleep(due - now);
                    }
                }
                self.tick += 1;
                self.last = Some(std::time::Instant::now());
                let sec = start.elapsed().as_secs_f64();
                return (!self.stop, self.tick as f64, sec);
            }
        }
        let _ = (c, hz);
        (false, self.tick as f64, 0.0)
    }
    /// The answer as text: "on tick sec mx my mb", a tab, the key, a tab, the keys held.
    pub fn reply(&mut self, c: &mut Canvas, hz: f64) -> String {
        let (on, tick, sec) = self.show(c, hz);
        format!("{} {} {} {} {} {}\t{}\t{}", on as u8, tick, sec, self.mx, self.my, self.mb, self.key, self.keys)
    }
}
