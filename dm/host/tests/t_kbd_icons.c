// SPDX-License-Identifier: MIT
// kbd_icons.h: the romfs folder with the button textures and the font for the keys of a map, made from a library (here a small synthetic one with the layout scripts/oot_pad_overlay.py writes)
#include "kbd_icons.h"
#include <assert.h>
#include <dirent.h>

static int g_fail, g_n;
#define CHECK(c, msg) do { g_n++; if (!(c)) { g_fail++; printf("FAIL: %s\n", msg); } } while (0)

static void put(const char *dir, const char *name, const void *d, size_t n) {
    char p[1024]; snprintf(p, sizeof p, "%s/%s", dir, name);
    FILE *f = fopen(p, "wb"); assert(f); fwrite(d, 1, n, f); fclose(f);
}
static uint8_t *get(const char *path, size_t *n) { return ki_read(path, n); }
static int has(const char *dir, const char *name) { char p[1024]; snprintf(p, sizeof p, "%s/%s", dir, name); struct stat st; return !stat(p, &st); }

int main(void) {
    char root[256]; snprintf(root, sizeof root, "%s/t_kbd_icons.XXXXXX", getenv("TMPDIR") ? getenv("TMPDIR") : "/tmp");
    if (!mkdtemp(root)) return 1;
    char lib[300], out[300]; snprintf(lib, sizeof lib, "%s/lib", root); snprintf(out, sizeof out, "%s/out", root); mkdir(lib, 0755);
    // two keys (W, Q), one texture slot per button action A and L (16 bytes each), a font of 64 bytes whose ten glyph slots are 4 bytes
    const char *slots = "paths\tUI/a.bntx.zs\tFont/f.bfotf.zs\nfont\t10\t4\t64\ntex\tA\t0\t8\t16\ntex\tL\t16\t40\t16\ntexlib\t32\n"
                        "glyph\tA\t0\t0\nglyph\tB\t1\t4\nglyph\tX\t2\t8\nglyph\tY\t3\t12\nglyph\tL\t4\t16\nglyph\tR\t5\t20\nglyph\tZL\t6\t24\nglyph\tZR\t7\t28\nglyph\tPLUS\t8\t32\nglyph\tMINUS\t9\t36\n";
    put(lib, "slots.tsv", slots, strlen(slots)); put(lib, "labels.tsv", "W\nQ\n", 4);
    uint8_t texlib[64], fontlib[2 * 10 * 4], base[64], arch[64];
    for (int i = 0; i < 64; i++) { texlib[i] = (uint8_t)(0x10 + i); base[i] = (uint8_t)i; arch[i] = 0xEE; }
    for (int i = 0; i < 80; i++) fontlib[i] = (uint8_t)(0xA0 + i);
    put(lib, "tex.lib", texlib, sizeof texlib); put(lib, "font.lib", fontlib, sizeof fontlib); put(lib, "bfotf_base.bin", base, sizeof base);
    uint8_t frame[13 + 3 + 64] = {0x28, 0xb5, 0x2f, 0xfd, 0xe0, 64}; uint32_t bh = (64u << 3) | 1u; frame[13] = (uint8_t)bh; frame[14] = (uint8_t)(bh >> 8); frame[15] = (uint8_t)(bh >> 16); memcpy(frame + 16, arch, 64);
    put(lib, "common.bntx.zs", frame, sizeof frame);

    const char *lab[KI_ACTS] = {"Q", NULL, NULL, NULL, "W", NULL, NULL, NULL, NULL, "nothing"};   // A=Q, L=W, the rest keep the Switch's picture (NULL, or a key the library does not have)
    char why[256] = "";
    CHECK(kbd_icons_build(lib, out, lab, 1, why, sizeof why) == 1, "the folder is made");
    char p[600]; size_t n = 0;
    snprintf(p, sizeof p, "%s/UI/a.bntx.zs", out); uint8_t *b = get(p, &n);
    CHECK(b && n == sizeof frame, "the archive keeps its size");
    if (b && n == sizeof frame) {
        CHECK(!memcmp(b + 16 + 8, texlib + 1 * 32 + 0, 16), "button A holds the picture of key Q");
        CHECK(!memcmp(b + 16 + 40, texlib + 0 * 32 + 16, 16), "button L holds the picture of key W");
        CHECK(b[16] == 0xEE && b[16 + 24] == 0xEE && b[16 + 56] == 0xEE, "the other bytes are the archive's");
    }
    free(b);
    snprintf(p, sizeof p, "%s/Font/f.bfotf.zs", out); b = get(p, &n);
    CHECK(b && n == 13 + 3 + 64, "the font is a frame of raw blocks");
    if (b && n == 13 + 3 + 64) {
        static const uint8_t key[4] = {0xA6, 0x01, 0x85, 0x02}; uint8_t x[64];
        for (int i = 0; i < 64; i++) x[i] = b[16 + i] ^ key[i & 3];
        CHECK(!memcmp(x + 0, fontlib + (1 * 10 + 0) * 4, 4), "glyph A holds the key Q's");
        CHECK(!memcmp(x + 16, fontlib + (0 * 10 + 4) * 4, 4), "glyph L holds the key W's");
        CHECK(x[4] == 4 && x[36] == 36, "a glyph with no key keeps the original");
    }
    free(b);
    CHECK(!has(out, "UI/a.bntx.zs.new") && !has(out, "Font/f.bfotf.zs.new"), "no temporary file is left");
    struct stat s1, s2; snprintf(p, sizeof p, "%s/UI/a.bntx.zs", out); stat(p, &s1);
    CHECK(kbd_icons_build(lib, out, lab, 1, why, sizeof why) == 1, "the same keys again");
    stat(p, &s2); CHECK(s1.st_ino == s2.st_ino, "the same keys leave the files as they are");
    lab[0] = "W";
    CHECK(kbd_icons_build(lib, out, lab, 0, why, sizeof why) == 1, "other keys, without the font");
    snprintf(p, sizeof p, "%s/UI/a.bntx.zs", out); b = get(p, &n);
    CHECK(b && !memcmp(b + 16 + 8, texlib + 0 * 32 + 0, 16), "button A now holds the picture of key W");
    free(b);
    CHECK(!has(out, "Font/f.bfotf.zs"), "without the font there is none");
    CHECK(kbd_icons_build(root, out, lab, 1, why, sizeof why) == 0 && why[0], "no library: refused, and it says why");
    printf("kbd icons: %d checks, %d failed\n", g_n, g_fail);
    char cmd[400]; snprintf(cmd, sizeof cmd, "rm -rf '%s'", root); (void)!system(cmd);
    return g_fail != 0;
}
