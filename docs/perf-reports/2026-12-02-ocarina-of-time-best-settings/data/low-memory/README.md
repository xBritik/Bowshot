# low-memory (2 December, default mode): invalid for Ultra Potato

The runs `lt1`, `lt2`, `lt3`, `lt4`, `lt6` here asked for `DM_RENDER_SCALE=0.2777778` and ran at the game's full size: the host refused a render scale below 0.5 and kept the game's size (fixed afterwards, [frame-rate reference](../../../../reference/frame-rate.md#a-render-scale-below-05-kept-the-games-full-size)). Their numbers are Native's. The same configurations were run again on the fixed host in `../redo-ultra/` (`../redo-ultra-table.md`). `lt0` and `lt5` (Potato, 0.6667) are valid.
