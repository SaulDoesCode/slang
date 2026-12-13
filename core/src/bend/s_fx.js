const s_rng = { s: null };
const S_M = (1n << 64n) - 1n;
function s_mix(z) {
  z.v = (z.v + 0x9E3779B97F4A7C15n) & S_M;
  let x = z.v;
  x = ((x ^ (x >> 30n)) * 0xBF58476D1CE4E5B9n) & S_M;
  x = ((x ^ (x >> 27n)) * 0x94D049BB133111EBn) & S_M;
  return x ^ (x >> 31n);
}
function s_rotl(x, k) { return ((x << BigInt(k)) | (x >> BigInt(64 - k))) & S_M; }
function s_seed(a, b) {
  const z = { v: a ^ s_rotl(b, 32) };
  s_rng.s = [s_mix(z), s_mix(z), s_mix(z), s_mix(z)];
}
function s_next() {
  if (!s_rng.s) s_seed(BigInt(Math.floor(Math.random() * 2 ** 53)), BigInt(Date.now()));
  const s = s_rng.s;
  const r = (s_rotl((s[1] * 5n) & S_M, 7) * 9n) & S_M;
  const t = (s[1] << 17n) & S_M;
  s[2] ^= s[0]; s[3] ^= s[1]; s[1] ^= s[2]; s[0] ^= s[3];
  s[2] ^= t; s[3] = s_rotl(s[3], 45);
  return r;
}
function s_seed_from(b) {
  if (b === "") return;
  const p = b.trim().split(/\s+/).map(Number);
  const u = x => BigInt.asUintN(64, BigInt(Math.trunc(x)));
  s_seed(u(p[0]), p.length > 1 ? u(p[1]) : 0n);
}

// The canvas the pixel words draw on, and its files, as the machine has them (pix.rs).
const s_cv = { w: 0, h: 0, px: null };
function s_cv_make() { if (!s_cv.px) { s_cv.w = 256; s_cv.h = 256; s_cv.px = new Uint8Array(256 * 256 * 3); } }
function s_pb(c) { if (!(c >= 1)) return 0; if (c >= 256) return 255; return Math.floor(c) - 1; }
function s_pat(c, n) { if (!(c >= 0)) return -1; const i = Math.floor(c); return i < n ? i : -1; }
function s_pset(x, y, r, g, b) {
  const xi = s_pat(x, s_cv.w), yi = s_pat(y, s_cv.h);
  if (xi >= 0 && yi >= 0) { const i = (yi * s_cv.w + xi) * 3; s_cv.px[i] = s_pb(r); s_cv.px[i + 1] = s_pb(g); s_cv.px[i + 2] = s_pb(b); }
}
function s_span(a, n, m) {
  if (a !== a || n !== n) return [0, 0];
  const x0 = Math.max(0, Math.floor(a)), x1 = Math.min(m, Math.floor(a) + Math.floor(n));
  return x1 > x0 ? [x0, x1] : [0, 0];
}
const s_lb = [3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258];
const s_le = [0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0];
const s_db = [1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577];
const s_de = [0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13];
function s_zlib(d) {
  const o = [0x78, 0x01]; let acc = 0, bits = 0;
  const put = (v, n) => { for (let i = 0; i < n; i++) { acc |= ((v >> i) & 1) << bits; bits++; if (bits === 8) { o.push(acc); acc = 0; bits = 0; } } };
  const code = (c, n) => { for (let i = n - 1; i >= 0; i--) put((c >> i) & 1, 1); };
  const lit = (x) => { if (x <= 143) code(0x30 + x, 8); else if (x <= 255) code(0x190 + x - 144, 9); else if (x <= 279) code(x - 256, 7); else code(0xc0 + x - 280, 8); };
  put(1, 1); put(1, 2);
  const WIN = 32768, head = new Int32Array(32768).fill(-1), prev = new Int32Array(WIN).fill(-1);
  const hash = (i) => ((d[i] << 10) ^ (d[i + 1] << 5) ^ d[i + 2]) & 0x7fff;
  const ins = (i) => { if (i + 2 < d.length) { const h = hash(i); prev[i % WIN] = head[h]; head[h] = i; } };
  let i = 0;
  while (i < d.length) {
    let bl = 0, bd = 0;
    if (i + 2 < d.length) {
      let j = head[hash(i)], chain = 0;
      while (j !== -1 && i - j <= WIN && chain < 32) {
        const max = Math.min(d.length - i, 258); let l = 0;
        while (l < max && d[j + l] === d[i + l]) l++;
        if (l > bl) { bl = l; bd = i - j; if (l === max) break; }
        const p = prev[j % WIN];
        if (p === -1 || p >= j) break;
        j = p; chain++;
      }
    }
    if (bl >= 3) {
      let k = 28; while (s_lb[k] > bl) k--;
      lit(257 + k); put(bl - s_lb[k], s_le[k]);
      let q = 29; while (s_db[q] > bd) q--;
      code(q, 5); put(bd - s_db[q], s_de[q]);
      for (let k2 = 0; k2 < bl; k2++) ins(i + k2);
      i += bl;
    } else { lit(d[i]); ins(i); i++; }
  }
  lit(256);
  if (bits > 0) o.push(acc);
  let s1 = 1, s2 = 0;
  for (let k = 0; k < d.length; k++) { s1 = (s1 + d[k]) % 65521; s2 = (s2 + s1) % 65521; }
  o.push((s2 >> 8) & 255, s2 & 255, (s1 >> 8) & 255, s1 & 255);
  return Uint8Array.from(o);
}
let s_crct = null;
function s_crc(bytes) {
  if (!s_crct) { s_crct = new Uint32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; s_crct[n] = c >>> 0; } }
  let c = 0xffffffff;
  for (const b of bytes) c = s_crct[(c ^ b) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}
