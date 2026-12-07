// Stick shaping for the controllers the Mac front end reads (front_mac.m pad_set): DM_STICK_RANGE and DM_INVERT_AIM_X / DM_INVERT_AIM_Y.
// Pure functions of the stick's two axes (-DM_STICK_MAX..DM_STICK_MAX), so a unit test covers them (tests/t_stick_shape.c).
#ifndef DM_STICK_SHAPE_H
#define DM_STICK_SHAPE_H
#include <stdint.h>
#include <math.h>
#ifndef DM_STICK_MAX
#define DM_STICK_MAX 32767
#endif
// A controller whose full push reads short of full tilt (a worn stick, a pad with a small gate): the push that reaches `range` (0.5 to 1) of the stick's travel is seen by the game as
// a full one. The stick's direction is kept (the scaling is radial) and its length is capped at the full travel, so a diagonal does not leave the round gate the game expects.
// range 1 or more leaves the stick as it is
static inline void stick_range(int32_t *x, int32_t *y, float range) {
    if (!(range >= 0.5f) || range >= 1.f) return;
    double fx = *x / (double)range, fy = *y / (double)range, m = sqrt(fx * fx + fy * fy);
    if (m > DM_STICK_MAX) { fx *= DM_STICK_MAX / m; fy *= DM_STICK_MAX / m; }
    *x = (int32_t)lround(fx); *y = (int32_t)lround(fy);
}
// Inverts an axis: the stick pushed one way is read as pushed the other (the axes are symmetric, so no value falls outside the range)
static inline void stick_invert(int32_t *x, int32_t *y, int inv_x, int inv_y) {
    if (inv_x) *x = -*x;
    if (inv_y) *y = -*y;
}
#endif
