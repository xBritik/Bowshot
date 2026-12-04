#!/usr/bin/env python3
"""Generate PlayStation (DualSense) and Xbox Series RomFS overlays for The Legend of Zelda: Ocarina of Time (0400486024DEC000).

Reads the player's own RomFS image or folder (never committed to this repository) and contributor controller diagrams in
dm/games/0400486024DEC000/, patches Font2/Scalable/External.Nin_Ounce_NVN2.bfotf.zs and UI/Layout2Archive/Common.Product.*.bntx.zs,
and writes overlay_playstation/ and overlay_xbox/ under <out_root>.

Usage: oot_pad_overlay.py <RomFS.img or dir> <out_root> [--cache-dir DIR]
"""
import argparse, hashlib, io, math, os, shutil, struct, subprocess, sys, tempfile, zlib
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
sys.path.insert(0, str(REPO / 'dm/tools'))
import romfs as rfs

from fontTools.cffLib.specializer import specializeProgram
from fontTools.pens.areaPen import AreaPen
from fontTools.pens.recordingPen import DecomposingRecordingPen, RecordingPen
from fontTools.pens.reverseContourPen import ReverseContourPen
from fontTools.pens.t2CharStringPen import T2CharStringPen
from fontTools.misc.psCharStrings import T2CharString
from fontTools.ttLib import TTFont

BFOTF_PATH = 'Font2/Scalable/External.Nin_Ounce_NVN2.bfotf.zs'
ZSDIC_PATH = 'Pack/ZsDic.pack.zs'
BFOTF_KEY = bytes((0xA6, 0x01, 0x85, 0x02))
WANT_TEXTURES = {
    'ActionGuidePlus_00',
    'KeyTexFontA_00', 'KeyTexFontB_00', 'KeyTexFontX_00', 'KeyTexFontY_00',
    'OcarinaButtonA_00', 'OcarinaButtonB_00', 'OcarinaButtonX_00', 'OcarinaButtonY_00',
    'OcarinaButtonL_00', 'OcarinaButtonR_00',
    *(f'Controller_{fam}' for fam in ('Pro', 'Grip', 'Console')),
    *(f'Controller_{fam}1' for fam in ('Pro', 'Grip', 'Console')),
    *(f'ControllerSh_{fam}1' for fam in ('Pro', 'Grip', 'Console')),
    *(f'ControllerGuide_{fam}_{i:02d}' for fam in ('Pro', 'Grip', 'Console') for i in range(5)),
}


class ZstdHelper:
    """Decompress/compress zstd payloads with an optional dictionary across Python 3.14, backports.zstd, zstandard, or zstd CLI."""

    def __init__(self, work: Path):
        self._work = work
        self._dict_file: Path | None = None
        self._mod: Any = None
        try:
            from compression import zstd  # type: ignore[import-not-found]
            self._kind, self._mod = 'stdlib', zstd
        except ImportError:
            try:
                from backports import zstd  # type: ignore[import-not-found]
                self._kind, self._mod = 'stdlib', zstd
            except ImportError:
                try:
                    import zstandard  # type: ignore[import-not-found]
                    self._kind, self._mod = 'zstandard', zstandard
                except ImportError:
                    exe = shutil.which('zstd')
                    if not exe:
                        sys.exit('[RED] oot_pad_overlay: need Python 3.14+ compression.zstd, zstandard, or the zstd CLI')
                    self._kind, self._mod = 'cli', exe

    def _dict_path(self, zsdic: bytes) -> Path:
        if self._dict_file is None:
            self._dict_file = self._work / 'zs.zsdic'
            self._dict_file.write_bytes(zsdic)
        return self._dict_file

    def decompress(self, data: bytes, zsdic: bytes | None = None, max_size: int = 256 << 20) -> bytes:
        if self._kind == 'stdlib':
            kw = {'zstd_dict': self._mod.ZstdDict(zsdic)} if zsdic else {}
            return self._mod.decompress(data, **kw)
        if self._kind == 'zstandard':
            dd = self._mod.ZstdCompressionDict(zsdic) if zsdic else None
            return self._mod.ZstdDecompressor(dict_data=dd).decompress(data, max_output_size=max_size)
        cmd = [self._mod, '-dc', '-q'] + (['-D', str(self._dict_path(zsdic))] if zsdic else [])
        return subprocess.run(cmd, input=data, capture_output=True, check=True).stdout

    def compress(self, data: bytes, zsdic: bytes | None = None, level: int = 19) -> bytes:
        if self._kind == 'stdlib':
            kw = {'zstd_dict': self._mod.ZstdDict(zsdic)} if zsdic else {}
            return self._mod.compress(data, level=level, **kw)
        if self._kind == 'zstandard':
            dd = self._mod.ZstdCompressionDict(zsdic) if zsdic else None
            return self._mod.ZstdCompressor(level=level, dict_data=dd).compress(data)
        cmd = [self._mod, f'-{level}', '-c', '-q'] + (['-D', str(self._dict_path(zsdic))] if zsdic else [])
        return subprocess.run(cmd, input=data, capture_output=True, check=True).stdout


def parse_sarc(data: bytes) -> dict[str, bytes]:
    _, _, _, data_off = struct.unpack_from('<HHII', data, 4)
    _, sfat_sz, n_nodes, _ = struct.unpack_from('<4sHHI', data, 0x14)
    pos = 0x14 + sfat_sz
    str_base = pos + n_nodes * 16 + 8
    out: dict[str, bytes] = {}
    for i in range(n_nodes):
        _, flags_noff, s_off, e_off = struct.unpack_from('<IIII', data, pos + i * 16)
        sp = str_base + (flags_noff & 0xFFFFFF) * 4
        ep = data.index(b'\0', sp)
        out[data[sp:ep].decode('utf-8', 'replace')] = data[data_off + s_off:data_off + e_off]
    return out


def find_romfs_file(romfs: Path, rel_dir: str, prefix: str, suffix: str) -> str:
    d = rfs.Path(f'{romfs}/{rel_dir}')
    if not d.is_dir():
        sys.exit(f'[RED] oot_pad_overlay: missing {rel_dir} in {romfs}')
    matches = sorted(p.name for p in d.iterdir() if p.name.startswith(prefix) and p.name.endswith(suffix))
    if not matches:
        sys.exit(f'[RED] oot_pad_overlay: no {prefix}*{suffix} in {romfs}/{rel_dir}')
    return f'{rel_dir}/{matches[-1]}'


