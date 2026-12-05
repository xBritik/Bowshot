// The game's button pictures with the keys it is played with (Mac, Keyboard and mouse): a copy of the archive of button textures and of the font, with the key of each action drawn
// in. Packing wrote the library (scripts/oot_pad_overlay.py build_keys_library, Resources/dm/overlay_keys): the archive as the game has it (a zstd frame of raw blocks, so a texture is
// found by position), the font with a fixed slot for each button's glyph, and the swizzled bytes and the glyph of every key. Here the bytes of the keys of the player's map are written
// over the slots of a copy (cloned: only the pages written take space), and the result is a romfs folder the rom mount serves as a mod does (hle_fs.c: its size table entry for the
// font, which grew, is raised there). Nothing is drawn, compressed or decoded at launch. Header-only; the caller names the key of each action as the library does (keys_label).
#pragma once
#include <copyfile.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/clonefile.h>
#include <sys/stat.h>
#include <unistd.h>

#define KI_ACTS 10   // A B X Y L R ZL ZR PLUS MINUS: the order of the library's glyph slots
static const char *const ki_act_names[KI_ACTS] = {"A", "B", "X", "Y", "L", "R", "ZL", "ZR", "PLUS", "MINUS"};
#define KI_BLOCK 131072u   // zstd_raw_frame: the blocks of the frame, each with a 3 byte header after the 13 byte frame header

typedef struct { int act; long libpos, off, size; } ki_tex;
typedef struct { int act; long off; } ki_glyph;
typedef struct {
    char bntx[256], bfotf[256]; long slot, font_len, texlib; ki_tex tex[16]; int ntex; ki_glyph glyph[KI_ACTS]; int nglyph; int ok;
} ki_slots;

static uint8_t *ki_read(const char *path, size_t *n) {
    FILE *f = fopen(path, "rb"); if (!f) return NULL;
    fseek(f, 0, SEEK_END); long len = ftell(f); fseek(f, 0, SEEK_SET);
    uint8_t *b = malloc(len ? (size_t)len : 1);
    if (!b || fread(b, 1, (size_t)len, f) != (size_t)len) { fclose(f); free(b); return NULL; }
    fclose(f); *n = (size_t)len; return b;
}
static int ki_act_of(const char *s) { for (int i = 0; i < KI_ACTS; i++) if (!strcmp(s, ki_act_names[i])) return i; return -1; }
static ki_slots ki_parse_slots(const char *dir) {
    ki_slots s = {0}; char p[1024]; snprintf(p, sizeof p, "%s/slots.tsv", dir);
    FILE *f = fopen(p, "r"); if (!f) return s;
    char line[1024];
    while (fgets(line, sizeof line, f)) {
        char *tab[6] = {0}; int n = 0; char *c = line; line[strcspn(line, "\r\n")] = 0;
        for (tab[n++] = c; n < 6 && (c = strchr(c, '\t')); tab[n++] = ++c) *c = 0;   // each tab ends a field, the next starts after it
        if (!strcmp(tab[0], "paths") && n >= 3) { strlcpy(s.bntx, tab[1], sizeof s.bntx); strlcpy(s.bfotf, tab[2], sizeof s.bfotf); }
        else if (!strcmp(tab[0], "font") && n >= 4) { s.slot = atol(tab[2]); s.font_len = atol(tab[3]); }
        else if (!strcmp(tab[0], "texlib") && n >= 2) s.texlib = atol(tab[1]);
        else if (!strcmp(tab[0], "tex") && n >= 5 && s.ntex < 16) s.tex[s.ntex++] = (ki_tex){ki_act_of(tab[1]), atol(tab[2]), atol(tab[3]), atol(tab[4])};
        else if (!strcmp(tab[0], "glyph") && n >= 4 && s.nglyph < KI_ACTS) s.glyph[s.nglyph++] = (ki_glyph){ki_act_of(tab[1]), atol(tab[3])};
    }
    fclose(f);
    s.ok = s.bntx[0] && s.bfotf[0] && s.slot > 0 && s.texlib > 0 && s.ntex > 0 && s.nglyph == KI_ACTS;
    return s;
}
static int ki_mkdirs(const char *path) {   // mkdir -p of the folder part of a file path
    char b[1024]; strlcpy(b, path, sizeof b);
    for (char *p = b + 1; *p; p++) if (*p == '/') { *p = 0; mkdir(b, 0755); *p = '/'; }
    return 0;
}
// Writes n bytes at a position of the frame's content: across blocks, each with its header
static int ki_frame_write(int fd, long pos, const uint8_t *d, long n) {
    while (n > 0) {
        long blk = pos / KI_BLOCK, within = pos % KI_BLOCK, take = KI_BLOCK - within < n ? KI_BLOCK - within : n;
        if (pwrite(fd, d, (size_t)take, 13 + blk * (long)(KI_BLOCK + 3) + 3 + within) != take) return -1;
        pos += take; d += take; n -= take;
    }
    return 0;
}
static uint64_t ki_hash(uint64_t h, const void *p, size_t n) { const uint8_t *b = p; for (size_t i = 0; i < n; i++) h = (h ^ b[i]) * 1099511628211ull; return h; }

