// The render scale's stops under ⌘= and ⌘- (render_scale_step.h): the slider's steps, then Dynamic past the top for a game with a dynamic-resolution stub. Expectations by hand.
#include <stdio.h>
#include "../render_scale_step.h"

static int checks, fails;
#define CHECK(c, msg) do { checks++; if (!(c)) { fails++; printf("FAIL: %s\n", msg); } } while (0)
static int is(rs_stop r, int k, int dyn) { return r.k == k && r.dynamic == dyn; }

int main(void) {
    const int n = 6;   // Ocarina of Time: Potato (0) ... 720p (4), 5, Native (6)
    CHECK(is(rs_step(n, 1, 6, 0, 1), 6, 1), "up from Native is Dynamic (the top size, dynamic resolution on)");
    CHECK(is(rs_step(n, 1, 6, 1, 1), 6, 1), "up from Dynamic stays at Dynamic");
    CHECK(is(rs_step(n, 1, 6, 1, -1), 6, 0), "down from Dynamic is Native, not the step below it");
    CHECK(is(rs_step(n, 1, 6, 0, -1), 5, 0), "down from Native is the step below");
    CHECK(is(rs_step(n, 1, 5, 0, 1), 6, 0), "up from the step below Native is Native, dynamic still off");
    CHECK(is(rs_step(n, 1, 0, 0, -1), 0, 0), "down from the smallest stays at the smallest");
    CHECK(is(rs_step(n, 1, 3, 1, 1), 6, 1), "dynamic counted below the top (a launch override) is ignored by the caller: here it reads as Dynamic");
    CHECK(is(rs_step(n, 0, 6, 0, 1), 6, 0), "a game without the stub has no Dynamic stop: up from the top stays at Native");
    CHECK(is(rs_step(n, 0, 6, 1, -1), 5, 0), "a game without the stub ignores the dynamic flag");
    /* walk: down from Dynamic to the smallest and back up to Dynamic */
    rs_stop s = {6, 1}; int path[10], np = 0;
    for (int i = 0; i < 8; i++) { s = rs_step(n, 1, s.k, s.dynamic, -1); path[np++] = s.dynamic ? 7 : s.k; }
    CHECK(path[0] == 6 && path[1] == 5 && path[5] == 1 && path[6] == 0 && path[7] == 0, "walking down: Native, 5, 4, 3, 2, 1, 0, then the smallest holds");
    for (int i = 0; i < 8; i++) s = rs_step(n, 1, s.k, s.dynamic, 1);
    CHECK(is(s, 6, 1), "walking back up ends at Dynamic");
    printf("%d / %d checks passed\n", checks - fails, checks);
    return fails != 0;
}