def rstb_limit_for(romfs: Path, zs: ZstdHelper, rel_plain: str, default: int) -> int:
    try:
        rstb_rel = find_romfs_file(romfs, 'System/Resource', 'ResourceSizeTable.', '.rsizetable.zs')
    except SystemExit:
        return default
    raw = zs.decompress(rfs.open(f'{romfs}/{rstb_rel}', 'rb').read())
    if raw[:4] != b'REST':
        return default
    key = struct.pack('<I', zlib.crc32(rel_plain.encode()))
    idx = raw.find(key)
    if idx < 0:
        return default
    val = struct.unpack_from('<I', raw, idx + 4)[0]
    return val if 1024 < val < (1 << 20) else default


# ---- BFOTF scalable shared font patching ----

def _split_contours(glyph) -> list[list[tuple[str, tuple]]]:
    rec = RecordingPen()
    glyph.draw(rec)
    contours: list[list[tuple[str, tuple]]] = []
    cur: list[tuple[str, tuple]] = []
    for op, args in rec.value:
        cur.append((op, args))
        if op == 'closePath':
            contours.append(cur)
            cur = []
    return contours


def _replay_ops(ops, pen) -> None:
    for op, args in ops:
        getattr(pen, op)(*args)


def _contour_area(ops) -> float:
    ap = AreaPen()
    _replay_ops(ops, ap)
    return float(ap.value)


def _transform_ops(ops, sx: float, sy: float, dx: float, dy: float):
    return [(op, tuple((x * sx + dx, y * sy + dy) for x, y in args)) for op, args in ops]


def _ensure_winding(ops, ccw: bool = True):
    if (_contour_area(ops) > 0) == ccw:
        return ops
    rec = RecordingPen()
    _replay_ops(ops, ReverseContourPen(rec))
    return rec.value


def _circle_ops(cx: float, cy: float, r: float, ccw: bool = True):
    k = 0.5522847498 * r
    pts_ccw = [
        ('moveTo', ((cx, cy + r),)),
        ('curveTo', ((cx - k, cy + r), (cx - r, cy + k), (cx - r, cy))),
        ('curveTo', ((cx - r, cy - k), (cx - k, cy - r), (cx, cy - r))),
        ('curveTo', ((cx + k, cy - r), (cx + r, cy - k), (cx + r, cy))),
        ('curveTo', ((cx + r, cy + k), (cx + k, cy + r), (cx, cy + r))),
        ('closePath', ()),
    ]
    return _ensure_winding(pts_ccw, ccw)


def _poly_ops(pts, ccw: bool = True):
    ops = [('moveTo', (pts[0],))] + [('lineTo', (p,)) for p in pts[1:]] + [('closePath', ())]
    return _ensure_winding(ops, ccw)


def _rrect_ops(x0: float, y0: float, x1: float, y1: float, r: float, ccw: bool = True):
    r = min(r, (x1 - x0) / 2.0, (y1 - y0) / 2.0)
    if r <= 0:
        return _poly_ops([(x0, y1), (x0, y0), (x1, y0), (x1, y1)], ccw)
    k = 0.5522847498 * r
    ops = [
        ('moveTo', ((x0 + r, y1),)),
        ('curveTo', ((x0 + r - k, y1), (x0, y1 - r + k), (x0, y1 - r))),
        ('lineTo', ((x0, y0 + r),)),
        ('curveTo', ((x0, y0 + r - k), (x0 + r - k, y0), (x0 + r, y0))),
        ('lineTo', ((x1 - r, y0),)),
        ('curveTo', ((x1 - r + k, y0), (x1, y0 + r - k), (x1, y0 + r))),
        ('lineTo', ((x1, y1 - r),)),
        ('curveTo', ((x1, y1 - r + k), (x1 - r + k, y1), (x1 - r, y1))),
        ('closePath', ()),
    ]
    return _ensure_winding(ops, ccw)


def _rounded_polygon_ops(verts, rad: float, ccw: bool = True):
    n = len(verts)
    pts_in = []
    for i in range(n):
        p_prev, p_cur, p_next = verts[(i - 1) % n], verts[i], verts[(i + 1) % n]
        v1 = (p_prev[0] - p_cur[0], p_prev[1] - p_cur[1])
        v2 = (p_next[0] - p_cur[0], p_next[1] - p_cur[1])
        l1, l2 = math.hypot(*v1), math.hypot(*v2)
        u1, u2 = (v1[0] / l1, v1[1] / l1), (v2[0] / l2, v2[1] / l2)
        dot = max(-1.0, min(1.0, u1[0] * u2[0] + u1[1] * u2[1]))
        half_ang = math.acos(dot) / 2.0
        d = min(rad / math.tan(half_ang), l1 * 0.45, l2 * 0.45)
        r_eff = d * math.tan(half_ang)
        a = (p_cur[0] + u1[0] * d, p_cur[1] + u1[1] * d)
        b = (p_cur[0] + u2[0] * d, p_cur[1] + u2[1] * d)
        arc_ang = math.pi - 2 * half_ang
        kappa = (4.0 / 3.0) * math.tan(arc_ang / 4.0) * r_eff
        pts_in.append((a, (a[0] - u1[0] * kappa, a[1] - u1[1] * kappa), (b[0] - u2[0] * kappa, b[1] - u2[1] * kappa), b))
    ops: list[tuple[str, tuple[Any, ...]]] = [('moveTo', (pts_in[0][0],))]
    for i in range(n):
        a, c1, c2, b = pts_in[i]
        if i > 0:
            ops.append(('lineTo', (a,)))
        ops.append(('curveTo', (c1, c2, b)))
    ops.append(('closePath', ()))
    return _ensure_winding(ops, ccw)