// The folder `out` becomes a romfs with the archive and the font for these keys (label[act]: the key's name, NULL or unknown: the Switch's picture stays). 1: it is there (made now or
// already for these keys), 0: not (no library, or it could not be written), with `why` saying
static int kbd_icons_build(const char *lib, const char *out, const char *const label[KI_ACTS], int with_font, char *why, size_t whyn) {
    ki_slots s = ki_parse_slots(lib);
    if (!s.ok) { snprintf(why, whyn, "no key library in %s", lib); return 0; }
    char p[1024]; size_t ln = 0;
    snprintf(p, sizeof p, "%s/labels.tsv", lib); uint8_t *lt = ki_read(p, &ln);
    if (!lt) { snprintf(why, whyn, "no labels.tsv"); return 0; }
    char **names = NULL; int nl = 0;
    for (size_t i = 0; i < ln;) {   // one name per line
        size_t e = i; while (e < ln && lt[e] != '\n') e++;
        names = realloc(names, (size_t)(nl + 1) * sizeof *names); names[nl] = strndup((char *)lt + i, e - i); nl++; i = e + 1;
    }
    int idx[KI_ACTS]; uint64_t h = 1469598103934665603ull;
    for (int a = 0; a < KI_ACTS; a++) {
        idx[a] = -1;
        for (int i = 0; label[a] && i < nl; i++) if (!strcmp(names[i], label[a])) { idx[a] = i; break; }
        h = ki_hash(h, &idx[a], sizeof idx[a]);
    }
    h = ki_hash(h, &with_font, sizeof with_font);
    struct stat st; snprintf(p, sizeof p, "%s/tex.lib", lib); if (!stat(p, &st)) { h = ki_hash(h, &st.st_size, sizeof st.st_size); h = ki_hash(h, &st.st_mtimespec.tv_sec, sizeof st.st_mtimespec.tv_sec); }
    char stampf[1024], stamp[64], old[64] = {0}; snprintf(stampf, sizeof stampf, "%s/.keys", out); snprintf(stamp, sizeof stamp, "%016llx", (unsigned long long)h);
    { FILE *f = fopen(stampf, "r"); if (f) { if (fgets(old, sizeof old, f)) old[strcspn(old, "\n")] = 0; fclose(f); } }
    char outb[1024], outf[1024], tb[1100], tf[1100]; snprintf(outb, sizeof outb, "%s/%s", out, s.bntx); snprintf(outf, sizeof outf, "%s/%s", out, s.bfotf);
    snprintf(tb, sizeof tb, "%s.new", outb); snprintf(tf, sizeof tf, "%s.new", outf);   // made beside the files and renamed over them at the end: a read of the game in between sees the old pair or the new one, never half
    int fresh = !strcmp(old, stamp) && !stat(outb, &st);
    int rc = 1;
    if (!fresh) {
        char base[1024]; snprintf(base, sizeof base, "%s/common.bntx.zs", lib);
        ki_mkdirs(outb); ki_mkdirs(outf); unlink(tb); unlink(tf);
        if (clonefile(base, tb, 0) && copyfile(base, tb, NULL, COPYFILE_DATA | COPYFILE_CLONE)) { snprintf(why, whyn, "cannot copy the archive to %s", tb); rc = 0; }
        int fd = rc ? open(tb, O_WRONLY) : -1;
        if (fd < 0) rc = 0;
        FILE *tl = fopen((snprintf(p, sizeof p, "%s/tex.lib", lib), p), "rb");
        for (int i = 0; rc && i < s.ntex; i++) {
            int a = s.tex[i].act; if (a < 0 || a == 8 || idx[a] < 0 || !tl) continue;   // PLUS (8): ActionGuidePlus_00 is the bare + the game puts between two buttons of a combo, not the + button (that one is the font's glyph): it stays as it is, also in a library made before this was known
            uint8_t *buf = malloc((size_t)s.tex[i].size);
            if (fseek(tl, (long)idx[a] * s.texlib + s.tex[i].libpos, SEEK_SET) || fread(buf, 1, (size_t)s.tex[i].size, tl) != (size_t)s.tex[i].size || ki_frame_write(fd, s.tex[i].off, buf, s.tex[i].size)) { snprintf(why, whyn, "cannot write a texture"); rc = 0; }
            free(buf);
        }
        if (tl) fclose(tl);
        if (fd >= 0) close(fd);
        if (rc && with_font) {
            size_t bn = 0, fn = 0; snprintf(p, sizeof p, "%s/bfotf_base.bin", lib); uint8_t *font = ki_read(p, &bn);
            snprintf(p, sizeof p, "%s/font.lib", lib); uint8_t *fl = ki_read(p, &fn);
            if (!font || !fl || (long)bn != s.font_len) { snprintf(why, whyn, "no font base"); rc = 0; }
            for (int g = 0; rc && g < s.nglyph; g++) {
                int a = s.glyph[g].act; if (a < 0 || idx[a] < 0) continue;
                long at = ((long)idx[a] * KI_ACTS + g) * s.slot;
                if ((size_t)(at + s.slot) > fn) { rc = 0; break; }
                memcpy(font + s.glyph[g].off, fl + at, (size_t)s.slot);
            }
            if (rc) {
                static const uint8_t key[4] = {0xA6, 0x01, 0x85, 0x02};
                for (size_t i = 0; i < bn; i++) font[i] ^= key[i & 3];   // the game's font is kept xor-ed with these four bytes
                FILE *o = fopen(tf, "wb");
                uint8_t hdr[13] = {0x28, 0xb5, 0x2f, 0xfd, 0xe0}; for (int i = 0; i < 8; i++) hdr[5 + i] = (uint8_t)((uint64_t)bn >> (8 * i));
                if (!o) { snprintf(why, whyn, "cannot write the font"); rc = 0; }
                else {
                    fwrite(hdr, 1, 13, o);
                    for (size_t i = 0; i < bn; i += KI_BLOCK) {
                        size_t c = bn - i < KI_BLOCK ? bn - i : KI_BLOCK; uint32_t bh = (uint32_t)(c << 3) | (i + KI_BLOCK >= bn ? 1u : 0u);
                        uint8_t b3[3] = {(uint8_t)bh, (uint8_t)(bh >> 8), (uint8_t)(bh >> 16)}; fwrite(b3, 1, 3, o); fwrite(font + i, 1, c, o);
                    }
                    fclose(o);
                }
            }
            free(font); free(fl);
        }
        if (rc && rename(tb, outb)) { snprintf(why, whyn, "cannot put the archive in place"); rc = 0; }
        if (rc) { if (with_font) { if (rename(tf, outf)) { snprintf(why, whyn, "cannot put the font in place"); rc = 0; } } else unlink(outf); }
        if (rc) { FILE *f = fopen(stampf, "w"); if (f) { fprintf(f, "%s\n", stamp); fclose(f); } }
        else { unlink(tb); unlink(tf); }
    }
    for (int i = 0; i < nl; i++) free(names[i]);
    free(names); free(lt);
    return rc;
}
