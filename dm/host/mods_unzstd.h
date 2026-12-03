// A small zstd decoder (RFC 8878) for the mods' own size tables: a mod's System/Resource/*.rsizetable.zs carries the entries its new files need, and neither macOS, iOS nor the
// host links a zstd library. Whole frames into one buffer: raw, RLE and compressed blocks, Huffman and FSE, repeat offsets, concatenated and skippable frames. No dictionaries
// (a frame that names one is refused) and no checksum check (the RESTBL parse checks what it reads). Clear rather than fast: it reads its bitstreams one bit at a time, which
// is plenty for a table of a few MB. Header-only, tested by tests/t_mods.c against the zstd tool.
#pragma once
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

typedef struct { const uint8_t *d; int64_t pos, end; } unzstd_fbr;   // forward bitstream: bits [pos, end) of d, LSB first
typedef struct { const uint8_t *d; int64_t pos, end; } unzstd_bbr;    // backward bitstream: the next bits read are just below pos
typedef struct { uint8_t sym, bits; uint16_t next; } unzstd_fse;      // an FSE decoding state: its symbol, the bits to read, the base of the next state
typedef struct { uint8_t sym, bits; } unzstd_huf;

static inline int unzstd_hibit(uint32_t v) { return 31 - __builtin_clz(v); }
static inline uint64_t unzstd_bits(const uint8_t *d, int64_t lo, int nb, int64_t end) {   // bits [lo, lo+nb) of d; bits outside [0, end) read as 0
    uint64_t v = 0;
    for (int i = 0; i < nb; i++) { int64_t q = lo + i; if (q >= 0 && q < end && (d[q >> 3] >> (q & 7) & 1)) v |= 1ull << i; }
    return v;
}
static inline uint64_t unzstd_fread(unzstd_fbr *b, int nb) { uint64_t v = unzstd_bits(b->d, b->pos, nb, b->end); b->pos += nb; return v; }
static inline uint64_t unzstd_bread(unzstd_bbr *b, int nb) { b->pos -= nb; return unzstd_bits(b->d, b->pos, nb, b->end); }
static inline uint64_t unzstd_bpeek(const unzstd_bbr *b, int nb) { return unzstd_bits(b->d, b->pos - nb, nb, b->end); }
static inline int unzstd_binit(unzstd_bbr *b, const uint8_t *d, size_t n) {   // the stream's last byte holds a 1 above its last bits
    if (!n || !d[n - 1]) return 0;
    b->d = d; b->end = b->pos = (int64_t)(n - 1) * 8 + unzstd_hibit(d[n - 1]); return 1;
}

// An FSE table description (forward bits at p, at most n bytes): fills norm[0..*nsym-1], returns the bytes it took or 0
static size_t unzstd_ncount(const uint8_t *p, size_t n, int maxlog, int maxsym, int16_t *norm, int *nsym, int *log) {
    unzstd_fbr b = { p, 0, (int64_t)n * 8 };
    if (n < 1) return 0;
    int al = (int)unzstd_fread(&b, 4) + 5;
    if (al > maxlog) return 0;
    int remaining = (1 << al) + 1, threshold = 1 << al, nb = al + 1, s = 0;
    while (remaining > 1) {
        if (s > maxsym) return 0;
        int max = (2 * threshold - 1) - remaining, count;
        uint32_t low = (uint32_t)unzstd_bits(p, b.pos, nb - 1, b.end);
        if ((int)low < max) { count = (int)low; b.pos += nb - 1; }
        else { count = (int)unzstd_bits(p, b.pos, nb, b.end); if (count >= threshold) count -= max; b.pos += nb; }
        count--;
        remaining -= count < 0 ? -count : count;
        norm[s++] = (int16_t)count;
        if (!count) {   // zero-probability symbols follow, in 2-bit counts (3: more)
            for (;;) {
                int r = (int)unzstd_fread(&b, 2);
                for (int i = 0; i < r; i++) { if (s > maxsym) return 0; norm[s++] = 0; }
                if (r != 3) break;
            }
        }
        while (remaining < threshold) { nb--; threshold >>= 1; }
        if (b.pos > b.end) return 0;
    }
    if (remaining != 1) return 0;
    *nsym = s; *log = al;
    return (size_t)((b.pos + 7) / 8);
}
static int unzstd_fse_build(unzstd_fse *t, const int16_t *norm, int nsym, int al) {
    int size = 1 << al, high = size - 1; uint16_t next[256];
    for (int s = 0; s < nsym; s++) {
        if (norm[s] == -1) { t[high--].sym = (uint8_t)s; next[s] = 1; }
        else next[s] = (uint16_t)norm[s];
    }
    int step = (size >> 1) + (size >> 3) + 3, mask = size - 1, pos = 0;
    for (int s = 0; s < nsym; s++)
        for (int i = 0; i < norm[s]; i++) { t[pos].sym = (uint8_t)s; do pos = (pos + step) & mask; while (pos > high); }
    if (pos) return 0;
    for (int u = 0; u < size; u++) {
        uint32_t x = next[t[u].sym]++;
        int bits = al - unzstd_hibit(x);
        t[u].bits = (uint8_t)bits; t[u].next = (uint16_t)((x << bits) - (uint32_t)size);
    }
    return 1;
}

