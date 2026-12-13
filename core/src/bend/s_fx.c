#include <sys/wait.h>
#include <fcntl.h>
#include <unistd.h>

static uint64_t s_rng[4];

#define S_FILES 256
static struct { char* name; FILE* fp; int eof; } s_files[S_FILES];

static int s_find(const char* name) {
  for (int i = 0; i < S_FILES; i++) if (s_files[i].name && strcmp(s_files[i].name, name) == 0) return i;
  return -1;
}
static void s_drop(const char* name) {
  int i = s_find(name);
  if (i >= 0) { fclose(s_files[i].fp); free(s_files[i].name); s_files[i].name = NULL; }
}
static int s_rng_set = 0;

static uint64_t s_splitmix(uint64_t* z) {
  *z += 0x9E3779B97F4A7C15ull;
  uint64_t x = *z;
  x = (x ^ (x >> 30)) * 0xBF58476D1CE4E5B9ull;
  x = (x ^ (x >> 27)) * 0x94D049BB133111EBull;
  return x ^ (x >> 31);
}

static void s_seed(uint64_t a, uint64_t b) {
  uint64_t z = a ^ ((b << 32) | (b >> 32));
  for (int i = 0; i < 4; i++) s_rng[i] = s_splitmix(&z);
  s_rng_set = 1;
}

static uint64_t s_rotl(uint64_t x, int k) { return (x << k) | (x >> (64 - k)); }

static uint64_t s_next(void) {
  if (!s_rng_set) {
    uint64_t a = 0, b = 0;
    int fd = open("/dev/urandom", O_RDONLY);
    if (fd >= 0) { if (read(fd, &a, 8) != 8) a = 1; if (read(fd, &b, 8) != 8) b = 2; close(fd); }
    s_seed(a, b);
  }
  uint64_t* s = s_rng;
  uint64_t r = s_rotl(s[1] * 5, 7) * 9;
  uint64_t t = s[1] << 17;
  s[2] ^= s[0]; s[3] ^= s[1]; s[1] ^= s[2]; s[0] ^= s[3];
  s[2] ^= t; s[3] = s_rotl(s[3], 45);
  return r;
}

static void s_seed_from(const char* b) {
  if (b[0] == 0) return;
  double x = 0, y = 0;
  int n = sscanf(b, "%lf %lf", &x, &y);
  s_seed((uint64_t)(int64_t)x, n > 1 ? (uint64_t)(int64_t)y : 0);
}

static Term s_ok(Env e, const char* p, size_t n);
static Term s_no(Env e, const char* m);