function s_pxfile_bytes(path) {
  s_cv_make();
  const { w, h, px } = s_cv, st = w * 3;
  if (path.toLowerCase().endsWith(".bmp")) {
    const row = Math.floor((st + 3) / 4) * 4, size = 54 + row * h, o = Buffer.alloc(size);
    o.write("BM", 0, "latin1");
    [size, 0, 54, 40, w, h].forEach((v, i) => o.writeUInt32LE(v, 2 + i * 4));
    o[26] = 1; o[28] = 24;
    [0, row * h, 2835, 2835, 0, 0].forEach((v, i) => o.writeUInt32LE(v, 30 + i * 4));
    let p = 54;
    for (let y = h - 1; y >= 0; y--) { for (let x = 0; x < w; x++) { const i = (y * w + x) * 3; o[p + x * 3] = px[i + 2]; o[p + x * 3 + 1] = px[i + 1]; o[p + x * 3 + 2] = px[i]; } p += row; }
    return o;
  }
  const raw = new Uint8Array((st + 1) * h), cand = new Uint8Array(st);
  const filt = (f, y, out, off) => {
    const c0 = y * st, p0 = (y - 1) * st;
    for (let i = 0; i < st; i++) {
      const cur = px[c0 + i], a = i >= 3 ? px[c0 + i - 3] : 0, b = y > 0 ? px[p0 + i] : 0, c = i >= 3 && y > 0 ? px[p0 + i - 3] : 0;
      let v;
      if (f === 0) v = cur; else if (f === 1) v = cur - a; else if (f === 2) v = cur - b; else if (f === 3) v = cur - ((a + b) >> 1);
      else { const p = a + b - c, pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c); v = cur - (pa <= pb && pa <= pc ? a : pb <= pc ? b : c); }
      out[off + i] = v & 255;
    }
  };
  for (let y = 0; y < h; y++) {
    let best = Infinity, bf = 0;
    for (let f = 0; f < 5; f++) { filt(f, y, cand, 0); let s = 0; for (let i = 0; i < st; i++) s += cand[i] < 128 ? cand[i] : 256 - cand[i]; if (s < best) { best = s; bf = f; } }
    raw[y * (st + 1)] = bf; filt(bf, y, raw, y * (st + 1) + 1);
  }
  const chunk = (k, d) => { const b = Buffer.alloc(12 + d.length); b.writeUInt32BE(d.length, 0); b.write(k, 4, "latin1"); Buffer.from(d).copy(b, 8); b.writeUInt32BE(s_crc(b.subarray(4, 8 + d.length)), 8 + d.length); return b; };
  const ih = Buffer.alloc(13); ih.writeUInt32BE(w, 0); ih.writeUInt32BE(h, 4); ih[8] = 8; ih[9] = 2;
  return Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), chunk("IHDR", ih), chunk("IDAT", s_zlib(raw)), chunk("IEND", new Uint8Array(0))]);
}
function s_pix(op, a, b) {
  s_cv_make();
  const nums = (t) => t.trim() === "" ? [] : t.trim().split(/\s+/).map(Number);
  if (op === "pxsize") {
    const v = nums(a), side = (x) => !(x >= 1) ? 1 : x > 65535 ? 65535 : Math.floor(x);
    const w = side(v[0]), h = side(v[1]);
    if (w * h > 268435456) return "0#px: " + w + " " + h + " is more than 268435456 pixels";
    const px = new Uint8Array(w * h * 3);
    for (let y = 0; y < Math.min(h, s_cv.h); y++) px.set(s_cv.px.subarray(y * s_cv.w * 3, y * s_cv.w * 3 + Math.min(w, s_cv.w) * 3), y * w * 3);
    s_cv.w = w; s_cv.h = h; s_cv.px = px; return "1";
  }
  if (op === "pxfile") { require("fs").writeFileSync(a, s_pxfile_bytes(a)); return "1"; }
  if (op === "pxfill") { const v = nums(b), c = [s_pb(v[0]), s_pb(v[1]), s_pb(v[2])]; for (let i = 0; i < s_cv.w * s_cv.h; i++) s_cv.px.set(c, i * 3); return "1"; }
  if (op === "px") { const v = nums(b); s_pset(v[0], v[1], v[2], v[3], v[4]); return "1"; }
  if (op === "pxrect") {
    const v = nums(b), [x0, x1] = s_span(v[0], v[2], s_cv.w), [y0, y1] = s_span(v[1], v[3], s_cv.h), c = [s_pb(v[4]), s_pb(v[5]), s_pb(v[6])];
    for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) s_cv.px.set(c, (y * s_cv.w + x) * 3);
    return "1";
  }
  if (op === "pxget") {
    const v = nums(b), xi = s_pat(v[0], s_cv.w), yi = s_pat(v[1], s_cv.h);
    if (xi < 0 || yi < 0) return "11 1 1";
    const i = (yi * s_cv.w + xi) * 3;
    return "1" + (s_cv.px[i] + 1) + " " + (s_cv.px[i + 1] + 1) + " " + (s_cv.px[i + 2] + 1);
  }
  if (op === "pximg") {
    const ls = b.split("\n"), n = s_cv.w * s_cv.h;
    for (let ch = 0; ch < 3; ch++) {
      const t = (ls[ch] || "").trim(); if (t === "") continue;
      const xs = t.split(/\s+/);
      for (let i = 0; i < xs.length && i < n; i++) s_cv.px[i * 3 + ch] = s_pb(Number(xs[i]));
    }
    return "1";
  }
  if (op === "pxshow") return "10 0 0 -1 -1 0\t\t";
  if (op === "pxblit") {
    const p = b.split(" "), x = Number(p[0]), y = Number(p[1]), w = Number(p[2]), h = Number(p[3]), d = p[4] || "";
    const by = (k) => ((d.charCodeAt(2 * k) - 97) << 4) | (d.charCodeAt(2 * k + 1) - 97);
    for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) { const k = (j * w + i) * 4; if (by(k + 3) === 1) s_pset(x + i, y + j, by(k) + 1, by(k + 1) + 1, by(k + 2) + 1); }
    return "1";
  }
  return "0unknown effect";
}
const s_files = new Map();
function s_fx(op, a, b) {
  const fs = require("fs");
  try {
    if (op.startsWith("px")) return s_pix(op, a, b);
    if (op === "fo") {
      const [name, mode0] = b.split("\u0001");
      const mode = (mode0 || "r").replace(/b/g, "");
      if (!["r", "w", "a", "r+", "w+", "a+"].includes(mode)) return "0bad mode '" + mode0 + "'";
      const fd = fs.openSync(a, mode);
      if (s_files.has(name)) fs.closeSync(s_files.get(name).fd);
      s_files.set(name, { fd, pos: 0, eof: false });
      return "1";
    }
    if (op === "mv") { fs.renameSync(a, b); return "1"; }
    if (op === "fc") { if (s_files.has(a)) { fs.closeSync(s_files.get(a).fd); s_files.delete(a); } return "1"; }
    if (op === "feof") { const h = s_files.get(a); return "1" + (!h || h.eof ? "1" : "0"); }
    if (op.length > 1 && op[0] === "f") {
      const h = s_files.get(a);
      if (!h) return "0no open file";
      if (op === "fw") { fs.writeSync(h.fd, b); return "1"; }
      if (op === "fat") { const i = b.indexOf("\u0001"); fs.writeSync(h.fd, b.slice(i + 1), Number(b.slice(0, i))); return "1"; }
      if (op === "fra") {
        const [off, len] = b.trim().split(/\s+/).map(Number);
        const buf = Buffer.alloc(Math.max(0, len));
        const got = fs.readSync(h.fd, buf, 0, buf.length, off);
        h.eof = got < len; h.pos = off + got;
        return "1" + buf.toString("utf8", 0, got);
      }
      if (op === "frl") {
        const bytes = []; const one = Buffer.alloc(1); let got = false;
        while (fs.readSync(h.fd, one, 0, 1, h.pos) === 1) { h.pos++; got = true; if (one[0] === 10) break; bytes.push(one[0]); }
        h.eof = !got;
        let t = Buffer.from(bytes).toString("utf8");
        if (t.endsWith("\r")) t = t.slice(0, -1);
        return "1" + t;
      }
    }
    if (op === "pulled") {
      for (const l of a.split("\n")) {
        const [p, want] = l.split("\t");
        let h = 0xcbf29ce484222325n;
        try { for (const x of fs.readFileSync(p)) { h ^= BigInt(x); h = (h * 0x100000001b3n) & 0xffffffffffffffffn; } } catch (e) { h = -1n; }
        if (h.toString(16).padStart(16, "0") !== want) { process.stderr.write("s: " + p + " changed since this program was built; build it again with s3 bend\n"); process.exit(1); }
      }
      return "1";
    }
    if (op === "chk") {
      const buf = fs.readFileSync(a);
      let h = 0xcbf29ce484222325n;
      for (const x of buf) { h ^= BigInt(x); h = (h * 0x100000001b3n) & 0xffffffffffffffffn; }
      return h.toString(16).padStart(16, "0") === b ? "1" : "0changed since this program was built; build it again";
    }
    if (op === "r") return "1" + fs.readFileSync(a, "utf8");
    if (op === "ra") {
      const [off, len] = b.trim().split(/\s+/).map(Number);
      const fd = fs.openSync(a, "r");
      const buf = Buffer.alloc(Math.max(0, len));
      const got = fs.readSync(fd, buf, 0, buf.length, off);
      fs.closeSync(fd);
      return "1" + buf.toString("utf8", 0, got);
    }
    if (op === "w") { fs.writeFileSync(a, b); return "1"; }
    if (op === "a") { fs.appendFileSync(a, b); return "1"; }
    if (op === "sh") {
      const cp = require("child_process");
      const r = cp.spawnSync("/bin/sh", ["-c", a], { stdio: ["ignore", "pipe", "inherit"] });
      const rc = r.status === null ? -1 : r.status;
      return "1" + rc + "\u0001" + (r.stdout ? r.stdout.toString("utf8") : "");
    }
    if (op === "pn") { s_seed_from(b); return "1" + String(Number(s_next() >> 11n) / 9007199254740992); }
    if (op === "ps") {
      s_seed_from(b);
      const az = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ";
      let t = "";
      for (let i = 0; i < 32; i++) t += az[Number(s_next() % 52n)];
      return "1" + t;
    }
    return "0unknown effect";
  } catch (err) {
    return "0" + (err && err.message ? err.message : String(err));
  }
}
io_eff(CID(S.fx), s_fx);
