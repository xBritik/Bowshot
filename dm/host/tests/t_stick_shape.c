// stick_shape.h unit test (DM_STICK_RANGE, DM_INVERT_AIM_X / DM_INVERT_AIM_Y): expected values are worked out by hand from the rules in the header.
#include <stdio.h>
#include <stdlib.h>
#include "stick_shape.h"
static int fails, cases;
static void check(const char *what, int ok) { cases++; if (!ok) fails++; printf("%s %s\n", ok ? "✓" : "✗", what); }
static int near(int32_t a, int32_t b, int tol) { return abs(a - b) <= tol; }
int main(void) {
    int32_t x, y;
    x = 20000; y = -5000; stick_range(&x, &y, 1.f); check("range 1 leaves the stick alone", x == 20000 && y == -5000);
    x = 20000; y = -5000; stick_range(&x, &y, 0.f); check("a range below the minimum leaves the stick alone", x == 20000 && y == -5000);
    x = 20000; y = -5000; stick_range(&x, &y, 2.f); check("a range above 1 leaves the stick alone", x == 20000 && y == -5000);
    x = 0; y = 0; stick_range(&x, &y, 0.8f); check("a stick at rest stays at rest", x == 0 && y == 0);
    x = 26214; y = 0; stick_range(&x, &y, 0.8f); check("a push of 80 % of the travel reaches full tilt at range 0.8", near(x, 32767, 3) && y == 0);
    x = 0; y = -26214; stick_range(&x, &y, 0.8f); check("the same on the other axis, negative", x == 0 && near(y, -32767, 3));
    x = 13107; y = 0; stick_range(&x, &y, 0.8f); check("a half push of 40 % reads 50 %", near(x, 16384, 3));
    x = 32767; y = 0; stick_range(&x, &y, 0.8f); check("a full push stays at full tilt, capped", x == 32767);
    x = 32767; y = 32767; stick_range(&x, &y, 0.8f); check("a corner is capped on the round gate, direction kept", x == y && x > 0 && sqrt((double)x * x + (double)y * y) <= 32767.5);
    x = 26214; y = 26214; stick_range(&x, &y, 0.8f); { double m = sqrt((double)x * x + (double)y * y); check("a diagonal keeps its direction and stays within the travel", x == y && m <= 32767.5); }
    x = -26214; y = 13107; stick_range(&x, &y, 0.8f); check("the direction of a mixed push is kept (ratio 1:-2)", near(x * 1, -2 * y, 8));
    x = 100; y = 200; stick_invert(&x, &y, 0, 0); check("no inversion leaves the stick alone", x == 100 && y == 200);
    x = 100; y = 200; stick_invert(&x, &y, 1, 0); check("horizontal inversion flips x only", x == -100 && y == 200);
    x = 100; y = 200; stick_invert(&x, &y, 0, 1); check("vertical inversion flips y only", x == 100 && y == -200);
    x = 32767; y = -32767; stick_invert(&x, &y, 1, 1); check("both inversions at full travel stay in range", x == -32767 && y == 32767);
    printf("%d of %d checks passed\n", cases - fails, cases);
    return fails ? 1 : 0;
}