typedef struct {
    uint8_t *o; size_t n, cap, max, fstart;     // fstart: where the current frame's output starts (its matches reach no further back)
    unzstd_huf huf[1 << 11]; int huf_log;        // the last Huffman table (treeless literals reuse it)
    unzstd_fse ll[1 << 9], of[1 << 8], ml[1 << 9];
    int ll_log, of_log, ml_log, have_seq;         // the last sequence tables (repeat mode reuses them)
    uint32_t rep[3];
    uint8_t *lit;                                 // a block's literals (128 KiB at most)
} unzstd_ctx;

static int unzstd_grow(unzstd_ctx *c, size_t add) {
    if (add > c->max - c->n) return 0;
    if (c->n + add <= c->cap) return 1;
    size_t cap = c->cap ? c->cap : 1 << 16;
    while (cap < c->n + add) cap *= 2;
    if (cap > c->max) cap = c->max;
    uint8_t *o = realloc(c->o, cap); if (!o) return 0;
    c->o = o; c->cap = cap; return 1;
}

// Huffman weights → the decoding table. p: the tree description, n: bytes left; returns its length or 0
static size_t unzstd_huf_read(unzstd_ctx *c, const uint8_t *p, size_t n) {
    uint8_t w[256]; int nw = 0; size_t used;
    if (!n) return 0;
    if (p[0] < 128) {   // FSE-compressed weights
        size_t hc = p[0]; if (hc + 1 > n) return 0;
        int16_t norm[256]; int ns, al; unzstd_fse t[1 << 6];
        size_t k = unzstd_ncount(p + 1, hc, 6, 255, norm, &ns, &al);
        if (!k || k >= hc || !unzstd_fse_build(t, norm, ns, al)) return 0;
        unzstd_bbr b; if (!unzstd_binit(&b, p + 1 + k, hc - k)) return 0;
        uint32_t s1 = (uint32_t)unzstd_bread(&b, al), s2 = (uint32_t)unzstd_bread(&b, al);
        for (;;) {
            if (nw > 254) return 0;
            w[nw++] = t[s1].sym; s1 = t[s1].next + (uint32_t)unzstd_bread(&b, t[s1].bits);
            if (b.pos < 0) { w[nw++] = t[s2].sym; break; }
            if (nw > 254) return 0;
            w[nw++] = t[s2].sym; s2 = t[s2].next + (uint32_t)unzstd_bread(&b, t[s2].bits);
            if (b.pos < 0) { w[nw++] = t[s1].sym; break; }
        }
        used = 1 + hc;
    } else {            // 4-bit weights
        nw = p[0] - 127; used = 1 + (size_t)(nw + 1) / 2;
        if (used > n) return 0;
        for (int i = 0; i < nw; i++) w[i] = (uint8_t)(i & 1 ? p[1 + i / 2] & 15 : p[1 + i / 2] >> 4);
    }
    uint32_t total = 0;
    for (int i = 0; i < nw; i++) { if (w[i] > 11) return 0; if (w[i]) total += 1u << (w[i] - 1); }
    if (!total) return 0;
    int log = unzstd_hibit(total) + 1; uint32_t rest = (1u << log) - total;
    if (log > 11 || rest & (rest - 1) || nw > 255) return 0;
    w[nw++] = (uint8_t)(unzstd_hibit(rest) + 1);   // the last symbol's weight is what fills the tree
    uint32_t rank[13] = {0}, start = 0;
    for (int i = 0; i < nw; i++) rank[w[i]]++;
    for (int k = 1; k <= log; k++) { uint32_t cur = start; start += rank[k] << (k - 1); rank[k] = cur; }
    for (int i = 0; i < nw; i++) {
        if (!w[i]) continue;
        uint32_t len = 1u << (w[i] - 1);
        for (uint32_t j = 0; j < len; j++) { c->huf[rank[w[i]] + j].sym = (uint8_t)i; c->huf[rank[w[i]] + j].bits = (uint8_t)(log + 1 - w[i]); }
        rank[w[i]] += len;
    }
    c->huf_log = log;
    return used;
}
static int unzstd_huf_stream(const unzstd_ctx *c, const uint8_t *p, size_t n, uint8_t *out, size_t cnt) {
    unzstd_bbr b; if (!unzstd_binit(&b, p, n)) return 0;
    for (size_t i = 0; i < cnt; i++) {
        const unzstd_huf *e = &c->huf[unzstd_bpeek(&b, c->huf_log)];
        out[i] = e->sym; b.pos -= e->bits;
    }
    return b.pos == 0;
}

