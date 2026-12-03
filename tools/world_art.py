#!/usr/bin/env python3
"""Thư viện dựng hình thế giới từ ảnh gốc trong art_src/ (không chạy trực tiếp, xem build_world.py).

Làm 4 việc:
  1. Đọc ảnh vật thể (cây, nhà...) trong art_src/world/, xóa mảnh vụn thừa, cắt sát viền, thu phóng theo catalog.
  2. Dựng ô nền 44x44 pixel (16 đơn vị thế giới) liền mạch từ các ảnh ground_*, kèm biến thể và bản nhuộm màu
     (cỏ khô, đất lầy, đá tối).
  3. Dựng ô chuyển tiếp: chỗ cát gặp nước, đất gặp cỏ... viền được vẽ lượn tự nhiên, mỗi kiểu ghép chỉ vẽ một lần.
  4. Gói tất cả (ô nền, vật thể, biểu tượng vật phẩm) thành một ảnh atlas + file tọa độ.

Mật độ ảnh: PPU = 2.75 pixel ảnh mỗi đơn vị thế giới (ô 16 đơn vị = 44 pixel).
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art_src"

TILE = 16          # đơn vị thế giới mỗi ô
TILE_PX = 44       # pixel ảnh mỗi ô nền
PPU = TILE_PX / TILE
ITEM_PX = 48       # cạnh biểu tượng vật phẩm trong atlas

CATALOG = json.load(open(SRC / "world_catalog.json", encoding="utf-8"))["world"]


# ------------------------------------------------------------------ vật thể
def _premult_resize(im, size, resample=Image.LANCZOS):
    return im.convert("RGBa").resize(size, resample).convert("RGBA")


def clean_sprite(im, min_frac=0.05):
    """Xóa các mảnh vụn rời (dấu vết cắt từ bảng ảnh), rồi cắt sát viền."""
    a = np.array(im.convert("RGBA"))
    opaque = a[..., 3] > 16
    joined = ndimage.binary_dilation(opaque, iterations=3)
    lab, n = ndimage.label(joined)
    if n > 1:
        sizes = ndimage.sum(opaque, lab, range(1, n + 1))
        keep = [i + 1 for i, s in enumerate(sizes) if s >= sizes.max() * min_frac]
        a[~np.isin(lab, keep)] = 0
    ys, xs = np.where(a[..., 3] > 16)
    a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    return Image.fromarray(a)


def load_object(name):
    im = clean_sprite(Image.open(SRC / "world" / f"{name}.png"))
    scale = CATALOG.get(name, {}).get("scale", 1)
    if scale != 1:
        im = _premult_resize(im, (max(1, round(im.width * scale)), max(1, round(im.height * scale))))
    return im


def portal_off(im):
    """Cổng dịch chuyển chưa kích hoạt: tinh thể và vầng sáng xanh tắt đi (xám tối)."""
    a = np.array(im.convert("RGBA"))
    hsv = np.array(Image.fromarray(a[..., :3]).convert("HSV")).astype(float)
    h = hsv[..., 0] / 255
    glow = (h > 0.42) & (h < 0.72) & (hsv[..., 1] > 70)
    hsv[glow, 1] *= 0.12
    hsv[glow, 2] *= 0.62
    hsv[~glow, 1] *= 0.55
    hsv[~glow, 2] *= 0.78
    rgb = np.array(Image.fromarray(hsv.clip(0, 255).astype(np.uint8), "HSV").convert("RGB"))
    out = np.dstack([rgb, a[..., 3]])
    return Image.fromarray(out)


def _hsv(im):
    a = np.array(im.convert("RGBA"))
    return a, np.array(Image.fromarray(a[..., :3]).convert("HSV")).astype(float)


def _from_hsv(a, hsv):
    rgb = np.array(Image.fromarray(hsv.clip(0, 255).astype(np.uint8), "HSV").convert("RGB"))
    return Image.fromarray(np.dstack([rgb, a[..., 3]]))


def derive_sprite(spec, src_im):
    """Tạo hình mới từ hình gốc bằng đổi màu.
    mode "tint": đổi hue/độ bão hòa/độ sáng cho cả hình (cây đầm lầy).
    mode "shift": chỉ đổi màu các pixel nằm trong dải hue [lo, hi] (đổi màu mái nhà, giữ nguyên gỗ và cửa sổ).
    """
    a, hsv = _hsv(src_im)
    if spec["mode"] == "tint":
        hsv[..., 0] = spec["hue"] * 255
        hsv[..., 1] *= spec["sat"]
        hsv[..., 2] *= spec["val"]
        return _from_hsv(a, hsv)
    h, sat, val = hsv[..., 0] / 255, hsv[..., 1] / 255, hsv[..., 2] / 255
    lo, hi = spec["lo"], spec["hi"]
    m = ((h >= lo) | (h <= hi)) if lo > hi else ((h >= lo) & (h <= hi))
    m &= (sat > spec.get("min_sat", 0.25)) & (val <= spec.get("max_val", 1.0))
    hsv[..., 0][m] = spec["to"] * 255
    hsv[..., 1][m] *= spec.get("sat_mul", 1.0)
    hsv[..., 2][m] *= spec.get("val_mul", 1.0)
    return _from_hsv(a, hsv)


def load_item(stem):
    im = Image.open(SRC / "items" / f"{stem}.png").convert("RGBA")
    ys, xs = np.where(np.array(im)[..., 3] > 16)
    im = im.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
    s = ITEM_PX / max(im.size)
    return _premult_resize(im, (max(1, round(im.width * s)), max(1, round(im.height * s))), Image.BOX)


# ------------------------------------------------------------------ nền
def _crop_ground(name, margin=6):
    a = np.array(Image.open(SRC / "world" / f"{name}.png").convert("RGBA"))
    h, w = a.shape[:2]
    a = a[margin:h - margin, margin:w - margin]
    s = min(a.shape[:2])
    y0, x0 = (a.shape[0] - s) // 2, (a.shape[1] - s) // 2
    return a[y0:y0 + s, x0:x0 + s, :3]


def _to_tile(rgb):
    return np.array(Image.fromarray(rgb).resize((TILE_PX, TILE_PX), Image.LANCZOS)).astype(float)


def make_seamless(t):
    """Làm ô nền ghép liền không thấy mối: trộn ô với chính nó dịch nửa ô, đậm dần về phía viền."""
    h, w = t.shape[:2]
    r = np.roll(t, (h // 2, w // 2), (0, 1))
    y, x = np.mgrid[0:h, 0:w]
    d = np.maximum(np.abs((x + 0.5) / w - 0.5), np.abs((y + 0.5) / h - 0.5)) * 2
    m = np.clip((d - 0.45) / 0.5, 0, 1)
    m = m * m * (3 - 2 * m)
    return t * (1 - m[..., None]) + r * m[..., None]


def tint(t, hue, sat_mul, val_mul):
    hsv = np.array(Image.fromarray(t.clip(0, 255).astype(np.uint8)).convert("HSV")).astype(float)
    if hue is not None:
        hsv[..., 0] = hue * 255
    hsv[..., 1] *= sat_mul
    hsv[..., 2] *= val_mul
    return np.array(Image.fromarray(hsv.clip(0, 255).astype(np.uint8), "HSV").convert("RGB")).astype(float)


def _variants(t, n):
    """Tạo n biến thể bằng lật và xoay (ô đã liền mạch nên lật xoay vẫn ghép được)."""
    ops = [lambda a: a, np.fliplr, np.flipud, lambda a: np.rot90(a, 2),
           lambda a: a.transpose(1, 0, 2), lambda a: np.rot90(a, 1), lambda a: np.rot90(a, 3),
           lambda a: np.fliplr(a.transpose(1, 0, 2))]
    return [np.ascontiguousarray(ops[i % len(ops)](t)) for i in range(n)]


# Mỗi loại nền: ký tự trong map, tên tile trong atlas, ưu tiên (thấp -> cao), có bị chặn không.
# Loại ưu tiên cao "lấn" sang ô ưu tiên thấp bên cạnh bằng viền lượn.
TERRAIN_ORDER = ["w", "l", "g", "m", "d", "e", "M", "r", "R", "s", "t", "c", "f"]
PRIORITY = {c: i for i, c in enumerate(TERRAIN_ORDER)}
NO_BLEED = {"w", "l", "f"}          # nước và ván gỗ không lấn sang ô khác (ván gỗ giữ mép thẳng)
BLOCKED = {"w", "l", "M"}
WATER = {"w", "l"}
TERRAIN_NAME = {"g": "grass", "m": "swamp", "d": "dry", "e": "earth", "M": "rock_dark", "r": "stone",
                "R": "stone_moss", "s": "sand", "t": "dirt", "c": "cobble", "f": "wood",
                "w": "water", "l": "lily"}


def build_terrain():
    """Trả về {ký tự: danh sách biến thể (hoặc khung hình nếu là nước)} gồm mảng float 44x44x3."""
    g = make_seamless(_to_tile(_crop_ground("ground_grass")))
    gf = _to_tile(_crop_ground("ground_grass_flowers"))
    deep = make_seamless(_to_tile(_crop_ground("ground_water_deep")))
    deep1 = np.roll(deep, (5, 3), (0, 1))
    lily = _to_tile(_crop_ground("ground_water_lily"))
    # sen: viền ô hòa về màu nước để ghép với ô nước thường không lộ mối
    yy, xx = np.mgrid[0:TILE_PX, 0:TILE_PX]
    edge = np.minimum(np.minimum(xx, TILE_PX - 1 - xx), np.minimum(yy, TILE_PX - 1 - yy)).astype(float)
    em = np.clip(1 - edge / 9, 0, 1)[..., None]
    lily0 = lily * (1 - em) + deep * em
    lily1 = np.roll(lily0, (5, 3), (0, 1))

    sand_a = make_seamless(_to_tile(_crop_ground("ground_sand_light")))
    dark = make_seamless(_to_tile(_crop_ground("ground_cobble_dark")))
    planks = _to_tile(_crop_ground("ground_wood_planks", margin=4))

    t = {
        "g": _variants(g, 15) + [gf],
        "d": _variants(tint(g, 0.15, 0.78, 1.0), 4),
        "m": _variants(tint(g, 0.36, 0.62, 0.58), 4),
        "t": _variants(make_seamless(_to_tile(_crop_ground("ground_dirt_light"))), 4),
        "e": _variants(make_seamless(_to_tile(_crop_ground("ground_dirt_brown"))), 4),
        "s": _variants(sand_a, 4),
        "r": _variants(make_seamless(_to_tile(_crop_ground("ground_stone_grey"))), 4),
        "R": _variants(make_seamless(_to_tile(_crop_ground("ground_stone_mossy"))), 3),
        "c": _variants(make_seamless(_to_tile(_crop_ground("ground_cobble_light"))), 4),
        "M": _variants(tint(dark, None, 0.8, 0.68), 3),
        "f": [planks, np.fliplr(planks)],
        "w": [deep, deep1],
        "l": [lily0, lily1],
    }
    return t


# ------------------------------------------------------------------ chuyển tiếp giữa các loại nền
DIRS = [(0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1)]  # N NE E SE S SW W NW
S = TILE_PX
_Y, _X = np.mgrid[0:S, 0:S].astype(float)


def _noise(t, ph):
    """Nhiễu lặp theo chu kỳ đúng một ô, để viền nối liền giữa hai ô cạnh nhau."""
    k = 2 * np.pi * t / S
    return 0.5 * np.sin(2 * k + ph[0]) + 0.3 * np.sin(3 * k + ph[1]) + 0.2 * np.sin(5 * k + ph[2])


def _smooth(x, a, b):
    u = np.clip((x - a) / (b - a), 0, 1)
    return u * u * (3 - 2 * u)


def _phases(u, salt):
    r = np.random.default_rng(ord(u) * 131 + salt)
    return r.uniform(0, 2 * np.pi, 3)


def _bleed_mask(nb, u):
    """Vùng của loại nền [u] lấn vào ô này, theo 8 ô lân cận [nb] (cùng thứ tự DIRS)."""
    B, A = 8.0, 4.5
    is_u = [c == u for c in nb]
    N, NE, E, SE, Sd, SW, W, NW = is_u
    m = np.zeros((S, S))

    def edge(across, along, depth_ph, start_cont, end_cont):
        wl = 1.0 if start_cont else _smooth(along, 0, 9)
        wr = 1.0 if end_cont else _smooth(S - 1 - along, 0, 9)
        depth = (B + A * _noise(along, depth_ph)) * wl * wr
        return np.clip(depth - across + 0.5, 0, 1)

    if N:
        m = np.maximum(m, edge(_Y, _X, _phases(u, 1), W or NW, E or NE))
    if Sd:
        m = np.maximum(m, edge(S - 1 - _Y, _X, _phases(u, 2), W or SW, E or SE))
    if E:
        m = np.maximum(m, edge(S - 1 - _X, _Y, _phases(u, 3), N or NE, Sd or SE))
    if W:
        m = np.maximum(m, edge(_X, _Y, _phases(u, 4), N or NW, Sd or SW))

    def corner(cx, cy, salt):
        r = B * 1.25 + A * 0.7 * _noise(_X + _Y, _phases(u, salt))
        return np.clip(r - np.hypot(_X - cx, _Y - cy) + 0.5, 0, 1)

    if NE and not N and not E:
        m = np.maximum(m, corner(S - 0.5, -0.5, 5))
    if SE and not Sd and not E:
        m = np.maximum(m, corner(S - 0.5, S - 0.5, 6))
    if SW and not Sd and not W:
        m = np.maximum(m, corner(-0.5, S - 0.5, 7))
    if NW and not N and not W:
        m = np.maximum(m, corner(-0.5, -0.5, 8))
    return m


def canon_signature(nb):
    """Bỏ các ô chéo không ảnh hưởng tới hình ô chuyển tiếp, để nhiều vị trí dùng chung một ô."""
    n = list(nb)
    for ci, (a, b) in {1: (0, 2), 3: (2, 4), 5: (4, 6), 7: (6, 0)}.items():
        if n[ci] and n[a] == n[ci] and n[b] == n[ci]:
            n[ci] = ""
    return tuple(n)


def make_transition(base, nb, terrain, is_water):
    """Ô nền [base] (mảng float) có các loại nền ưu tiên cao ở [nb] lấn vào mép."""
    out = base.copy()
    uppers = sorted({c for c in nb if c}, key=lambda c: PRIORITY[c])
    for u in uppers:
        m = _bleed_mask(nb, u)
        hard = m > 0.5
        tex = terrain[u][0]
        rim = hard & ~ndimage.binary_erosion(hard, iterations=1, border_value=1)
        col = tex.copy()
        col[rim] *= 0.84                                   # nét sẫm mảnh quanh mép
        mm = m[..., None]
        out = out * (1 - mm) + col * mm
        if is_water:                                       # bọt trắng mỏng ở phía nước
            foam = ndimage.binary_dilation(hard, iterations=2) & ~hard
            out[foam] = out[foam] * 0.62 + 255 * 0.38
    return out


# ------------------------------------------------------------------ atlas
class Atlas:
    def __init__(self, width=2048, pad=2):
        self.width, self.pad = width, pad
        self.items = []  # (tên, ảnh RGBA)

    def add(self, name, im):
        assert all(n != name for n, _ in self.items), f"trùng tên atlas: {name}"
        self.items.append((name, im.convert("RGBA")))

    def pack(self):
        order = sorted(self.items, key=lambda it: (-it[1].height, it[0]))
        x = y = row_h = 0
        placed = {}
        for name, im in order:
            w, h = im.size
            if x + w + self.pad > self.width:
                x, y, row_h = 0, y + row_h + self.pad, 0
            placed[name] = (x + self.pad // 2, y + self.pad // 2, w, h)
            x += w + self.pad
            row_h = max(row_h, h)
        height = y + row_h + self.pad
        height = (height + 7) // 8 * 8
        sheet = Image.new("RGBA", (self.width, height), (0, 0, 0, 0))
        by_name = dict(self.items)
        for name, (px, py, _, _) in placed.items():
            sheet.paste(by_name[name], (px, py))
        meta = {n: {"x": p[0], "y": p[1], "w": p[2], "h": p[3]} for n, p in placed.items()}
        return sheet, meta