def _ps_cross_ops(cx: float, cy: float, half: float, arm: float):
    a = arm / 2.0
    ang = math.radians(45)
    ca, sa = math.cos(ang), math.sin(ang)
    b = 9.0
    raw = [
        (-a + b, half), (-a, half - b), (-a, a), (-half + b, a), (-half, a - b),
        (-half, -a + b), (-half + b, -a), (-a, -a), (-a, -half + b), (-a + b, -half),
        (a - b, -half), (a, -half + b), (a, -a), (half - b, -a), (half, -a + b),
        (half, a - b), (half - b, a), (a, a), (a, half - b), (a - b, half),
    ]
    return _poly_ops([(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in raw], ccw=False)


def _char_contours(orig_gs, ch: str, x0: float, y0: float, scale: float):
    out = []
    if ch == 'L':
        c = _transform_ops(_split_contours(orig_gs['uniE044'])[0], 1.0, 1.0, -340.0, -172.0)
        out.append(_ensure_winding(c, ccw=False))
        adv = 148
    elif ch == 'R':
        c_in = _transform_ops(_split_contours(orig_gs['uniE045'])[0], 1.0, 1.0, -274.0, -169.0)
        c_out = _transform_ops(_split_contours(orig_gs['uniE045'])[1], 1.0, 1.0, -274.0, -169.0)
        out.append(_ensure_winding(c_out, ccw=False))
        out.append(_ensure_winding(c_in, ccw=True))
        adv = 192
    elif ch == '1':
        out.append(_poly_ops([(46, 250), (88, 250), (88, 0), (44, 0), (44, 200), (6, 174), (6, 214)], ccw=False))
        adv = 112
    elif ch == '2':
        ops = [
            ('moveTo', ((14, 180),)),
            ('curveTo', ((16, 226), (48, 252), (88, 252))),
            ('curveTo', ((132, 252), (160, 224), (160, 182))),
            ('curveTo', ((160, 146), (138, 122), (80, 70))),
            ('lineTo', ((56, 48),)), ('lineTo', ((56, 40),)), ('lineTo', ((162, 40),)),
            ('lineTo', ((162, 0),)), ('lineTo', ((6, 0),)), ('lineTo', ((6, 36),)),
            ('lineTo', ((68, 94),)),
            ('curveTo', ((104, 128), (116, 146), (116, 176))),
            ('curveTo', ((116, 198), (104, 212), (84, 212))),
            ('curveTo', ((64, 212), (52, 196), (52, 172))),
            ('lineTo', ((14, 172),)), ('closePath', ()),
        ]
        out.append(_ensure_winding(ops, ccw=False))
        adv = 172
    elif ch == 'B':
        outer = [
            ('moveTo', ((0, 250),)), ('lineTo', ((98, 250),)),
            ('curveTo', ((146, 250), (168, 224), (168, 186))),
            ('curveTo', ((168, 158), (154, 140), (130, 132))),
            ('curveTo', ((158, 122), (174, 100), (174, 68))),
            ('curveTo', ((174, 24), (148, 0), (96, 0))),
            ('lineTo', ((0, 0),)), ('closePath', ()),
        ]
        top_hole = [
            ('moveTo', ((44, 212),)), ('lineTo', ((44, 148),)), ('lineTo', ((92, 148),)),
            ('curveTo', ((116, 148), (126, 160), (126, 180))),
            ('curveTo', ((126, 200), (116, 212), (92, 212))), ('closePath', ()),
        ]
        bot_hole = [
            ('moveTo', ((44, 112),)), ('lineTo', ((44, 38),)), ('lineTo', ((94, 38),)),
            ('curveTo', ((120, 38), (132, 50), (132, 74))),
            ('curveTo', ((132, 98), (120, 112), (94, 112))), ('closePath', ()),
        ]
        out.extend((_ensure_winding(outer, ccw=False), _ensure_winding(top_hole, ccw=True), _ensure_winding(bot_hole, ccw=True)))
        adv = 186
    elif ch == 'T':
        out.append(_poly_ops([(0, 250), (166, 250), (166, 210), (105, 210), (105, 0), (61, 0), (61, 210), (0, 210)], ccw=False))
        adv = 166
    else:
        raise ValueError(ch)
    return [_transform_ops(c, scale, scale, x0, y0) for c in out], adv * scale


def _label_ops(orig_gs, text: str, cx: float, cy: float, scale: float):
    cur_x = 0.0
    items = []
    for i, ch in enumerate(text):
        cs, adv = _char_contours(orig_gs, ch, cur_x, 0.0, scale)
        items.extend(cs)
        cur_x += adv - (8.0 * scale if i + 1 < len(text) else 0.0)
    xs = [p[0] for c in items for _, args in c for p in args]
    ys = [p[1] for c in items for _, args in c for p in args]
    dx, dy = cx - (min(xs) + max(xs)) / 2.0, cy - (min(ys) + max(ys)) / 2.0
    all_c = []
    for c in items:
        all_c.extend(_transform_ops(c, 1.0, 1.0, dx, dy))
    return all_c


def _set_glyph_ops(otf: TTFont, glyph_name: str, ops) -> None:
    cff_tbl: object = otf['CFF ']
    cff = cff_tbl.cff  # type: ignore[attr-defined]
    top = cff.topDictIndex[0]
    hmtx_tbl: object = otf['hmtx']
    width = hmtx_tbl[glyph_name][0]  # type: ignore[index]
    pen: Any = T2CharStringPen(width, None)
    rp = lambda pt: (int(round(pt[0])), int(round(pt[1])))
    for op, args in ops:
        if op == 'moveTo':
            pen.moveTo(rp(args[0]))
        elif op == 'lineTo':
            pen.lineTo(rp(args[0]))
        elif op == 'curveTo':
            pen.curveTo(*(rp(a) for a in args))
        elif op == 'closePath':
            pen.closePath()
    cs = pen.getCharString(private=top.Private, globalSubrs=cff.GlobalSubrs)
    cs.decompile()
    cs.program = specializeProgram(cs.program)
    top.CharStrings[glyph_name] = cs


# ---- Keyboard icons: the game's button pictures drawn with the keys it is played with. Packing writes a library (overlay_keys/): the archive of textures and the font as the game has them,
# with the swizzled bytes of every key's picture in every button texture and the glyph of every key in every button glyph. The host (dm/host/kbd_icons.h) splices the keys of the player's
# map into a copy of each, so the pictures follow a remapping without a drawing tool in the app. A key is named as the host names it (keys_label in dm/host/front_mac_keys.h).
DM_SANS = ('DM_SANS_FONT', '~/Library/Fonts/DMSans-VariableFont_opsz,wght.ttf', '/Library/Fonts/DMSans-VariableFont_opsz,wght.ttf', '/System/Library/Fonts/Supplemental/DMSans-Bold.ttf')
GLYPHS = (('A', 'uniE040'), ('B', 'uniE041'), ('X', 'uniE042'), ('Y', 'uniE043'), ('L', 'uniE044'), ('R', 'uniE045'), ('ZL', 'uniE046'), ('ZR', 'uniE047'), ('PLUS', 'uniE04B'), ('MINUS', 'uniE04C'))
TEX_ORDER = ('KeyTexFontA_00', 'KeyTexFontB_00', 'KeyTexFontX_00', 'KeyTexFontY_00', 'ActionGuidePlus_00',
             'OcarinaButtonA_00', 'OcarinaButtonB_00', 'OcarinaButtonX_00', 'OcarinaButtonY_00', 'OcarinaButtonL_00', 'OcarinaButtonR_00')   # the order of oot_pad_overlay --keys-library
TEX_ACTIONS = ('A', 'B', 'X', 'Y', 'PLUS', 'A', 'B', 'X', 'Y', 'L', 'R')
MARKS = {'shift', 'space', 'tab', 'return', 'lmb', 'rmb', 'mmb', 'left', 'right', 'up', 'down'}


def key_labels() -> list:
    """(the key's name in the host, the text or @mark the textures draw, the text or mark the font draws), in the order of the library"""
    out = []
    for c in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789': out.append((c, c, c))
    for c in "-=[];'\\,./`&\"()!*$<>:^_#@%+?{}|~": out.append((c, c, c))
    for c in '\u00c9\u00c8\u00c7\u00c0\u00d9\u00a7\u00b2\u00b0\u00a3\u00b5': out.append((c, c, c))   # É È Ç À Ù § ² ° £ µ: the AZERTY keys
    for i in range(1, 13): out.append((f'F{i}', f'F{i}', f'F{i}'))
    out += [('Left Shift', 'Shift', 'shift'), ('Right Shift', 'Shift', 'shift'), ('Left Control', 'Ctrl', 'CTL'), ('Right Control', 'Ctrl', 'CTL'), ('Left Option', 'Opt', 'OPT'),
            ('Right Option', 'Opt', 'OPT'), ('Tab', 'Tab', 'tab'), ('Space', 'Space', 'space'), ('Esc', 'Esc', 'ESC'), ('Return', 'Return', 'return'), ('Delete', 'Del', 'DEL'),
            ('\u2190', '\u2190', 'left'), ('\u2192', '\u2192', 'right'), ('\u2191', '\u2191', 'up'), ('\u2193', '\u2193', 'down'),
            ('Left click', '@LMB', 'lmb'), ('Right click', '@RMB', 'rmb'), ('Middle click', '@MMB', 'mmb')]
    return out


def _drawable(spec: str) -> bool:
    if spec in MARKS: return True
    try:
        _text_ops(spec, 0.0, 0.0, 100.0, 200.0); return True
    except (KeyError, ValueError):
        return False


def _dm_sans():
    """DM Sans Bold as glyph outlines (the variable font at weight 700), or None where it is not installed"""
    for cand in DM_SANS:
        path = os.environ.get(cand) if cand == 'DM_SANS_FONT' else os.path.expanduser(cand)
        if path and os.path.isfile(path):
            from fontTools.varLib import instancer
            f = TTFont(path)
            if 'fvar' in f:
                f = instancer.instantiateVariableFont(f, {'wght': 700, 'opsz': 14})
            return f
    return None


_W, _T = 0.64, 0.2   # a block letter's width and stroke, in units of its height
_BLOCK = {   # letter -> [(outline points, counter-clockwise)]: straight-edged capitals, a few bytes each (the font has room for 288 more bytes in all)
    'E': [([(0, 0), (0, 1), (_W, 1), (_W, 1 - _T), (_T, 1 - _T), (_T, 0.6), (_W * 0.85, 0.6), (_W * 0.85, 0.4), (_T, 0.4), (_T, _T), (_W, _T), (_W, 0)], False)],
    'F': [([(0, 0), (0, 1), (_W, 1), (_W, 1 - _T), (_T, 1 - _T), (_T, 0.6), (_W * 0.85, 0.6), (_W * 0.85, 0.4), (_T, 0.4), (_T, 0)], False)],
    'R': [([(0, 0), (0, 1), (_W, 1), (_W, 0.5), (_W * 0.62, 0.42), (_W, 0), (_W - _T * 1.15, 0), (_W * 0.5, 0.38), (_T, 0.38), (_T, 0)], False),
          ([(_T, 1 - _T), (_W - _T, 1 - _T), (_W - _T, 0.52), (_T, 0.52)], True)],
    'A': [([(0, 0), (_W * 0.38, 1), (_W * 0.62, 1), (_W, 0), (_W - 0.2, 0), (_W - 0.26, 0.2), (0.26, 0.2), (0.2, 0)], False),
          ([(_W * 0.5, 0.78), (0.36, 0.38), (_W - 0.36, 0.38)], True)],
    'Q': [([(0.12, 0), (0, 0.12), (0, 0.88), (0.12, 1), (_W - 0.12, 1), (_W, 0.88), (_W, 0.12), (_W - 0.12, 0)], False),
          ([(_T, 0.28), (_T, 0.72), (_T + 0.1, 0.8), (_W - _T - 0.1, 0.8), (_W - _T, 0.72), (_W - _T, 0.28), (_W - _T - 0.1, 0.2), (_T + 0.1, 0.2)], True),
          ([(_W * 0.5, 0.3), (_W * 0.7, 0.3), (_W + 0.06, -0.08), (_W - 0.12, -0.12)], False)],
    'S': [([(0, 1), (_W, 1), (_W, 0.8), (_T, 0.8), (_T, 0.6), (_W, 0.6), (_W, 0), (0, 0), (0, 0.2), (_W - _T, 0.2), (_W - _T, 0.4), (0, 0.4)], False)],
    'C': [([(0, 0), (0, 1), (_W, 1), (_W, 0.8), (_T, 0.8), (_T, _T), (_W, _T), (_W, 0)], False)],
}


_DM = []


def _block_text_ops(text: str, cx: float, cy: float, h: float, maxw: float):
    """The block letters of the text `h` units high (narrower than maxw), centred on (cx, cy): where DM Sans is not installed"""
    ops, x = [], 0.0
    for ch in text:
        for pts, ccw in _BLOCK[ch.upper()]:
            ops += _poly_ops([(x + px, py) for px, py in pts], ccw=ccw)
        x += _W + 0.12
    xs = [p[0] for _, a in ops for p in a]; ys = [p[1] for _, a in ops for p in a]
    h = min(h, maxw / (max(xs) - min(xs)))
    return _transform_ops(ops, h, h, cx - h * (min(xs) + max(xs)) / 2.0, cy - h * (min(ys) + max(ys)) / 2.0)


def _text_ops(text: str, cx: float, cy: float, h: float, maxw: float):
    """The text in DM Sans Bold, capitals `h` units high and no wider than maxw, centred on (cx, cy) as cubic ops"""
    if not _DM:
        _DM.append(_dm_sans())
        if _DM[0] is None:
            print('[YELLOW] oot_pad_overlay: DM Sans is not installed (DM_SANS_FONT names its file): the key glyphs are block letters')
    f = _DM[0]
    if f is None:
        return _block_text_ops(text, cx, cy, h, maxw)
    from fontTools.pens.basePen import decomposeQuadraticSegment
    from fontTools.pens.boundsPen import BoundsPen
    gs, cmap, hmtx = f.getGlyphSet(), f.getBestCmap(), f['hmtx']
    bp = BoundsPen(gs); gs[cmap[ord('H')]].draw(bp)
    scale = h / float(bp.bounds[3])
    ops, x = [], 0.0
    for ch in text.upper():
        g = cmap.get(ord(ch))
        if g is None:
            return _block_text_ops(text, cx, cy, h, maxw)
        rec = DecomposingRecordingPen(gs); gs[g].draw(rec)   # an accented capital is a composite
        cur = None
        for op, args in rec.value:
            if op == 'moveTo':
                cur = args[0]; ops.append(('moveTo', ((cur[0] + x, cur[1]),)))
            elif op == 'lineTo':
                cur = args[0]; ops.append(('lineTo', ((cur[0] + x, cur[1]),)))
            elif op == 'qCurveTo':
                pts = list(args)
                if pts[-1] is None:
                    pts = pts[:-1] + [((pts[0][0] + pts[-1][0]) / 2, (pts[0][1] + pts[-1][1]) / 2)]
                for c1, p1 in decomposeQuadraticSegment(pts):
                    a = (cur[0] + 2 / 3 * (c1[0] - cur[0]), cur[1] + 2 / 3 * (c1[1] - cur[1])); b = (p1[0] + 2 / 3 * (c1[0] - p1[0]), p1[1] + 2 / 3 * (c1[1] - p1[1]))
                    ops.append(('curveTo', ((a[0] + x, a[1]), (b[0] + x, b[1]), (p1[0] + x, p1[1])))); cur = p1
            elif op == 'curveTo':
                ops.append(('curveTo', tuple((q[0] + x, q[1]) for q in args))); cur = args[-1]
            elif op == 'closePath':
                ops.append(('closePath', ()))
        x += hmtx[g][0]
    xs = [p[0] for _, a in ops for p in a]; ys = [p[1] for _, a in ops for p in a]
    scale = min(scale, maxw / (max(xs) - min(xs)))
    return _transform_ops(ops, scale, scale, cx - scale * (min(xs) + max(xs)) / 2.0, cy - scale * (min(ys) + max(ys)) / 2.0)


def _contours(ops):
    out, cur = [], []
    for op in ops:
        cur.append(op)
        if op[0] == 'closePath':
            out.append(cur); cur = []
    return out


def _mark_ops(kind: str, cx: float, cy: float, h: float):
    """A drawn key mark `h` units high: a mouse with a button filled, the shift arrow, the space bracket or the tab arrow"""
    if kind in ('lmb', 'rmb', 'mmb'):
        w = h * 0.62; x0, x1, y0, y1 = cx - w / 2, cx + w / 2, cy - h / 2, cy + h / 2; t = h * 0.075; split = y0 + h * 0.52
        ops = list(_rrect_ops(x0, y0, x1, y1, w * 0.46, ccw=False)) + list(_rrect_ops(x0 + t, y0 + t, x1 - t, y1 - t, w * 0.46 - t, ccw=True))
        ops += _poly_ops([(x0 + t, split - t / 2), (x1 - t, split - t / 2), (x1 - t, split + t / 2), (x0 + t, split + t / 2)], ccw=False)
        if kind == 'mmb':   # the wheel
            ops += _poly_ops([(cx - t * 0.9, split + t), (cx + t * 0.9, split + t), (cx + t * 0.9, y1 - w * 0.5), (cx - t * 0.9, y1 - w * 0.5)], ccw=False)
        else:
            bx0, bx1 = (x0 + t, cx - t / 2) if kind == 'lmb' else (cx + t / 2, x1 - t)
            ops += _poly_ops([(bx0, split + t / 2), (bx1, split + t / 2), (bx1, y1 - w * 0.34), (bx0, y1 - w * 0.34)], ccw=False)
        return ops
    if kind == 'shift':   # an arrow pointing up, over a bar
        w = h * 0.9; hw, sw = w / 2, w * 0.2
        return _poly_ops([(cx, cy + h / 2), (cx - hw, cy + h * 0.02), (cx - sw, cy + h * 0.02), (cx - sw, cy - h * 0.2), (cx + sw, cy - h * 0.2), (cx + sw, cy + h * 0.02), (cx + hw, cy + h * 0.02)], ccw=False) + \
               _poly_ops([(cx - sw, cy - h * 0.32), (cx + sw, cy - h * 0.32), (cx + sw, cy - h * 0.5), (cx - sw, cy - h * 0.5)], ccw=False)
    if kind == 'space':   # the open box under a line of text
        w, t = h * 1.5, h * 0.2
        return _poly_ops([(cx - w / 2, cy + h * 0.2), (cx - w / 2 + t, cy + h * 0.2), (cx - w / 2 + t, cy - h * 0.2), (cx + w / 2 - t, cy - h * 0.2), (cx + w / 2 - t, cy + h * 0.2),
                          (cx + w / 2, cy + h * 0.2), (cx + w / 2, cy - h * 0.4), (cx - w / 2, cy - h * 0.4)], ccw=False)
    if kind == 'tab':     # an arrow to the right, against a bar
        w, t = h * 1.1, h * 0.17
        return _poly_ops([(cx - w / 2, cy + t / 2), (cx + w * 0.1, cy + t / 2), (cx + w * 0.1, cy + h * 0.28), (cx + w / 2 - t * 1.4, cy), (cx + w * 0.1, cy - h * 0.28), (cx + w * 0.1, cy - t / 2), (cx - w / 2, cy - t / 2)], ccw=False) + \
               _poly_ops([(cx + w / 2 - t * 0.6, cy + h * 0.3), (cx + w / 2, cy + h * 0.3), (cx + w / 2, cy - h * 0.3), (cx + w / 2 - t * 0.6, cy - h * 0.3)], ccw=False)
    if kind == 'return':  # the arrow of the Return key: down, then left
        w, t = h * 1.0, h * 0.17
        return _poly_ops([(cx - w / 2, cy - h * 0.1), (cx - w / 2 + h * 0.28, cy + h * 0.14), (cx - w / 2 + h * 0.28, cy - h * 0.1 + t / 2), (cx + w / 2 - t, cy - h * 0.1 + t / 2), (cx + w / 2 - t, cy + h * 0.4),
                          (cx + w / 2, cy + h * 0.4), (cx + w / 2, cy - h * 0.1 - t / 2), (cx - w / 2 + h * 0.28, cy - h * 0.1 - t / 2), (cx - w / 2 + h * 0.28, cy - h * 0.34)], ccw=False)
    if kind in ('left', 'right', 'up', 'down'):   # a plain arrow
        a, t = h * 0.5, h * 0.17
        pts = [(-a, 0), (-a * 0.1, a * 0.7), (-a * 0.1, t), (a, t), (a, -t), (-a * 0.1, -t), (-a * 0.1, -a * 0.7)]
        rot = {'left': lambda p: p, 'right': lambda p: (-p[0], p[1]), 'up': lambda p: (p[1], -p[0]), 'down': lambda p: (p[1], p[0])}[kind]
        return _poly_ops([(cx + rot(p)[0], cy + rot(p)[1]) for p in pts], ccw=False)
    raise ValueError(kind)


def _key_ops(label: str, cx: float, cy: float, h: float, maxw: float, radius: float = 0.0):
    """The key's text or mark; with a radius, shrunk about (cx, cy) until its farthest point lies inside that circle (the white of a round button, less a margin)"""
    ops = _mark_ops(label, cx, cy, h) if label in MARKS else _text_ops(label, cx, cy, h, maxw)
    if radius:
        far = max(math.hypot(x - cx, y - cy) for _, a in ops for x, y in a)
        if far > radius:
            k = radius / far
            ops = _transform_ops(ops, k, k, cx * (1 - k), cy * (1 - k))
    return ops


def zstd_raw_frame(data: bytes, block: int = 131072) -> bytes:
    """A zstd frame of raw (stored) blocks: single segment, 8-byte content size, no checksum, no dictionary. Any zstd decoder reads it (the game's too, as the mods' size table); the host
    splices into it by position (dm/host/kbd_icons.h): block k's bytes start at 13 + k * (block + 3) + 3"""
    out = bytearray(b'\x28\xb5\x2f\xfd\xe0' + struct.pack('<Q', len(data)))
    for i in range(0, max(len(data), 1), block):
        chunk = data[i:i + block]
        last = i + block >= len(data)
        out += struct.pack('<I', (len(chunk) << 3) | (1 if last else 0))[:3] + chunk
    return bytes(out)


def _compile_ops(otf: TTFont, glyph_name: str, ops) -> bytes:
    """The charstring bytes of a glyph drawn as ops, as _set_glyph_ops would store them"""
    cff = otf['CFF '].cff
    top = cff.topDictIndex[0]
    pen: Any = T2CharStringPen(otf['hmtx'][glyph_name][0], None)
    rp = lambda pt: (int(round(pt[0])), int(round(pt[1])))
    for op, args in ops:
        if op == 'moveTo': pen.moveTo(rp(args[0]))
        elif op == 'lineTo': pen.lineTo(rp(args[0]))
        elif op == 'curveTo': pen.curveTo(*(rp(a) for a in args))
        elif op == 'closePath': pen.closePath()
    cs = pen.getCharString(private=top.Private, globalSubrs=cff.GlobalSubrs)
    cs.decompile()
    cs.program = specializeProgram(cs.program)
    cs.compile()
    return bytes(cs.bytecode)


def _key_glyph_ops(gs, act: str, gname: str, spec: str):
    """The glyph of a button with the key in it: the button's face, plate or ring, and the key's text or mark"""
    mark = spec in MARKS
    mh = {'lmb': 260.0, 'rmb': 260.0, 'mmb': 260.0, 'shift': 210.0, 'space': 170.0, 'tab': 190.0, 'return': 200.0, 'left': 220.0, 'right': 220.0, 'up': 220.0, 'down': 220.0}
    if act in ('A', 'B', 'X', 'Y'):
        face = _ensure_winding(_split_contours(gs[gname])[-1], ccw=True)
        return list(face) + _key_ops(spec, 320.0, 301.0, mh.get(spec, 250.0), 330.0, 245.0)   # the default's letters are 250 high in a face of radius 282
    if act in ('L', 'R', 'ZL', 'ZR'):
        cx, cy = {'L': (396.0, 297.0), 'R': (344.0, 297.0), 'ZL': (378.0, 286.0), 'ZR': (342.0, 286.0)}[act]
        plate = _ensure_winding(_split_contours(gs[gname])[-1], ccw=True)
        return list(plate) + _key_ops(spec, cx, cy, mh.get(spec, 250.0), 330.0 if act in ('L', 'R') else 370.0)
    ring = _ensure_winding(_split_contours(gs[gname])[0], ccw=True)
    return list(ring) + _key_ops(spec, 300.0, 300.0, mh.get(spec, 220.0), 360.0, 205.0)


def build_keys_library(out_dir: Path, orig_font_plain: bytes, orig_bntx: bytes, bntx_rel: str, list_path: Path, exe: Path, tmp: Path) -> None:
    """overlay_keys/: the archive of textures (raw frame), the font base, and the pictures and glyphs of every key (see KEYS above)"""
    out_dir.mkdir(parents=True, exist_ok=True)
    labels = [l for l in key_labels() if _drawable(l[2])]   # a key the font cannot draw keeps the Switch's picture
    # the textures
    (out_dir / 'common.bntx.zs').write_bytes(zstd_raw_frame(orig_bntx))
    lab_file = tmp / 'labels.tsv'
    lab_file.write_text(''.join(f'{k}\t{t}\n' for k, t, _ in labels), encoding='utf-8')
    r = subprocess.run([str(exe), '--keys-library', str(orig_bntx_path_of(tmp)), str(list_path), str(lab_file), str(out_dir / 'tex.lib')], capture_output=True, text=True)
    if r.returncode:
        sys.exit(f'[RED] oot_pad_overlay: key textures failed ({r.returncode}): {(r.stderr or r.stdout).strip()[-1500:]}')
    meta = {}
    for ln in list_path.read_text().splitlines():
        f = ln.split()
        if f: meta[f[0]] = (int(f[6]), int(f[5]))   # mip0, size
    # the font
    otf = TTFont(io.BytesIO(orig_font_plain[8:]))
    gs = otf.getGlyphSet()
    cs_table = otf['CFF '].cff.topDictIndex[0].CharStrings
    blobs = {(k, act): _compile_ops(otf, g, _key_glyph_ops(gs, act, g, spec)) for k, _, spec in labels for act, g in GLYPHS}
    origs = {}
    for act, g in GLYPHS:
        c = cs_table[g]; c.compile(); origs[act] = bytes(c.bytecode)
    slot = max(max(len(b) for b in blobs.values()), max(len(b) for b in origs.values()))
    pad = lambda b: b + b'\x0e' * (slot - len(b))   # padding after endchar: endchar again
    for act, g in GLYPHS:
        cs = T2CharString(bytecode=pad(origs[act]), private=otf['CFF '].cff.topDictIndex[0].Private, globalSubrs=otf['CFF '].cff.GlobalSubrs)
        cs_table[g] = cs
    name_tbl: object = otf['name']
    name_tbl.names = [r for r in name_tbl.names if r.nameID in (1, 2, 4, 6) and r.platformID == 3]  # type: ignore[attr-defined]
    if 'DSIG' in otf:
        del otf['DSIG']
    buf = io.BytesIO(); otf.save(buf); new_otf = buf.getvalue()
    base = b'\x7f\x9a\x02\x18' + struct.pack('>I', len(new_otf)) + new_otf
    (out_dir / 'bfotf_base.bin').write_bytes(base)
    offs = {}
    for act, g in GLYPHS:
        o = base.find(pad(origs[act]))
        if o < 0 or base.find(pad(origs[act]), o + 1) >= 0:
            sys.exit(f'[RED] oot_pad_overlay: glyph slot of {g} not found once in the font')
        offs[act] = o
    with open(out_dir / 'font.lib', 'wb') as fh:
        for k, _, _ in labels:
            for act, _g in GLYPHS: fh.write(pad(blobs[(k, act)]))
    # what is where
    lines = ['paths\t' + bntx_rel + '\t' + BFOTF_PATH, f'font\t{len(GLYPHS)}\t{slot}\t{len(base)}']
    pos = 0
    for i, (name, act) in enumerate(zip(TEX_ORDER, TEX_ACTIONS)):
        mip0, size = meta[name]
        lines.append(f'tex\t{act}\t{pos}\t{mip0}\t{size}'); pos += size
    lines.append(f'texlib\t{pos}')
    for i, (act, _g) in enumerate(GLYPHS): lines.append(f'glyph\t{act}\t{i}\t{offs[act]}')
    (out_dir / 'slots.tsv').write_text('\n'.join(lines) + '\n')
    (out_dir / 'labels.tsv').write_text(''.join(f'{k}\n' for k, _, _ in labels), encoding='utf-8')


def orig_bntx_path_of(tmp: Path) -> Path:
    return tmp / 'common_orig.bntx'



def patch_bfotf(orig_otf_bytes: bytes, rstb_limit: int, layout: str) -> bytes:
    orig_otf = TTFont(io.BytesIO(orig_otf_bytes))
    orig_gs = orig_otf.getGlyphSet()
    otf = TTFont(io.BytesIO(orig_otf_bytes))
    gs = otf.getGlyphSet()

    if layout == 'playstation':
        outer_face = _ensure_winding(_split_contours(gs['uniE040'])[-1], ccw=True)
        cx, cy = 320.0, 301.0
        _set_glyph_ops(otf, 'uniE040', list(outer_face) + _ps_cross_ops(cx, cy, half=152, arm=68))
        _set_glyph_ops(otf, 'uniE041', list(outer_face) + _circle_ops(cx, cy, 152, ccw=False) + _circle_ops(cx, cy, 90, ccw=True))
        _set_glyph_ops(otf, 'uniE042', list(outer_face) + _rrect_ops(cx - 134, cy - 134, cx + 134, cy + 134, 24, ccw=False) + _rrect_ops(cx - 74, cy - 74, cx + 74, cy + 74, 8, ccw=True))
        ty = cy - 16.0
        tri_out = [(cx, ty + 162.0), (cx - 152.0, ty - 102.0), (cx + 152.0, ty - 102.0)]
        tri_in = [(cx, ty + 74.0), (cx - 70.0, ty - 48.0), (cx + 70.0, ty - 48.0)]
        _set_glyph_ops(otf, 'uniE043', list(outer_face) + _rounded_polygon_ops(tri_out, 16.0, ccw=False) + _rounded_polygon_ops(tri_in, 6.0, ccw=True))

    lbls = ('L1', 'R1', 'L2', 'R2') if layout == 'playstation' else ('LB', 'RB', 'LT', 'RT')
    for gname, lbl, cx, cy, sc in (
        ('uniE044', lbls[0], 396.0, 297.0, 0.92),
        ('uniE045', lbls[1], 344.0, 297.0, 0.92),
        ('uniE046', lbls[2], 378.0, 286.0, 0.86),
        ('uniE047', lbls[3], 342.0, 286.0, 0.86),
    ):
        plate = _ensure_winding(_split_contours(gs[gname])[-1], ccw=True)
        _set_glyph_ops(otf, gname, list(plate) + _label_ops(orig_gs, lbl, cx, cy, sc))

    circle_plus = _ensure_winding(_split_contours(gs['uniE04B'])[0], ccw=True)
    px, py = 300.0, 300.0
    ops_plus = list(circle_plus)
    for dy in (90.0, 0.0, -90.0):
        ops_plus.extend(_rrect_ops(px - 130.0, py + dy - 24.0, px + 130.0, py + dy + 24.0, 18.0, ccw=False))
    _set_glyph_ops(otf, 'uniE04B', ops_plus)

    ops_minus = list(circle_plus)
    ops_minus.extend(_rrect_ops(px - 44.0, py - 116.0, px + 126.0, py + 54.0, 14.0, ccw=False))
    ops_minus.extend(_rrect_ops(px - 10.0, py - 82.0, px + 92.0, py + 20.0, 4.0, ccw=True))
    ops_minus.extend(_poly_ops([
        (px - 126.0, py + 116.0), (px - 126.0, py - 44.0), (px - 92.0, py - 44.0),
        (px - 92.0, py + 82.0), (px + 44.0, py + 82.0), (px + 44.0, py + 116.0),
    ], ccw=False))
    _set_glyph_ops(otf, 'uniE04C', ops_minus)

    # Keep the encrypted BFOTF inside the game's ResourceSizeTable entry without rewriting RSTB.
    name_tbl: object = otf['name']
    name_tbl.names = [r for r in name_tbl.names if r.nameID in (1, 2, 4, 6) and r.platformID == 3]  # type: ignore[attr-defined]
    if 'DSIG' in otf:
        del otf['DSIG']
    buf = io.BytesIO()
    otf.save(buf)
    new_otf = buf.getvalue()
    hdr = b'\x7f\x9a\x02\x18' + struct.pack('>I', len(new_otf))
    plain = hdr + new_otf
    if len(plain) > rstb_limit:
        sys.exit(f'[RED] oot_pad_overlay: {layout} BFOTF size {len(plain)} exceeds RSTB limit {rstb_limit}')
    return bytes(b ^ BFOTF_KEY[i % 4] for i, b in enumerate(plain))


def extract_bntx_list(bntx: bytes) -> list[str]:
    if bntx[:4] != b'BNTX':
        sys.exit('[RED] oot_pad_overlay: Common BNTX missing BNTX header')
    cnt = struct.unpack_from('<I', bntx, 0x24)[0]
    ptrs_off = struct.unpack_from('<Q', bntx, 0x28)[0]
    rows: list[str] = []
    for i in range(cnt):
        o = struct.unpack_from('<Q', bntx, ptrs_off + i * 8)[0]
        noff = struct.unpack_from('<Q', bntx, o + 0x60)[0]
        slen = struct.unpack_from('<H', bntx, noff)[0]
        name = bntx[noff + 2:noff + 2 + slen].decode('utf-8', 'replace')
        if name not in WANT_TEXTURES:
            continue
        bfmt, _, w, h = struct.unpack_from('<IIII', bntx, o + 0x1c)
        layout = struct.unpack_from('<I', bntx, o + 0x34)[0]
        sz = struct.unpack_from('<I', bntx, o + 0x50)[0]
        s0, s1, s2, s3 = struct.unpack_from('<BBBB', bntx, o + 0x58)
        mip0 = struct.unpack_from('<Q', bntx, struct.unpack_from('<Q', bntx, o + 0x70)[0])[0]
        rows.append(f'{name} {w} {h} {bfmt:x} {layout} {sz} {mip0} {s0} {s1} {s2} {s3}\n')
    if len(rows) < len(WANT_TEXTURES):
        sys.exit(f'[RED] oot_pad_overlay: expected {len(WANT_TEXTURES)} textures in Common BNTX, found {len(rows)}')
    return rows


def compile_bntx_tool(cache_dir: Path) -> Path:
    srcs = [
        REPO / 'dm/tools/oot_pad_overlay.m',
        REPO / 'dm/gfx/tex/nvn_deswizzle.c',
        REPO / 'dm/gfx/nvn/nvn_tex.c',
    ]
    h = hashlib.sha256()
    for s in srcs + [REPO / 'dm/gfx/tex/nvn_deswizzle.h', REPO / 'dm/gfx/nvn/nvn_tex.h']:
        h.update(s.read_bytes())
    key = h.hexdigest()[:16]
    exe = cache_dir / 'oot_pad_overlay'
    stamp = cache_dir / 'oot_pad_overlay.key'
    if exe.is_file() and stamp.is_file() and stamp.read_text().strip() == key:
        return exe
    cache_dir.mkdir(parents=True, exist_ok=True)
    cmd = [
        'xcrun', 'clang', '-fobjc-arc', '-O2', '-I', str(REPO),
        '-framework', 'Foundation', '-framework', 'CoreGraphics', '-framework', 'CoreText',
        '-framework', 'ImageIO', '-framework', 'Metal',
        *(str(s) for s in srcs), '-o', str(exe),
    ]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode:
        sys.exit(f'[RED] oot_pad_overlay: clang failed ({r.returncode}): {(r.stderr or r.stdout).strip()[-1500:]}')
    stamp.write_text(f'{key}\n')
    return exe


def build(romfs: Path, out_root: Path, cache_dir: Path | None) -> None:
    game_dir = REPO / 'dm/games/0400486024DEC000'
    ps_art = game_dir / 'controller_dualsense.png'
    xb_art = game_dir / 'controller_xbox.png'
    for p in (ps_art, xb_art):
        if not p.is_file():
            sys.exit(f'[RED] oot_pad_overlay: missing contributor artwork {p}')

    with tempfile.TemporaryDirectory() as tmp_str:
        tmp = Path(tmp_str)
        zs = ZstdHelper(tmp)
        sarc = zs.decompress(rfs.open(f'{romfs}/{ZSDIC_PATH}', 'rb').read(), max_size=32 << 20)
        zsdic = parse_sarc(sarc)['zs.zsdic']

        orig_enc = zs.decompress(rfs.open(f'{romfs}/{BFOTF_PATH}', 'rb').read(), zsdic=zsdic, max_size=4 << 20)
        orig_dec = bytes(b ^ BFOTF_KEY[i % 4] for i, b in enumerate(orig_enc))
        if orig_dec[:4] != b'\x7f\x9a\x02\x18':
            sys.exit('[RED] oot_pad_overlay: unexpected External.bfotf header')
        rstb_limit = rstb_limit_for(romfs, zs, BFOTF_PATH[:-3], max(14856, len(orig_enc)))
        for layout in ('playstation', 'xbox'):
            enc = patch_bfotf(orig_dec[8:], rstb_limit, layout)
            out_f = out_root / f'overlay_{layout}' / BFOTF_PATH
            out_f.parent.mkdir(parents=True, exist_ok=True)
            out_f.write_bytes(zs.compress(enc, zsdic=zsdic, level=19))
        bntx_rel = find_romfs_file(romfs, 'UI/Layout2Archive', 'Common.Product.', '.bntx.zs')
        bntx_raw = zs.decompress(rfs.open(f'{romfs}/{bntx_rel}', 'rb').read(), zsdic=zsdic, max_size=512 << 20)
        orig_bntx_path = tmp / 'common_orig.bntx'
        list_path = tmp / 'list.tsv'
        ps_bntx_path = tmp / 'common_playstation.bntx'
        xb_bntx_path = tmp / 'common_xbox.bntx'
        orig_bntx_path.write_bytes(bntx_raw)
        list_path.write_text(''.join(extract_bntx_list(bntx_raw)))

        exe = compile_bntx_tool(cache_dir or tmp)
        r = subprocess.run([str(exe), str(orig_bntx_path), str(list_path), str(ps_art), str(xb_art),
                            str(ps_bntx_path), str(xb_bntx_path)], capture_output=True, text=True)
        if r.returncode:
            sys.exit(f'[RED] oot_pad_overlay: texture patch failed ({r.returncode}): {(r.stderr or r.stdout).strip()[-1500:]}')

        for layout, path in (('playstation', ps_bntx_path), ('xbox', xb_bntx_path)):
            out_b = out_root / f'overlay_{layout}' / bntx_rel
            out_b.parent.mkdir(parents=True, exist_ok=True)
            out_b.write_bytes(zs.compress(path.read_bytes(), zsdic=zsdic, level=19))

        build_keys_library(out_root / 'overlay_keys', orig_dec, bntx_raw, bntx_rel, list_path, exe, tmp)

    print(f'oot_pad_overlay: wrote overlay_playstation, overlay_xbox and overlay_keys in {out_root} ({len(WANT_TEXTURES)} textures + External.bfotf)')


def main(argv: list[str] | None = None) -> None:
    ap = argparse.ArgumentParser(description='Generate PlayStation and Xbox RomFS icon overlays for Ocarina of Time')
    ap.add_argument('romfs', help='RomFS image or extracted folder')
    ap.add_argument('out_root', help='output folder receiving overlay_playstation/ and overlay_xbox/')
    ap.add_argument('--cache-dir', help='directory caching the compiled oot_pad_overlay binary')
    a = ap.parse_args(argv)
    build(Path(os.path.expanduser(a.romfs)).resolve(), Path(os.path.expanduser(a.out_root)).resolve(),
          Path(os.path.expanduser(a.cache_dir)).resolve() if a.cache_dir else None)


if __name__ == '__main__':
    main()