static const uint32_t unzstd_ll_base[36] = { 0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15, 16,18,20,22,24,28,32,40,48,64,128,256,512,1024,2048,4096,8192,16384,32768,65536 };
static const uint8_t  unzstd_ll_bits[36] = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0, 1,1,1,1,2,2,3,3,4,6,7,8,9,10,11,12,13,14,15,16 };
static const uint32_t unzstd_ml_base[53] = { 3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,
                                             35,37,39,41,43,47,51,59,67,83,99,131,259,515,1027,2051,4099,8195,16387,32771,65539 };
static const uint8_t  unzstd_ml_bits[53] = { 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0, 1,1,1,1,2,2,3,3,4,4,5,7,8,9,10,11,12,13,14,15,16 };
static const int16_t unzstd_ll_def[36] = { 4,3,2,2,2,2,2,2,2,2,2,2,2,1,1,1,2,2,2,2,2,2,2,2,2,3,2,1,1,1,1,1,-1,-1,-1,-1 };
static const int16_t unzstd_ml_def[53] = { 1,4,3,2,2,2,2,2,2,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,-1,-1,-1,-1,-1,-1,-1 };
static const int16_t unzstd_of_def[29] = { 1,1,1,1,1,1,2,2,2,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,-1,-1,-1,-1,-1 };

// One sequence table by its mode (0 predefined, 1 RLE, 2 FSE, 3 repeat). Returns the bytes it took, or -1
static long unzstd_seq_table(unzstd_fse *t, int *log, int mode, const uint8_t *p, size_t n, const int16_t *def, int ndef, int deflog, int maxlog, int maxsym, int have) {
    if (mode == 0) return unzstd_fse_build(t, def, ndef, deflog) ? (*log = deflog, 0) : -1;
    if (mode == 1) { if (!n || p[0] > maxsym) return -1; t[0].sym = p[0]; t[0].bits = 0; t[0].next = 0; *log = 0; return 1; }
    if (mode == 2) {
        int16_t norm[256]; int ns, al;
        size_t k = unzstd_ncount(p, n, maxlog, maxsym, norm, &ns, &al);
        if (!k || !unzstd_fse_build(t, norm, ns, al)) return -1;
        *log = al; return (long)k;
    }
    return have ? 0 : -1;
}