static double s_floor(double x) { if (x >= 9e15 || x <= -9e15) return x; double t = (double)(long long)x; return t > x ? t - 1 : t; }
static int s_ieq_end(const char* p, const char* q) { while (*p && *q) { char a = *p >= 'A' && *p <= 'Z' ? *p + 32 : *p; if (a != *q) return 0; p++; q++; } return *p == *q; }
/* The canvas the pixel words draw on, and its files, as the machine has them (pix.rs). */
static int s_cw = 0, s_ch = 0;
static unsigned char* s_cv = NULL;
static void s_cv_make(void) { if (!s_cv) { s_cw = 256; s_ch = 256; s_cv = calloc(256 * 256 * 3, 1); } }
static unsigned char s_pb(double c) { if (c != c || c < 1.0) return 0; if (c >= 256.0) return 255; return (unsigned char)((long long)s_floor(c) - 1); }
static int s_pat(double c, int n, int* o) { if (c != c || c < 0.0) return 0; double i = s_floor(c); if (i < (double)n) { *o = (int)i; return 1; } return 0; }
static void s_pset(double x, double y, double r, double g, double b) {
  int xi, yi;
  if (s_pat(x, s_cw, &xi) && s_pat(y, s_ch, &yi)) { unsigned char* p = s_cv + ((size_t)yi * s_cw + xi) * 3; p[0] = s_pb(r); p[1] = s_pb(g); p[2] = s_pb(b); }
}
static void s_span(double a, double n, int m, int* a0, int* a1) {
  *a0 = 0; *a1 = 0;
  if (a != a || n != n) return;
  double x0 = s_floor(a) < 0 ? 0 : s_floor(a), x1 = s_floor(a) + s_floor(n);
  if (x1 > m) x1 = m;
  if (x1 > x0) { *a0 = (int)x0; *a1 = (int)x1; }
}
typedef struct { unsigned char* o; size_t n, cap; uint64_t acc; int bits; } s_bits;
static void s_bput(s_bits* b, uint32_t v, int n) {
  b->acc |= (uint64_t)v << b->bits; b->bits += n;
  while (b->bits >= 8) { if (b->n == b->cap) { b->cap = b->cap * 2 + 64; b->o = realloc(b->o, b->cap); } b->o[b->n++] = (unsigned char)b->acc; b->acc >>= 8; b->bits -= 8; }
}
static void s_bcode(s_bits* b, uint32_t c, int n) { uint32_t r = 0; for (int i = 0; i < n; i++) r |= ((c >> i) & 1) << (n - 1 - i); s_bput(b, r, n); }
static void s_blit(s_bits* b, uint32_t x) {
  if (x <= 143) s_bcode(b, 0x30 + x, 8); else if (x <= 255) s_bcode(b, 0x190 + x - 144, 9);
  else if (x <= 279) s_bcode(b, x - 256, 7); else s_bcode(b, 0xc0 + x - 280, 8);
}
static const uint16_t s_lb[29] = {3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258};
static const uint8_t s_le[29] = {0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0};
static const uint16_t s_db[30] = {1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577};
static const uint8_t s_de[30] = {0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13};
#define S_WIN 32768
#define S_NONE ((size_t)-1)
static size_t s_hash(const unsigned char* d, size_t i) { return (((size_t)d[i] << 10) ^ ((size_t)d[i + 1] << 5) ^ d[i + 2]) & 0x7fff; }
static void s_zlib(const unsigned char* d, size_t len, s_bits* b) {
  b->o = malloc(64); b->cap = 64; b->n = 0; b->acc = 0; b->bits = 0;
  b->o[b->n++] = 0x78; b->o[b->n++] = 0x01;
  s_bput(b, 1, 1); s_bput(b, 1, 2);
  size_t* head = malloc(sizeof(size_t) * 32768); size_t* prev = malloc(sizeof(size_t) * S_WIN);
  for (size_t k = 0; k < 32768; k++) head[k] = S_NONE;
  for (size_t k = 0; k < S_WIN; k++) prev[k] = S_NONE;
  size_t i = 0;
  while (i < len) {
    size_t bl = 0, bd = 0;
    if (i + 2 < len) {
      size_t j = head[s_hash(d, i)]; int chain = 0;
      while (j != S_NONE && i - j <= S_WIN && chain < 32) {
        size_t max = len - i < 258 ? len - i : 258, l = 0;
        while (l < max && d[j + l] == d[i + l]) l++;
        if (l > bl) { bl = l; bd = i - j; if (l == max) break; }
        size_t p = prev[j % S_WIN];
        if (p == S_NONE || p >= j) break;
        j = p; chain++;
      }
    }
    if (bl >= 3) {
      int k = 28; while (s_lb[k] > bl) k--;
      s_blit(b, 257 + k); s_bput(b, (uint32_t)(bl - s_lb[k]), s_le[k]);
      int q = 29; while (s_db[q] > bd) q--;
      s_bcode(b, q, 5); s_bput(b, (uint32_t)(bd - s_db[q]), s_de[q]);
      for (size_t k2 = 0; k2 < bl; k2++) { size_t ii = i + k2; if (ii + 2 < len) { size_t h = s_hash(d, ii); prev[ii % S_WIN] = head[h]; head[h] = ii; } }
      i += bl;
    } else {
      s_blit(b, d[i]);
      if (i + 2 < len) { size_t h = s_hash(d, i); prev[i % S_WIN] = head[h]; head[h] = i; }
      i++;
    }
  }
  s_blit(b, 256);
  if (b->bits > 0) { s_bput(b, 0, 8 - b->bits); }
  uint32_t s1 = 1, s2 = 0;
  for (size_t k = 0; k < len; k++) { s1 = (s1 + d[k]) % 65521; s2 = (s2 + s1) % 65521; }
  uint32_t ad = (s2 << 16) | s1;
  unsigned char t[4] = {ad >> 24, ad >> 16, ad >> 8, ad};
  for (int k = 0; k < 4; k++) s_bput(b, t[k], 8);
  free(head); free(prev);
}
static uint32_t s_crc(const unsigned char* k, const unsigned char* d, size_t n) {
  static uint32_t t[256]; static int made = 0;
  if (!made) { for (uint32_t i = 0; i < 256; i++) { uint32_t c = i; for (int j = 0; j < 8; j++) c = c & 1 ? 0xedb88320u ^ (c >> 1) : c >> 1; t[i] = c; } made = 1; }
  uint32_t c = 0xffffffffu;
  for (int i = 0; i < 4; i++) c = t[(c ^ k[i]) & 0xff] ^ (c >> 8);
  for (size_t i = 0; i < n; i++) c = t[(c ^ d[i]) & 0xff] ^ (c >> 8);
  return c ^ 0xffffffffu;
}
static void s_be32(FILE* f, uint32_t x) { fputc(x >> 24, f); fputc((x >> 16) & 255, f); fputc((x >> 8) & 255, f); fputc(x & 255, f); }
static void s_chunk(FILE* f, const char* k, const unsigned char* d, size_t n) {
  s_be32(f, (uint32_t)n); fwrite(k, 1, 4, f); if (n) fwrite(d, 1, n, f); s_be32(f, s_crc((const unsigned char*)k, d, n));
}
static void s_filter(int ft, const unsigned char* cur, const unsigned char* prev, size_t n, unsigned char* out) {
  for (size_t i = 0; i < n; i++) {
    int a = i >= 3 ? cur[i - 3] : 0, b = prev ? prev[i] : 0, c = (i >= 3 && prev) ? prev[i - 3] : 0, pr;
    switch (ft) {
      case 0: out[i] = cur[i]; break;
      case 1: out[i] = (unsigned char)(cur[i] - a); break;
      case 2: out[i] = (unsigned char)(cur[i] - b); break;
      case 3: out[i] = (unsigned char)(cur[i] - (a + b) / 2); break;
      default: { int p = a + b - c, pa = abs(p - a), pb = abs(p - b), pc = abs(p - c);
        pr = (pa <= pb && pa <= pc) ? a : (pb <= pc ? b : c); out[i] = (unsigned char)(cur[i] - pr); }
    }
  }
}
static int s_pxfile(const char* path) {
  s_cv_make();
  FILE* f = fopen(path, "wb");
  if (!f) return 0;
  size_t n = strlen(path), st = (size_t)s_cw * 3;
  int bmp = n >= 4 && s_ieq_end(path + n - 4, ".bmp");
  if (bmp) {
    size_t row = (st + 3) / 4 * 4, size = 54 + row * s_ch;
    unsigned char h[54] = {'B', 'M'};
    uint32_t v[] = {(uint32_t)size, 0, 54, 40, (uint32_t)s_cw, (uint32_t)s_ch};
    for (int i = 0; i < 6; i++) for (int j = 0; j < 4; j++) h[2 + i * 4 + j] = (v[i] >> (8 * j)) & 255;
    h[26] = 1; h[28] = 24;
    uint32_t w[] = {0, (uint32_t)(row * s_ch), 2835, 2835, 0, 0};
    for (int i = 0; i < 6; i++) for (int j = 0; j < 4; j++) h[30 + i * 4 + j] = (w[i] >> (8 * j)) & 255;
    fwrite(h, 1, 54, f);
    unsigned char* r = calloc(row, 1);
    for (int y = s_ch - 1; y >= 0; y--) {
      const unsigned char* s = s_cv + (size_t)y * st;
      for (int x = 0; x < s_cw; x++) { r[x * 3] = s[x * 3 + 2]; r[x * 3 + 1] = s[x * 3 + 1]; r[x * 3 + 2] = s[x * 3]; }
      fwrite(r, 1, row, f);
    }
    free(r);
  } else {
    unsigned char* raw = malloc((st + 1) * s_ch); unsigned char* cand = malloc(st ? st : 1);
    for (int y = 0; y < s_ch; y++) {
      const unsigned char* cur = s_cv + (size_t)y * st; const unsigned char* prev = y > 0 ? cur - st : NULL;
      uint64_t best = UINT64_MAX; int bf = 0;
      for (int ft = 0; ft < 5; ft++) {
        s_filter(ft, cur, prev, st, cand);
        uint64_t sum = 0; for (size_t i = 0; i < st; i++) { int v = (signed char)cand[i]; sum += v < 0 ? -v : v; }
        if (sum < best) { best = sum; bf = ft; }
      }
      s_filter(bf, cur, prev, st, raw + (size_t)y * (st + 1) + 1);
      raw[(size_t)y * (st + 1)] = (unsigned char)bf;
    }
    s_bits z; s_zlib(raw, (st + 1) * s_ch, &z);
    static const unsigned char sig[8] = {0x89, 'P', 'N', 'G', 0x0d, 0x0a, 0x1a, 0x0a};
    fwrite(sig, 1, 8, f);
    unsigned char ih[13] = {s_cw >> 24, s_cw >> 16, s_cw >> 8, s_cw, s_ch >> 24, s_ch >> 16, s_ch >> 8, s_ch, 8, 2, 0, 0, 0};
    s_chunk(f, "IHDR", ih, 13); s_chunk(f, "IDAT", z.o, z.n); s_chunk(f, "IEND", NULL, 0);
    free(z.o); free(raw); free(cand);
  }
  return fclose(f) == 0;
}
static int s_nums(const char* s, double* o, int max) {
  int n = 0; char* e;
  while (n < max) { double x = strtod(s, &e); if (e == s) break; o[n++] = x; s = e; }
  return n;
}
static Term s_pix(Env e, const char* op, const char* a, const char* b) {
  s_cv_make();
  double v[8] = {0};
  if (strcmp(op, "pxsize") == 0) {
    s_nums(a, v, 2);
    double w0 = v[0], h0 = v[1];
    int w = (w0 != w0 || w0 < 1) ? 1 : (w0 > 65535 ? 65535 : (int)s_floor(w0));
    int h = (h0 != h0 || h0 < 1) ? 1 : (h0 > 65535 ? 65535 : (int)s_floor(h0));
    if ((size_t)w * h > ((size_t)1 << 28)) {
      char m[128]; int k = snprintf(m, 128, "0#px: %d %d is more than 268435456 pixels", w, h);
      return io_str(e, m, k);
    }
    unsigned char* px = calloc((size_t)w * h * 3, 1);
    int hh = h < s_ch ? h : s_ch, ww = (w < s_cw ? w : s_cw) * 3;
    for (int y = 0; y < hh; y++) memcpy(px + (size_t)y * w * 3, s_cv + (size_t)y * s_cw * 3, ww);
    free(s_cv); s_cv = px; s_cw = w; s_ch = h;
  } else if (strcmp(op, "pxfile") == 0) {
    if (!s_pxfile(a)) return s_no(e, strerror(errno));
  } else if (strcmp(op, "pxfill") == 0) {
    s_nums(b, v, 3);
    unsigned char c[3] = {s_pb(v[0]), s_pb(v[1]), s_pb(v[2])};
    for (size_t i = 0; i < (size_t)s_cw * s_ch; i++) memcpy(s_cv + i * 3, c, 3);
  } else if (strcmp(op, "px") == 0) {
    s_nums(b, v, 5);
    s_pset(v[0], v[1], v[2], v[3], v[4]);
  } else if (strcmp(op, "pxrect") == 0) {
    s_nums(b, v, 7);
    int x0, x1, y0, y1; s_span(v[0], v[2], s_cw, &x0, &x1); s_span(v[1], v[3], s_ch, &y0, &y1);
    unsigned char c[3] = {s_pb(v[4]), s_pb(v[5]), s_pb(v[6])};
    for (int y = y0; y < y1; y++) for (int x = x0; x < x1; x++) memcpy(s_cv + ((size_t)y * s_cw + x) * 3, c, 3);
  } else if (strcmp(op, "pxget") == 0) {
    s_nums(b, v, 2);
    int xi, yi; double r = 1, g = 1, bb = 1;
    if (s_pat(v[0], s_cw, &xi) && s_pat(v[1], s_ch, &yi)) { unsigned char* p = s_cv + ((size_t)yi * s_cw + xi) * 3; r = p[0] + 1; g = p[1] + 1; bb = p[2] + 1; }
    char t[64]; int k = snprintf(t, 64, "%g %g %g", r, g, bb);
    return s_ok(e, t, k);
  } else if (strcmp(op, "pximg") == 0) {
    const char* s = b; size_t n = (size_t)s_cw * s_ch;
    for (int ch = 0; ch < 3; ch++) {
      size_t i = 0; char* end;
      while (*s && *s != '\n') {
        double x = strtod(s, &end);
        if (end == s) { while (*s && *s != ' ' && *s != '\n') s++; x = __builtin_nan(""); }
        else s = end;
        if (i < n) s_cv[i * 3 + ch] = s_pb(x);
        i++;
        while (*s == ' ') s++;
      }
      if (*s == '\n') s++;
    }
  } else if (strcmp(op, "pxshow") == 0) {
    /* a Bend program has no live view: one frame, and on */
    const char* m = "0 0 0 -1 -1 0\t\t";
    return s_ok(e, m, strlen(m));
  } else if (strcmp(op, "pxblit") == 0) {
    int n = s_nums(b, v, 4); const char* d = b;
    for (int k = 0; k < 4 && n == 4; k++) { while (*d == ' ') d++; while (*d && *d != ' ') d++; }
    while (*d == ' ') d++;
    int w = (int)v[2], h = (int)v[3];
    for (int j = 0; j < h; j++) for (int i = 0; i < w; i++) {
      size_t k = ((size_t)j * w + i) * 8;
      unsigned char q[4];
      for (int t = 0; t < 4; t++) q[t] = (unsigned char)(((d[k + 2 * t] - 'a') << 4) | (d[k + 2 * t + 1] - 'a'));
      if (q[3] == 1) s_pset(v[0] + i, v[1] + j, q[0] + 1.0, q[1] + 1.0, q[2] + 1.0);
    }
  }
  return s_ok(e, "", 0);
}

