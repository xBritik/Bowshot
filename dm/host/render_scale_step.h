// Bowshot: the stops of the render scale that ⌘= and ⌘- walk while the game runs (loader.c dm_render_scale_step_dyn). The slider's own steps come first, 0 (the smallest) to n (the top,
// Native), and a game whose dynamic-resolution stub reads state +0x40 has one more stop past them: Dynamic, the top size with the game's own dynamic resolution on. A step down from
// Dynamic is Native, and a step up from Native is Dynamic. Dynamic is on only at the top, so stepping below the top turns it off. Kept apart from the loader so a test can walk it.
#ifndef DM_RENDER_SCALE_STEP_H
#define DM_RENDER_SCALE_STEP_H

typedef struct { int k; int dynamic; } rs_stop;   // k: the slider's step (n at the top and at Dynamic), dynamic: 1 at the Dynamic stop

// n: the top step; capable: the game has a dynamic-resolution stub; k, dyn: where the game is now (dyn counts only at the top); dir: +1 or -1
static inline rs_stop rs_step(int n, int capable, int k, int dyn, int dir) {
    int last = capable ? n + 1 : n, pos = (capable && dyn ? n + 1 : k) + dir;
    if (pos < 0) pos = 0;
    if (pos > last) pos = last;
    rs_stop r; r.dynamic = pos == n + 1; r.k = r.dynamic ? n : pos;
    return r;
}
#endif