static int unzstd_block(unzstd_ctx *c, const uint8_t *p, size_t n) {
    if (n < 1) return 0;
    // literals
    int lt = p[0] & 3, sf = (p[0] >> 2) & 3; size_t regen, comp = 0, hl;
    if (lt < 2) {
        if (!(sf & 1)) { hl = 1; regen = p[0] >> 3; }
        else if (sf == 1) { hl = 2; if (n < 2) return 0; regen = (p[0] >> 4) | (size_t)p[1] << 4; }
        else { hl = 3; if (n < 3) return 0; regen = (p[0] >> 4) | (size_t)p[1] << 4 | (size_t)p[2] << 12; }
    } else {
        hl = sf < 2 ? 3 : sf == 2 ? 4 : 5; if (n < hl) return 0;
        uint64_t v = 0; for (size_t i = 0; i < hl; i++) v |= (uint64_t)p[i] << (8 * i);
        int bits = sf < 2 ? 10 : sf == 2 ? 14 : 18;
        regen = (size_t)(v >> 4) & ((1u << bits) - 1); comp = (size_t)(v >> (4 + bits)) & ((1u << bits) - 1);
    }
    if (regen > 131072) return 0;
    const uint8_t *lit = c->lit; size_t off = hl;
    if (lt == 0) { if (off + regen > n) return 0; lit = p + off; off += regen; }
    else if (lt == 1) { if (off + 1 > n) return 0; memset(c->lit, p[off], regen); off += 1; }
    else {
        if (off + comp > n) return 0;
        const uint8_t *q = p + off; size_t qn = comp;
        if (lt == 2) { size_t k = unzstd_huf_read(c, q, qn); if (!k || k > qn) return 0; q += k; qn -= k; }
        else if (!c->huf_log) return 0;
        if (sf == 0) { if (!unzstd_huf_stream(c, q, qn, c->lit, regen)) return 0; }
        else {
            if (qn < 6) return 0;
            size_t s1 = q[0] | (size_t)q[1] << 8, s2 = q[2] | (size_t)q[3] << 8, s3 = q[4] | (size_t)q[5] << 8, seg = (regen + 3) / 4;
            if (6 + s1 + s2 + s3 > qn || 3 * seg > regen) return 0;
            const uint8_t *r = q + 6; size_t s4 = qn - 6 - s1 - s2 - s3;
            if (!unzstd_huf_stream(c, r, s1, c->lit, seg) || !unzstd_huf_stream(c, r + s1, s2, c->lit + seg, seg) ||
                !unzstd_huf_stream(c, r + s1 + s2, s3, c->lit + 2 * seg, seg) || !unzstd_huf_stream(c, r + s1 + s2 + s3, s4, c->lit + 3 * seg, regen - 3 * seg)) return 0;
        }
        off += comp;
    }
    // sequences
    if (off >= n) return 0;
    size_t nseq = p[off++];
    if (nseq >= 128) {
        if (nseq == 255) { if (off + 2 > n) return 0; nseq = p[off] + ((size_t)p[off + 1] << 8) + 0x7F00; off += 2; }
        else { if (off + 1 > n) return 0; nseq = ((nseq - 128) << 8) + p[off]; off += 1; }
    }
    size_t li = 0;
    if (nseq) {
        if (off >= n) return 0;
        int modes = p[off++];
        if (modes & 3) return 0;
        long k;
        if ((k = unzstd_seq_table(c->ll, &c->ll_log, modes >> 6, p + off, n - off, unzstd_ll_def, 36, 6, 9, 35, c->have_seq)) < 0) return 0; off += (size_t)k;
        if ((k = unzstd_seq_table(c->of, &c->of_log, (modes >> 4) & 3, p + off, n - off, unzstd_of_def, 29, 5, 8, 31, c->have_seq)) < 0) return 0; off += (size_t)k;
        if ((k = unzstd_seq_table(c->ml, &c->ml_log, (modes >> 2) & 3, p + off, n - off, unzstd_ml_def, 53, 6, 9, 52, c->have_seq)) < 0) return 0; off += (size_t)k;
        c->have_seq = 1;
        unzstd_bbr b; if (off > n || !unzstd_binit(&b, p + off, n - off)) return 0;
        uint32_t sl = (uint32_t)unzstd_bread(&b, c->ll_log), so = (uint32_t)unzstd_bread(&b, c->of_log), sm = (uint32_t)unzstd_bread(&b, c->ml_log);
        for (size_t i = 0; i < nseq; i++) {
            int lc = c->ll[sl].sym, oc = c->of[so].sym, mc = c->ml[sm].sym;
            if (oc > 31) return 0;
            uint32_t ov = (1u << oc) + (uint32_t)unzstd_bread(&b, oc);
            uint32_t ml = unzstd_ml_base[mc] + (uint32_t)unzstd_bread(&b, unzstd_ml_bits[mc]);
            uint32_t ll = unzstd_ll_base[lc] + (uint32_t)unzstd_bread(&b, unzstd_ll_bits[lc]);
            uint32_t o;
            if (ov > 3) { o = ov - 3; c->rep[2] = c->rep[1]; c->rep[1] = c->rep[0]; c->rep[0] = o; }
            else {
                int idx = (int)ov - 1 + (ll == 0);
                if (!idx) o = c->rep[0];
                else { o = idx == 3 ? c->rep[0] - 1 : c->rep[idx]; if (idx >= 2) c->rep[2] = c->rep[1]; c->rep[1] = c->rep[0]; c->rep[0] = o; }
            }
            if (ll > regen - li || !o || o > c->n - c->fstart + ll || !unzstd_grow(c, (size_t)ll + ml)) return 0;
            memcpy(c->o + c->n, lit + li, ll); c->n += ll; li += ll;
            for (uint32_t j = 0; j < ml; j++, c->n++) c->o[c->n] = c->o[c->n - o];   // byte by byte: the match may overlap what it writes
            if (i + 1 < nseq) {
                sl = c->ll[sl].next + (uint32_t)unzstd_bread(&b, c->ll[sl].bits);
                sm = c->ml[sm].next + (uint32_t)unzstd_bread(&b, c->ml[sm].bits);
                so = c->of[so].next + (uint32_t)unzstd_bread(&b, c->of[so].bits);
            }
            if (b.pos < 0) return 0;
        }
        if (b.pos != 0) return 0;
    } else if (off != n) return 0;
    if (!unzstd_grow(c, regen - li)) return 0;
    memcpy(c->o + c->n, lit + li, regen - li); c->n += regen - li;
    return 1;
}