static Term s_ok(Env e, const char* p, size_t n) {
  char* t = malloc(n + 1);
  t[0] = '1';
  memcpy(t + 1, p, n);
  Term r = io_str(e, t, n + 1);
  free(t);
  return r;
}

static Term s_no(Env e, const char* m0) {
  char m[256];
  snprintf(m, sizeof m, "%s (os error %d)", m0, errno);
  size_t n = strlen(m);
  char* t = malloc(n + 1);
  t[0] = '0';
  memcpy(t + 1, m, n);
  Term r = io_str(e, t, n + 1);
  free(t);
  return r;
}

Term s_fx_run(Env e, Term* f, IoWork* w) {
  uint64_t n0 = 0, n1 = 0, n2 = 0;
  char* op = io_cstr(e, f[0], &n0);
  char* a = io_cstr(e, f[1], &n1);
  char* b = io_cstr(e, f[2], &n2);
  Term r;
  fflush(stdout);
  if (strncmp(op, "px", 2) == 0) {
    r = s_pix(e, op, a, b);
  } else if (strcmp(op, "r") == 0) {
    FILE* fp = fopen(a, "rb");
    if (!fp) { r = s_no(e, strerror(errno)); }
    else {
      size_t cap = 1 << 16, len = 0, k;
      char* buf = malloc(cap);
      while ((k = fread(buf + len, 1, cap - len, fp)) > 0) { len += k; if (len == cap) { cap *= 2; buf = realloc(buf, cap); } }
      fclose(fp);
      r = s_ok(e, buf, len);
      free(buf);
    }
  } else if (strcmp(op, "fo") == 0) {
    char* sep = strchr(b, 1);
    const char* mode = sep ? sep + 1 : "r";
    if (sep) *sep = 0;
    char m[8]; int k = 0;
    for (const char* c = mode; *c && k < 7; c++) if (*c != 'b') m[k++] = *c;
    m[k] = 0;
    const char* cm = strcmp(m, "r") == 0 ? "rb" : strcmp(m, "w") == 0 ? "wb" : strcmp(m, "a") == 0 ? "ab"
      : strcmp(m, "r+") == 0 ? "r+b" : strcmp(m, "w+") == 0 ? "w+b" : strcmp(m, "a+") == 0 ? "a+b" : NULL;
    if (!cm) {
      char t[64]; snprintf(t, 64, "0bad mode '%s'", mode); r = io_str(e, t, strlen(t));
    } else {
      FILE* fp = fopen(a, cm);
      if (!fp) r = s_no(e, strerror(errno));
      else {
        s_drop(b);
        int i = 0; while (i < S_FILES && s_files[i].name) i++;
        if (i == S_FILES) { fclose(fp); r = io_str(e, "0too many open files", 20); }
        else { s_files[i].name = strdup(b); s_files[i].fp = fp; s_files[i].eof = 0; r = s_ok(e, "", 0); }
      }
    }
  } else if (strcmp(op, "mv") == 0) {
    if (rename(a, b) != 0) r = s_no(e, strerror(errno)); else r = s_ok(e, "", 0);
  } else if (strcmp(op, "fc") == 0) {
    s_drop(a); r = s_ok(e, "", 0);
  } else if (strcmp(op, "feof") == 0) {
    int i = s_find(a); r = s_ok(e, i < 0 || s_files[i].eof ? "1" : "0", 1);
  } else if (op[0] == 'f' && op[1] != 0) {
    int i = s_find(a);
    if (i < 0) { r = io_str(e, "0no open file", 13); }
    else if (strcmp(op, "fw") == 0) {
      if (fwrite(b, 1, n2, s_files[i].fp) != n2) r = s_no(e, strerror(errno)); else { fflush(s_files[i].fp); r = s_ok(e, "", 0); }
    } else if (strcmp(op, "fat") == 0) {
      char* sep = strchr(b, 1);
      double off = atof(b);
      const char* data = sep ? sep + 1 : "";
      size_t dn = sep ? n2 - (size_t)(sep + 1 - b) : 0;
      if (fseek(s_files[i].fp, (long)off, SEEK_SET) != 0 || fwrite(data, 1, dn, s_files[i].fp) != dn) r = s_no(e, strerror(errno));
      else { fflush(s_files[i].fp); r = s_ok(e, "", 0); }
    } else if (strcmp(op, "fra") == 0) {
      double off = 0, len = 0; sscanf(b, "%lf %lf", &off, &len);
      size_t n = len > 0 ? (size_t)len : 0, got = 0;
      char* buf = malloc(n + 1);
      if (fseek(s_files[i].fp, (long)off, SEEK_SET) == 0) got = fread(buf, 1, n, s_files[i].fp);
      s_files[i].eof = got < n;
      r = s_ok(e, buf, got); free(buf);
    } else if (strcmp(op, "frl") == 0) {
      char* line = NULL; size_t cap = 0;
      ssize_t n = getline(&line, &cap, s_files[i].fp);
      if (n < 0) { s_files[i].eof = 1; r = s_ok(e, "", 0); }
      else {
        s_files[i].eof = 0;
        if (n > 0 && line[n - 1] == '\n') n--;
        if (n > 0 && line[n - 1] == '\r') n--;
        r = s_ok(e, line, n);
      }
      free(line);
    } else r = io_str(e, "0unknown effect", 15);
  } else if (strcmp(op, "ra") == 0) {
    double off = 0, len = 0;
    sscanf(b, "%lf %lf", &off, &len);
    FILE* fp = fopen(a, "rb");
    if (!fp) { r = s_no(e, strerror(errno)); }
    else {
      size_t n = len > 0 ? (size_t)len : 0;
      char* buf = malloc(n + 1);
      size_t got = 0;
      if (fseek(fp, (long)off, SEEK_SET) == 0) got = fread(buf, 1, n, fp);
      fclose(fp);
      r = s_ok(e, buf, got);
      free(buf);
    }
  } else if (strcmp(op, "w") == 0 || strcmp(op, "a") == 0) {
    FILE* fp = fopen(a, op[0] == 'w' ? "wb" : "ab");
    if (!fp) { r = s_no(e, strerror(errno)); }
    else { fwrite(b, 1, n2, fp); fclose(fp); r = s_ok(e, "", 0); }
  } else if (strcmp(op, "sh") == 0) {
    int p[2];
    if (pipe(p) != 0) { r = s_no(e, strerror(errno)); }
    else {
      pid_t pid = fork();
      if (pid == 0) {
        int nul = open("/dev/null", O_RDONLY);
        dup2(nul, 0); dup2(p[1], 1); close(p[0]); close(p[1]);
        execl("/bin/sh", "sh", "-c", a, (char*)NULL);
        _exit(127);
      }
      close(p[1]);
      size_t cap = 1 << 16, len = 0; ssize_t k;
      char* buf = malloc(cap + 32);
      int hdr = 0;
      while ((k = read(p[0], buf + 32 + len, cap - len)) > 0) { len += k; if (len == cap) { cap *= 2; buf = realloc(buf, cap + 32); } }
      close(p[0]);
      int st = 0; waitpid(pid, &st, 0);
      int rc = WIFEXITED(st) ? WEXITSTATUS(st) : -1;
      char head[32]; hdr = snprintf(head, 32, "%d\001", rc);
      memcpy(buf + 32 - hdr, head, hdr);
      r = s_ok(e, buf + 32 - hdr, len + hdr);
      free(buf);
    }
  } else if (strcmp(op, "pulled") == 0) {
    // the s files the program was built from, one "path\thash" a line: one changed stops it
    const char* p = a;
    while (*p) {
      const char* t = strchr(p, '\t'); if (!t) break;
      const char* n = strchr(t, '\n'); if (!n) n = t + strlen(t);
      char path[4096]; size_t k = (size_t)(t - p) < 4095 ? (size_t)(t - p) : 4095; memcpy(path, p, k); path[k] = 0;
      char want[32]; size_t w = (size_t)(n - t - 1) < 31 ? (size_t)(n - t - 1) : 31; memcpy(want, t + 1, w); want[w] = 0;
      FILE* fp = fopen(path, "rb");
      uint64_t h = 0xcbf29ce484222325ull; int c;
      if (fp) { while ((c = fgetc(fp)) != EOF) { h ^= (uint64_t)(unsigned char)c; h *= 0x100000001b3ull; } fclose(fp); }
      char got[32]; snprintf(got, 32, "%016llx", (unsigned long long)h);
      if (!fp || strcmp(got, want) != 0) { fprintf(stderr, "s: %s changed since this program was built; build it again with s3 bend\n", path); exit(1); }
      p = *n ? n + 1 : n;
    }
    r = s_ok(e, "", 0);
  } else if (strcmp(op, "chk") == 0) {
    FILE* fp = fopen(a, "rb");
    if (!fp) { r = s_no(e, strerror(errno)); }
    else {
      uint64_t h = 0xcbf29ce484222325ull; int c;
      while ((c = fgetc(fp)) != EOF) { h ^= (uint64_t)(unsigned char)c; h *= 0x100000001b3ull; }
      fclose(fp);
      char t[32]; snprintf(t, 32, "%016llx", (unsigned long long)h);
      if (strcmp(t, b) == 0) r = s_ok(e, "", 0);
      else { const char* m = "0changed since this program was built; build it again"; r = io_str(e, m, strlen(m)); }
    }
  } else if (strcmp(op, "pn") == 0) {
    s_seed_from(b);
    double x = (double)(s_next() >> 11) / 9007199254740992.0;
    char t[64]; int k = snprintf(t, 64, "%.17g", x);
    r = s_ok(e, t, k);
  } else if (strcmp(op, "ps") == 0) {
    static const char* az = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ";
    s_seed_from(b);
    char t[32];
    for (int i = 0; i < 32; i++) t[i] = az[s_next() % 52];
    r = s_ok(e, t, 32);
  } else {
    r = s_no(e, "unknown effect");
  }
  free(op); free(a); free(b);
  return r;
}

static void __attribute__((constructor)) s_fx_use(void) {
  io_eff(CID(S.fx), s_fx_run);
}