// Decodes the zstd frames in src (n bytes) into a malloc'd buffer of at most max bytes. Returns it (*out_n its length), or NULL: not zstd, a dictionary, damaged, too big
static uint8_t *unzstd(const uint8_t *src, size_t n, size_t max, size_t *out_n) {
    unzstd_ctx *c = calloc(1, sizeof *c);
    if (!c || !(c->lit = malloc(131072))) { if (c) free(c); return NULL; }
    c->max = max;
    size_t p = 0; int ok = n >= 4, frames = 0;
    while (ok && p < n) {
        if (n - p < 4) { ok = 0; break; }
        uint32_t magic = (uint32_t)src[p] | (uint32_t)src[p + 1] << 8 | (uint32_t)src[p + 2] << 16 | (uint32_t)src[p + 3] << 24;
        if ((magic & 0xFFFFFFF0u) == 0x184D2A50u) {   // a skippable frame
            if (n - p < 8) { ok = 0; break; }
            size_t sz = (size_t)src[p + 4] | (size_t)src[p + 5] << 8 | (size_t)src[p + 6] << 16 | (size_t)src[p + 7] << 24;
            if (sz > n - p - 8) { ok = 0; break; }
            p += 8 + sz; continue;
        }
        if (magic != 0xFD2FB528u || n - p < 5) { ok = 0; break; }
        uint8_t fd = src[p + 4]; p += 5;
        int fcs = fd >> 6, single = (fd >> 5) & 1, check = (fd >> 2) & 1, did = fd & 3;
        if (fd & 0x08) { ok = 0; break; }
        size_t dl = did == 3 ? 4 : (size_t)did, fl = fcs == 0 ? (size_t)single : fcs == 1 ? 2 : fcs == 2 ? 4 : 8;
        if (n - p < (size_t)!single + dl + fl) { ok = 0; break; }
        p += !single;
        uint32_t dict = 0; for (size_t i = 0; i < dl; i++) dict |= (uint32_t)src[p + i] << (8 * i);
        if (dict) { ok = 0; break; }
        p += dl;
        uint64_t size = 0; for (size_t i = 0; i < fl; i++) size |= (uint64_t)src[p + i] << (8 * i);
        if (fl == 2) size += 256;
        p += fl;
        size_t start = c->fstart = c->n;
        c->rep[0] = 1; c->rep[1] = 4; c->rep[2] = 8; c->huf_log = 0; c->have_seq = 0;
        for (int last = 0; ok && !last;) {
            if (n - p < 3) { ok = 0; break; }
            uint32_t bh = (uint32_t)src[p] | (uint32_t)src[p + 1] << 8 | (uint32_t)src[p + 2] << 16; p += 3;
            last = bh & 1; int type = (bh >> 1) & 3; size_t bs = bh >> 3;
            if (type == 1) {
                if (p >= n || bs > 131072 || !unzstd_grow(c, bs)) { ok = 0; break; }
                memset(c->o + c->n, src[p], bs); c->n += bs; p += 1;
            } else {
                if (bs > n - p || bs > 131072 || type == 3) { ok = 0; break; }
                if (type == 0) { if (!unzstd_grow(c, bs)) { ok = 0; break; } memcpy(c->o + c->n, src + p, bs); c->n += bs; }
                else if (!unzstd_block(c, src + p, bs)) { ok = 0; break; }
                p += bs;
            }
        }
        if (!ok) break;
        if (fl && c->n - start != size) { ok = 0; break; }
        if (check) { if (n - p < 4) { ok = 0; break; } p += 4; }
        frames++;
    }
    free(c->lit);
    uint8_t *o = c->o; size_t on = c->n; free(c);
    if (!ok || !frames) { free(o); return NULL; }
    if (!o) o = malloc(1);
    *out_n = on; return o;
}
