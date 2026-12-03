#!/usr/bin/env python3
"""THIẾT KẾ MAP Vùng Điện Áp (160x112 ô). Đây là nguồn gốc của map: sửa bố cục ở đây rồi chạy build_world.py.

Không chạy trực tiếp. build_world.py gọi build_layout() để lấy bố cục, rồi dựng atlas, ô chuyển tiếp và file JSON.

Bố cục (x sang phải, y xuống dưới, đơn vị ô). Cả map là 160x112, một màn hình nhìn thấy khoảng 24x11 ô:

        Đầm Lầy Sấm (32..126, 6..36) ---- cầu gỗ ---->  Hang Lôi Ngư (126..154, 6..44)
                    |  đường bắc
    Rừng Khô    Làng Tĩnh Điện (54..106, 38..82)  -- đường đông -->  Mỏ Đá (114..154, 44..96)
    (6..50, 26..88)   (lớn: 5 phố đá lát, sân chợ, 13 nhà, lò rèn, cối xay, ao)
                    |  đường nam
    Rừng Khởi Đầu: phần còn lại. Điểm xuất phát (26, 98) ở góc tây nam; hồ lớn có bến tàu ở đông nam.

Nguyên tắc mật độ (đã giảm so với bản đầu theo góp ý "cây đá hơi dày"):
  - Cây mọc thành từng lùm (nhiễu tần thấp quyết định chỗ nào là rừng), giữa các lùm là đồng cỏ thoáng.
  - Khoảng cách tối thiểu giữa hai cây 3.1 ô trong lùm, 8 ô với cây lẻ ngoài đồng; đá lớn cách nhau 7+ ô.
  - Hoa và cỏ rải theo cụm nhỏ, không rải đều.

Quy ước:
  - ground: lưới ký tự loại nền (g cỏ, d cỏ khô, m đất lầy, t đường đất, e đất nâu, s cát, r đá, R đá rêu,
    c đá lát, M đá tối chặn, f ván gỗ, w nước, l nước có sen). Xem TERRAIN_ORDER trong world_art.py.
  - objects: "t" là tên hình (khóa trong art_src/world_catalog.json, hoặc DERIVED, hoặc item_<tên>), (x, y) là ô
    trên-trái của phần chân. Phần chân (cỡ, ô nào đặc) lấy từ catalog và tự ghi vào lưới va chạm.
"""
from collections import deque

import numpy as np
from scipy import ndimage
from scipy.ndimage import binary_erosion, gaussian_filter

import world_art as wa
import map_extras

W, H = 160, 112
BAND = 5                                  # dải rừng chắn quanh rìa map
CAT = wa.CATALOG


def _shift(src, to, **kw):
    return {"src": src, "mode": "shift", "lo": 0.5, "hi": 0.75, "to": to, "max_val": 0.72, **kw}


def _roof(to):
    return {"src": "building_house_red_tudor", "mode": "shift", "lo": 0.94, "hi": 0.03, "min_sat": 0.55, "to": to}


# Hình suy ra bằng đổi màu hình gốc (tạo trong build_world.py)
DERIVED = {
    "tree_oak_swamp": {"src": "tree_oak_green", "mode": "tint", "hue": 0.34, "sat": 0.70, "val": 0.62},
    "tree_pine_swamp": {"src": "tree_pine_large", "mode": "tint", "hue": 0.36, "sat": 0.65, "val": 0.66},
    "tree_bushy_swamp": {"src": "tree_bushy_round", "mode": "tint", "hue": 0.34, "sat": 0.70, "val": 0.60},
    "building_house_green_cottage": _shift("building_house_blue_cottage", 0.33),
    "building_house_orange_cottage": _shift("building_house_blue_cottage", 0.07, val_mul=1.15),
    "building_house_purple_cottage": _shift("building_house_blue_cottage", 0.78),
    "building_house_green_manor": _shift("building_house_blue_manor", 0.35),
    "building_house_purple_manor": _shift("building_house_blue_manor", 0.80),
    "building_house_blue_tudor": _roof(0.60),
    "building_house_purple_tudor": _roof(0.80),
    "building_house_gold_tudor": _roof(0.10),
}

ZONES = [  # (id, tên, (x0, y0, x1, y1), điểm đặt nhãn trên bản đồ)
    ("cave", "Hang Lôi Ngư", (126, 6, 154, 44), (140, 17)),
    ("swamp", "Đầm Lầy Sấm", (32, 6, 126, 36), (62, 12)),
    ("village", "Làng Tĩnh Điện", (54, 38, 106, 82), (80, 45)),
    ("quarry", "Mỏ Đá", (114, 44, 154, 96), (134, 54)),
    ("dry", "Rừng Khô", (6, 26, 50, 88), (26, 34)),
    ("start", "Rừng Khởi Đầu", (6, 6, 154, 106), (34, 102)),
]
BASE = {"start": "g", "dry": "d", "village": "g", "quarry": "r", "swamp": "m", "cave": "R"}

SPAWN = (26, 98)
# (id, tên, x, y): (x, y) là ô GIỮA của chân cổng. Chân cổng rộng 3 ô: x-1 và x+1 chặn, x ở giữa đi qua được.
TELEPORTERS = [
    ("village", "Làng Tĩnh Điện", 80, 53),
    ("dry", "Rừng Khô", 22, 54),
    ("quarry", "Mỏ Đá", 130, 70),
    ("swamp", "Đầm Lầy Sấm", 80, 20),
    ("cave", "Cửa Hang Lôi Ngư", 140, 32),
]

# Hàng rào làng: x 57..103, y 42..79; cổng bắc/nam rộng 6 ô ở giữa, cổng tây/đông rộng 5 ô.
VX0, VX1, VY0, VY1 = 57, 103, 42, 79


def build_layout(seed=20261201):
    rng = np.random.default_rng(seed)
    ground = np.full((H, W), "g", dtype="<U1")
    solid = np.zeros((H, W), bool)
    occ = np.zeros((H, W), bool)          # ô đã có vật thể chặn (không đặt chồng)
    dec = np.zeros((H, W), bool)          # ô đã có đồ trang trí không chặn
    protect = np.zeros((H, W), bool)      # ô giữ trống: đường, sân, quanh cổng, điểm tham quan
    objects = []
    YS, XS = np.mgrid[0:H, 0:W].astype(float)
    _nc = {}

    def fnoise(s, sigma):
        if (s, sigma) not in _nc:
            f = gaussian_filter(np.random.default_rng(seed + s).normal(size=(H, W)), sigma)
            _nc[(s, sigma)] = f / f.std()
        return _nc[(s, sigma)]

    NX, NY = fnoise(1, 5), fnoise(2, 5)

    def blob(cx, cy, rx, ry, warp=1.6, s=0):
        n1, n2 = fnoise(100 + s, 2.5), fnoise(200 + s, 2.5)
        return (((XS - cx + warp * n1) / rx) ** 2 + ((YS - cy + warp * n2) / ry) ** 2) <= 1.0

    def rrect(x0, y0, x1, y1, r=7, warp=3.2):
        xs, ys = XS + warp * NX, YS + warp * NY
        cx, cy, hx, hy = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2, (y1 - y0) / 2
        qx, qy = np.abs(xs - cx) - (hx - r), np.abs(ys - cy) - (hy - r)
        d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
        return d < 0

    def rect(x0, y0, x1, y1):
        m = np.zeros((H, W), bool)
        m[y0:y1 + 1, x0:x1 + 1] = True
        return m

    def inb(x, y):
        return 0 <= x < W and 0 <= y < H

    # ============================================================ vùng
    zone = np.full((H, W), "start", dtype="<U7")
    for zid in ("dry", "swamp", "cave", "quarry", "village"):
        r = next(z for z in ZONES if z[0] == zid)[2]
        village = zid == "village"
        zone[rrect(*r, r=4 if village else 9, warp=1.0 if village else 3.2)] = zid
    for zid, ch in BASE.items():
        ground[zone == zid] = ch
    patch = fnoise(7, 3.6)
    ground[(zone == "dry") & (patch > 1.2)] = "e"
    ground[(zone == "quarry") & (patch > 0.85) & (patch < 1.5)] = "e"
    ground[(zone == "start") & (patch < -1.65)] = "e"
    ground[(zone == "swamp") & (fnoise(8, 3) > 1.15)] = "R"
    ground[(zone == "cave") & (patch > 0.6)] = "r"

    # ============================================================ đường
    def road(points, width=1.5, wobble=0.9, s=0):
        r = np.random.default_rng(seed + 300 + s)
        mask = np.zeros((H, W), bool)
        off = 0.0
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            n = int(max(abs(x1 - x0), abs(y1 - y0))) * 3
            horiz = abs(x1 - x0) >= abs(y1 - y0)
            for i in range(n + 1):
                t = i / max(1, n)
                off = float(np.clip(off + r.normal(0, 0.12), -wobble, wobble))
                x = x0 + (x1 - x0) * t + (0 if horiz else off)
                y = y0 + (y1 - y0) * t + (off if horiz else 0)
                mask |= ((XS - x) ** 2 + (YS - y) ** 2) <= width ** 2
        return mask

    ROADS = [
        ([SPAWN, (34, 95), (44, 93), (54, 92), (64, 90), (74, 88), (80, 86), (80, 80)], 1.8),   # xuất phát -> làng
        ([(80, 42), (80, 34), (79, 28), (80, 23)], 1.8),                                         # làng -> đầm lầy
        ([(57, 60), (48, 59), (40, 57), (32, 55), (24, 55), (22, 56)], 1.8),                     # làng -> rừng khô
        ([(103, 60), (112, 62), (120, 66), (128, 70)], 1.8),                                     # làng -> mỏ đá
        ([(80, 24), (92, 24), (104, 23), (116, 25), (124, 27), (131, 31), (137, 34), (140, 35)], 1.6),  # đầm lầy -> hang
        ([(130, 70), (133, 62), (137, 54), (140, 49)], 1.5),                                     # mỏ đá -> cửa hầm
        ([(32, 55), (28, 46), (22, 38)], 1.3),                                                   # rừng khô -> phế tích
        ([(66, 90), (80, 97), (96, 100), (110, 101), (116, 100)], 1.5),                          # nhánh ra hồ lớn
        ([(44, 93), (46, 84), (44, 78)], 1.2),                                                   # tới trại thợ săn
        ([(100, 100), (100, 94), (100, 91)], 1.2),                                               # tới đền cổ
    ]
    path = np.zeros((H, W), bool)
    for i, (pts, wd) in enumerate(ROADS):
        path |= road(pts, width=wd, s=i)
    plaza = blob(80, 60, 11.0, 7.0, warp=0.8, s=1)
    village_in = rect(VX0, VY0, VX1, VY1)
    cobble = (plaza | rect(78, VY0, 82, 56) | rect(78, 64, 82, VY1) | rect(VX0, 58, 72, 62)
              | rect(88, 58, VX1, 62) | rect(84, 54, 100, 58))
    protect |= path | plaza | village_in
    path_plain = path & ~village_in

    pads = np.zeros((H, W), bool)           # sân đá dưới chân mỗi cổng dịch chuyển
    for _, _, tx, ty in TELEPORTERS:
        pads |= blob(tx, ty + 1.2, 4.4, 3.0, warp=0.5, s=10 + tx)
        protect |= blob(tx, ty + 1.0, 6.2, 5.0, warp=0.5, s=40 + tx)
    # điểm tham quan giữ trống để cây không lấn vào
    POI = [(SPAWN[0], SPAWN[1], 7, 5.5), (44, 78, 5.5, 4.5), (36, 72, 6, 4.5), (16, 34, 11, 7.5),
           (100, 92, 7, 5), (127, 74, 9, 6), (139, 47, 7, 4), (140, 14, 8, 5), (52, 22, 10, 7),
           (24, 16, 10, 6.5), (120, 41, 7, 4.5)]
    for i, (cx, cy, rx, ry) in enumerate(POI):
        protect |= blob(cx, cy, rx, ry, warp=0.8, s=70 + i)

    # ============================================================ nước
    water = np.zeros((H, W), bool)
    swamp_pools = [(52, 22, 8.5, 5.5), (42, 14, 6.0, 3.6), (66, 11, 6.0, 3.4), (96, 11, 6.5, 3.8),
                   (100, 29, 6.0, 3.2), (52, 31, 5.5, 3.0), (68, 31, 4.0, 2.4), (38, 27, 3.6, 2.6)]
    for i, (cx, cy, rx, ry) in enumerate(swamp_pools):
        water |= blob(cx, cy, rx, ry, warp=1.3, s=60 + i) & ~(protect & (i > 0))
    # (ao 0 là ao có đảo thờ; chừa vùng protect của chính nó)
    rr = np.random.default_rng(seed + 9)       # sông từ biên bắc chảy xuống, kết thúc ở ao nhỏ
    cx = 112.0
    river = np.zeros((H, W), bool)
    for y in range(0, 33):
        cx = float(np.clip(cx + rr.normal(0, 0.35), 109.5, 115))
        river[y, int(round(cx - 2)):int(round(cx + 2))] = True
    water |= river & (zone == "swamp")
    water |= blob(112, 33, 4.5, 2.5, warp=0.8, s=88) & (zone == "swamp")
    pond = blob(50, 98, 6.5, 3.8, warp=1.2, s=90)
    lake = blob(134, 99, 16, 6.2, warp=1.6, s=91)
    vpond = blob(93, 74, 5.0, 3.0, warp=0.3, s=92)
    water |= (pond | lake) & ~protect
    water |= vpond
    lab, nl = ndimage.label(water)
    for i in range(1, nl + 1):
        if (lab == i).sum() < 16:
            water[lab == i] = False
    shore = (blob(50, 98, 8.6, 5.6, warp=1.2, s=90) | blob(134, 99, 18.2, 8.4, warp=1.6, s=91)
             | blob(93, 74, 6.8, 4.5, warp=0.3, s=92)) & ~(protect & ~village_in)
    ground[shore] = "s"
    ground[water] = "w"
    lily = water & (fnoise(11, 1.8) > 1.15) & binary_erosion(water, iterations=1)
    ground[lily] = "l"

    # đảo thờ trong ao đầm lầy + ván gỗ dẫn ra
    island = blob(50, 22, 3.2, 2.1, warp=0.5, s=95)
    ground[island] = "R"
    water[island] = False
    ground[22:24, 53:63] = "f"
    protect |= blob(50, 22, 4.5, 3.2, warp=0.5, s=96)

    # cầu gỗ qua sông (đường đầm lầy -> hang), bến tàu ra hồ lớn
    for y in range(23, 26):
        xs = np.where(river[y])[0]
        if len(xs):
            ground[y, xs.min() - 2:xs.max() + 3] = "f"
    ground[99:102, 114:130] = "f"

    # ============================================================ hang và vách đá (đá tối chặn)
    chamber = blob(140, 24, 12.5, 14, warp=1.2, s=120)
    corridor = rect(118, 24, 132, 36)
    cave_mask = zone == "cave"
    ground[cave_mask & ~chamber & ~corridor & ~protect] = "M"
    ground[(zone == "quarry") & (YS < 48 + 1.8 * NX) & ~protect] = "M"
    ground[(zone == "quarry") & (XS > 149 + 1.5 * NY) & ~protect] = "M"

    # ============================================================ đường đất, đá lát
    walk = np.isin(ground, list("gdmRrse"))
    ground[path_plain & walk] = "t"
    ground[cobble] = "c"
    ground[pads & np.isin(ground, list("gdmRrset"))] = "c"

    solid |= np.isin(ground, list("wlM"))

    # ============================================================ đặt vật thể
    def foot_of(name):
        src = DERIVED[name]["src"] if name in DERIVED else name
        e = CAT[src]
        f, sol = e["foot"], e.get("solid", True)
        if isinstance(f[0], str):
            return len(f[0]), len(f), [(dx, dy) for dy, rw in enumerate(f) for dx, c in enumerate(rw) if c == "#"]
        w, h = f
        return w, h, ([(dx, dy) for dy in range(h) for dx in range(w)] if sol else [])

    def place(t, x, y, force=False, item=None, n=1):
        """Đặt vật thể t với chân trên-trái ở (x, y). Trả về True nếu đặt được."""
        w, h, cells = (1, 1, []) if item else foot_of(t)
        foot = [(x + i, y + j) for j in range(h) for i in range(w)]
        if not all(inb(a, b) for a, b in foot):
            return False
        if not force:
            if any(occ[b, a] or protect[b, a] or solid[b, a] or ground[b, a] in "wlMf" for a, b in foot):
                return False
            if not cells and any(dec[b, a] for a, b in foot):
                return False
        rec = {"t": t, "x": x, "y": y}
        if (w, h) != (1, 1):
            rec["w"], rec["h"] = w, h
        if item:
            rec["item"], rec["n"] = item, n
        else:
            for dx, dy in cells:
                solid[y + dy, x + dx] = True
                occ[y + dy, x + dx] = True
            if not cells:
                for a, b in foot:
                    dec[b, a] = True
        objects.append(rec)
        return True

    def put(name, x, y, **kw):
        place(name, x, y, force=True, **kw)

    def scatter(choices, region, min_dist, count, tries=40000):
        """Rải vật thể ngẫu nhiên trong vùng, cách nhau ít nhất min_dist ô (kiểu Poisson)."""
        names = [c[0] for c in choices]
        weights = np.array([c[1] for c in choices], float)
        weights /= weights.sum()
        pts = np.zeros((count + 1, 2))
        k = 0
        cand = np.argwhere(region)
        rng.shuffle(cand)
        for y, x in cand[:tries]:
            if k >= count:
                break
            if k and (((pts[:k, 0] - x) ** 2 + (pts[:k, 1] - y) ** 2).min() < min_dist ** 2):
                continue
            if place(names[int(rng.choice(len(names), p=weights))], int(x), int(y)):
                pts[k] = (x, y)
                k += 1
        return k

    def patches(choices, region, n_patch, per, rad, sep=10):
        """Rải theo cụm nhỏ (vài bông hoa chụm lại), mỗi cụm cách nhau ít nhất sep ô."""
        names = [c[0] for c in choices]
        cand = np.argwhere(region)
        rng.shuffle(cand)
        centers = []
        for y, x in cand:
            if len(centers) >= n_patch:
                break
            if centers and min((x - a) ** 2 + (y - b) ** 2 for a, b in centers) < sep ** 2:
                continue
            centers.append((x, y))
            for _ in range(per):
                dx, dy = rng.normal(0, rad, 2)
                place(names[int(rng.integers(len(names)))], int(round(x + dx)), int(round(y + dy)))

    # ---- dải rừng chắn quanh rìa (đặc, thông xếp so le)
    solid[:BAND, :] = solid[H - BAND:, :] = True
    solid[:, :BAND] = solid[:, W - BAND:] = True
    pines = ["tree_pine_large", "tree_pine_small", "tree_pine_large", "tree_oak_green"]
    bt = np.random.default_rng(seed + 5)

    def border_tree(x, y):
        if inb(x, y):
            objects.append({"t": pines[int(bt.integers(len(pines)))], "x": int(x), "y": int(y)})
            occ[y, x] = True

    for row, y in enumerate(range(0, BAND + 1, 2)):
        for x in range(-1 + row % 2, W + 1, 2):
            border_tree(x + int(bt.integers(0, 2)), y + 1)
    for row, y in enumerate(range(H - 1, H - BAND - 3, -2)):
        for x in range(-1 + row % 2, W + 1, 2):
            border_tree(x + int(bt.integers(0, 2)), y)
    for row, x in enumerate(range(0, BAND + 1, 2)):
        for y in range(BAND + 1 + row % 2, H - BAND, 2):
            border_tree(x, y)
    for row, x in enumerate(range(W - 1, W - BAND - 3, -2)):
        for y in range(BAND + 1 + row % 2, H - BAND, 2):
            border_tree(x, y)

    # ---- cổng dịch chuyển
    for _, _, tx, ty in TELEPORTERS:
        put("portal_arch", tx - 1, ty)

    # ============================================================ LÀNG TĨNH ĐIỆN
    # hàng rào: cổng bắc/nam rộng 6 ô (x 77..82), cổng tây/đông rộng 5 ô (y 58..62)
    for x in range(VX0, VX1 - 1, 2):
        if x + 1 < 77 or x > 82:
            put("prop_fence_wood_h", x, VY0)
            put("prop_fence_wood_h", x, VY1)
    for y in range(VY0 + 1, VY1):
        if not 58 <= y <= 62:
            put("prop_fence_wood_v", VX0, y)
            put("prop_fence_wood_v", VX1, y)
    # hàng nhà phía bắc (chân ở y 47..48)
    put("building_house_red_tudor", 59, 47)
    put("building_house_green_cottage", 66, 47)
    put("building_tower_blue_spire", 72, 48)
    put("building_house_purple_manor", 86, 47)
    put("building_house_orange_cottage", 92, 47)
    put("building_windmill", 98, 47)
    # dãy nhà bên tây phố tây (chân ở y 55..56 và 65..66)
    put("building_house_blue_tudor", 58, 55)
    put("building_house_blue_manor", 64, 55)
    put("building_house_blue_cottage", 58, 65)
    put("building_house_gold_tudor", 63, 65)
    # khu lò rèn tây nam
    put("building_house_purple_cottage", 58, 70)
    put("building_forge_furnace", 66, 74)
    put("prop_anvil_stump", 70, 74)
    put("prop_cart_front", 61, 75)
    put("prop_crate", 64, 77)
    put("prop_crate", 65, 77)
    put("prop_barrel", 72, 76)
    put("prop_barrel_small", 69, 77)
    # dãy nhà đông nam (chân y 66..67) và ao
    put("building_house_green_manor", 86, 66)
    put("building_house_blue_cottage", 92, 66)
    put("building_house_purple_tudor", 97, 66)
    put("prop_barrel", 85, 70)
    put("prop_signpost", 99, 72)
    # tháp canh hai bên cổng nam
    put("building_watchtower_wood", 74, 76)
    put("building_watchtower_wood", 85, 76)
    # quảng trường: đài phun nước, giếng
    put("prop_crystal_fountain", 79, 60)
    put("prop_well_stone", 72, 63)
    # chợ: 4 sạp, hàng hóa phía trước
    for x in (85, 89, 93, 97):
        put("building_market_stall", x, 55)
    for t, x, y in [("prop_crate", 88, 57), ("prop_barrel", 92, 57), ("prop_crate", 96, 57), ("prop_sack", 100, 57),
                    ("prop_sack", 87, 57), ("prop_barrel_tall", 101, 56)]:
        put(t, x, y)
    # đèn đường, cờ
    for x, y in [(76, 44), (84, 44), (76, 50), (84, 50), (70, 52), (90, 52), (70, 68), (90, 68), (75, 66), (85, 66),
                 (62, 58), (62, 62), (96, 58), (100, 62)]:
        put("prop_lamp_post", x, y)
    for x, y in [(76, 53), (84, 53)]:
        put("prop_banner_pole", x, y)
    # biển chỉ đường ngoài cổng
    for x, y in [(75, 39), (85, 39), (75, 82), (85, 82), (53, 57), (53, 63), (107, 57), (107, 63)]:
        put("prop_signpost", x, y)
    # cây và hoa trong sân vườn
    for x, y in [(61, 44), (101, 44), (61, 77), (101, 77), (69, 45), (89, 44), (68, 70)]:
        put("tree_cherry_pink", x, y)
    for t, x, y in [("plant_flower_bush_white", 64, 50), ("plant_flower_pink", 70, 50), ("plant_flower_bush_white", 90, 50),
                    ("plant_flower_purple", 96, 51), ("plant_flower_pink", 57, 53), ("plant_flower_blue_yellow", 68, 54),
                    ("plant_bush_small", 60, 68), ("plant_flower_white_small", 70, 66), ("plant_flower_pink", 82, 72),
                    ("plant_flower_blue_yellow", 76, 72), ("plant_bush_small", 88, 64), ("plant_flower_purple", 102, 64),
                    ("plant_flower_bush_white", 81, 46), ("plant_flower_pink", 74, 46)]:
        put(t, x, y)

    # ============================================================ ĐIỂM THAM QUAN
    # ---- điểm xuất phát
    put("prop_campfire", SPAWN[0] + 3, SPAWN[1] - 1)
    put("prop_signpost", SPAWN[0] - 3, SPAWN[1] - 3)
    put("prop_tree_stump", SPAWN[0] + 6, SPAWN[1] + 1)
    put("prop_barrel_small", SPAWN[0] + 5, SPAWN[1] - 3)
    put("item_gay_go", SPAWN[0] + 1, SPAWN[1] + 1, item="stick")
    # ---- trại thợ săn trong rừng khởi đầu
    put("prop_campfire", 44, 78)
    put("prop_barrel", 41, 77)
    put("prop_tree_stump", 47, 79)
    put("prop_signpost", 41, 81)
    # ---- Rừng Khô: phế tích, trại bỏ hoang
    put("ruin_arch", 12, 33)
    put("ruin_stairs_mossy", 19, 31)
    put("ruin_rune_obelisk", 9, 38)
    put("wall_stone_mossy", 22, 36)
    put("prop_campfire", 36, 72)
    put("prop_cart_side", 32, 73)
    put("prop_tree_stump", 39, 71)
    put("prop_barrel", 34, 70)
    put("prop_signpost", 28, 56)
    # ---- đền cổ phía nam làng
    put("ruin_arch", 99, 92)
    put("ruin_rune_obelisk", 105, 92)
    put("ruin_stairs_mossy", 94, 88)
    # ---- Mỏ Đá: trại thợ mỏ, tháp canh, cửa hầm, quặng
    put("mine_entrance_wood", 139, 46)
    put("building_watchtower_wood", 119, 56)
    put("prop_wood_barricade", 117, 61)
    put("prop_campfire", 127, 74)
    put("prop_cart_front", 123, 76)
    put("prop_cart_side", 136, 74)
    put("prop_crate", 131, 77)
    put("prop_crate", 132, 77)
    put("prop_barrel", 126, 72)
    put("prop_barrel_tall", 138, 73)
    put("prop_signpost", 131, 66)
    for x, y in [(140, 80), (146, 76), (148, 85), (138, 88), (128, 88), (144, 69)]:
        put(["ore_crystal_blue", "ore_copper_glow", "ore_crystal_purple"][(x + y) % 3], x, y)
    # ---- Hang Lôi Ngư
    put("mine_gate_rails", 139, 11)
    put("ruin_rune_obelisk", 130, 16)
    put("ruin_rune_obelisk", 148, 16)
    put("prop_crystal_lantern", 136, 33)
    put("prop_crystal_lantern", 144, 33)
    for x, y in [(133, 18), (146, 21), (141, 16), (135, 27), (147, 28)]:
        put(["rock_mossy_crystal_small", "rock_crystal_boulder", "ore_crystal_blue"][(x * y) % 3], x, y)
    # ---- Đầm Lầy: bia đá và đèn quanh cổng, đảo thờ
    put("ruin_rune_obelisk", 73, 16)
    put("ruin_rune_obelisk", 86, 16)
    put("prop_crystal_lantern", 77, 24)
    put("prop_crystal_lantern", 83, 24)
    put("prop_signpost", 76, 28)
    put("prop_signpost", 100, 25)
    put("ruin_rune_obelisk", 47, 20)
    put("ruin_rune_obelisk", 52, 20)
    put("prop_crystal_lantern", 50, 24)
    # ---- nhà ẩn sĩ ở góc tây bắc (đồng cỏ trống)
    put("building_house_orange_cottage", 21, 13)
    put("prop_well_stone", 27, 17)
    put("prop_barrel", 26, 14)
    put("prop_crate", 18, 16)
    put("prop_tree_stump", 29, 14)
    put("prop_signpost", 23, 19)
    for t, x, y in [("plant_flower_pink", 19, 15), ("plant_flower_purple", 25, 16), ("plant_flower_bush_white", 17, 14),
                    ("plant_flower_blue_yellow", 24, 18)]:
        put(t, x, y)
    # ---- trạm gác giữa đầm lầy và mỏ đá
    put("building_watchtower_wood", 118, 40)
    put("prop_wood_barricade", 122, 42)
    put("prop_signpost", 115, 43)
    put("prop_campfire", 120, 44)
    # ---- Hồ nam: bến tàu
    put("prop_barrel", 113, 97)
    put("prop_crate", 112, 103)
    put("prop_signpost", 110, 98)
    put("prop_barrel_small", 126, 98)

    # ============================================================ cây, đá theo lùm (thưa hơn, có đồng trống)
    def zmask(z):
        m = (zone == z) & ~protect & ~occ & ~solid
        m[:BAND + 1, :] = m[H - BAND - 1:, :] = False
        m[:, :BAND + 1] = m[:, W - BAND - 1:] = False
        return m

    forest = fnoise(21, 7)
    grove = forest > 0.25

    start = zmask("start") & (ground != "s")
    cherry = blob(66, 99, 13, 6.5, warp=2.0, s=130) & start
    scatter([("tree_cherry_pink", 1)], cherry, 3.6, 14)
    scatter([("tree_oak_green", 6), ("tree_pine_large", 2), ("tree_pine_small", 2), ("tree_bushy_round", 2)],
            start & grove, 3.1, 240)
    scatter([("tree_oak_green", 3), ("tree_pine_large", 1), ("tree_bushy_round", 1)], start & ~grove, 8.0, 46)
    scatter([("tree_autumn_orange", 4), ("tree_dead_bare", 4), ("tree_pine_small", 1), ("tree_bushy_round", 1)],
            zmask("dry") & (fnoise(22, 7) > 0.3), 3.5, 90)
    scatter([("tree_dead_bare", 2), ("tree_autumn_orange", 2)], zmask("dry"), 8.0, 24)
    vill = zmask("village")
    scatter([("tree_oak_green", 3), ("tree_cherry_pink", 1)], vill, 5.0, 18)
    scatter([("tree_oak_swamp", 4), ("tree_pine_swamp", 2), ("tree_bushy_swamp", 3), ("tree_dead_bare", 1)],
            zmask("swamp") & (ground != "R") & (fnoise(23, 6) > -0.1), 3.8, 80)
    scatter([("plant_bamboo_cluster", 1)], zmask("swamp") & (ground != "R"), 7.0, 18)
    scatter([("rock_grey_big", 3), ("rock_grey_medium", 3), ("rock_mossy_big", 1)],
            zmask("quarry") & (ground != "M"), 7.0, 26)
    scatter([("tree_dead_bare", 1), ("tree_pine_small", 2)], zmask("quarry") & (ground != "M"), 9.0, 10)
    scatter([("rock_mossy_crystal_small", 2), ("rock_grey_medium", 2), ("ore_crystal_blue", 2),
             ("ore_crystal_purple", 1)], zmask("cave") & (ground != "M"), 5.0, 14)

    def wall_edge(region_mask, names):
        """Dọc mép nam của vùng đá tối (ô M có ô đi được ngay bên dưới) dựng khối vách để trông như núi."""
        cells = [(x, y) for y in range(1, H - 1) for x in range(W)
                 if region_mask[y, x] and ground[y, x] == "M" and ground[y + 1, x] != "M"]
        cells.sort(key=lambda c: (c[1], c[0]))
        used = set()
        for x, y in cells:
            if (x, y) in used:
                continue
            name = names[(x * 7 + y * 3) % len(names)]
            w, h, _ = foot_of(name)
            ok = all(inb(x + i, y - h + 1 + j) and ground[y - h + 1 + j, x + i] == "M"
                     and not occ[y - h + 1 + j, x + i] for j in range(h) for i in range(w))
            if ok:
                put(name, x, y - h + 1)
                used.update((x + i, y) for i in range(w))

    def wall_fill(region_mask, names, min_dist, count):
        """Rải khối vách trên nền đá tối (không phải mép) để vùng núi không phẳng và đen."""
        inner = binary_erosion(ground == "M", iterations=2) & region_mask & ~occ
        pts = np.zeros((count + 1, 2))
        k = 0
        cand = np.argwhere(inner)
        rng.shuffle(cand)
        for y, x in cand:
            if k >= count:
                break
            if k and (((pts[:k, 0] - x) ** 2 + (pts[:k, 1] - y) ** 2).min() < min_dist ** 2):
                continue
            name = names[int(rng.integers(len(names)))]
            w, h, _ = foot_of(name)
            cells = [(x + i, y + j) for j in range(h) for i in range(w)]
            if all(inb(a, b) and ground[b, a] == "M" and not occ[b, a] for a, b in cells):
                put(name, int(x), int(y))
                pts[k] = (x, y)
                k += 1

    wall_edge(zone == "quarry", ["cliff_grass_stone", "wall_stone_block", "cliff_grass_stone_narrow", "wall_stone_mossy"])
    wall_edge(zone == "cave", ["wall_stone_block", "wall_stone_mossy", "cliff_grass_stone", "wall_stone_pillar"])

    wall_fill(zone == "quarry", ["cliff_grass_stone", "cliff_grass_stone_narrow", "wall_stone_mossy", "rock_grey_big",
                                  "wall_stone_pillar"], 4.2, 40)
    wall_fill(zone == "cave", ["wall_stone_block", "wall_stone_mossy", "wall_stone_pillar", "rock_grey_big",
                                "rock_mossy_big"], 4.2, 45)

    # ---- đồ trang trí không chặn: theo cụm, không rải đều
    flowers = [("plant_flower_white_small", 1), ("plant_flower_pink", 1), ("plant_flower_blue_yellow", 1),
               ("plant_flower_purple", 1), ("plant_flower_bush_white", 1)]
    meadow = zmask("start") & (ground == "g") & ~grove
    patches(flowers, meadow, 22, 5, 2.0, sep=11)
    scatter([("plant_tall_grass", 1), ("plant_grass_clump", 1), ("plant_bush_small", 1), ("plant_sapling", 1)],
            zmask("start") & (ground == "g"), 4.5, 60)
    scatter([("prop_tree_stump", 1), ("rock_grey_medium", 1)], zmask("start") & (ground == "g"), 14.0, 9)
    scatter([("plant_grass_clump", 2), ("rock_pebble_a", 1), ("rock_pebble_b", 1), ("rock_pebbles_tiny", 1),
             ("prop_tree_stump", 1), ("plant_sapling", 1)], zmask("dry"), 4.5, 42)
    scatter([("rock_grey_medium", 1)], zmask("dry"), 13.0, 5)
    scatter([("plant_tall_grass", 4), ("plant_vine_shrub", 2), ("plant_bush_small", 1), ("rock_pebble_c", 1)],
            zmask("swamp"), 3.0, 80)
    patches([("plant_flower_purple", 1), ("plant_flower_blue_yellow", 1)], zmask("swamp"), 6, 4, 1.8, sep=12)
    scatter([("rock_pebble_a", 1), ("rock_pebble_b", 1), ("rock_pebble_c", 1), ("rock_flat", 1),
             ("rock_pebbles_tiny", 1)], zmask("quarry") & (ground != "M"), 4.5, 24)
    patches([("plant_flower_white_small", 1), ("plant_flower_pink", 1), ("plant_flower_blue_yellow", 1),
             ("plant_bush_small", 1)], zmask("village"), 6, 4, 1.8, sep=9)

    # ---- vật phẩm nhặt tay
    def items(t, name, n, zones):
        k, guard = 0, 0
        while k < n and guard < 40000:
            guard += 1
            x, y = int(rng.integers(BAND + 2, W - BAND - 2)), int(rng.integers(BAND + 2, H - BAND - 2))
            if zone[y, x] in zones and not solid[y, x] and not occ[y, x] and not dec[y, x] and ground[y, x] in "gdmt":
                objects.append({"t": t, "x": x, "y": y, "item": name, "n": 1})
                dec[y, x] = True
                k += 1

    items("item_co_thuoc", "herb", 14, ("start", "dry", "swamp"))
    items("item_qua_dien", "fruit", 14, ("start", "dry", "swamp", "village"))

    # ---- chế tạo, thu thập, câu đố, giữ chỗ NPC, bếp Bà Ôm (xem tools/map_extras.py)
    from types import SimpleNamespace
    extras = map_extras.build(SimpleNamespace(
        place=place, zmask=zmask, scatter=scatter, rng=np.random.default_rng(seed + 5), solid=solid, occ=occ,
        dec=dec, protect=protect, ground=ground, objects=objects, W=W, H=H, CAT=CAT))

    # ============================================================ kiểm tra đi được
    def reach(src):
        seen = np.zeros((H, W), bool)
        q = deque([src])
        seen[src[1], src[0]] = True
        while q:
            x, y = q.popleft()
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if inb(nx, ny) and not seen[ny, nx] and not solid[ny, nx]:
                    seen[ny, nx] = True
                    q.append((nx, ny))
        return seen

    assert not solid[SPAWN[1], SPAWN[0]], "điểm xuất phát bị chặn"
    seen = reach(SPAWN)
    report = []
    for _, name, tx, ty in TELEPORTERS:
        ok = bool(seen[ty + 2, tx])
        report.append(f"  {name:20s} ({tx:3d},{ty:3d}) tới được: {ok}")
        assert ok, f"không đi tới được cổng {name}"
    for o in objects:
        if "item" in o:
            assert seen[o["y"], o["x"]], f"vật phẩm không nhặt được: {o}"
    for rx, ry in extras["reach"]:
        assert seen[ry, rx], f"map_extras: ô không tới được từ điểm xuất phát: ({rx},{ry})"
    for nm, (px, py) in {"ô trước cửa hầm mỏ": (140, 49), "ô trước cửa hang": (140, 14), "bến tàu": (116, 100),
                         "đảo thờ đầm lầy": (50, 22), "phế tích rừng khô": (17, 36)}.items():
        report.append(f"  {nm:20s} tới được: {bool(seen[py, px])}")
    trees = sum(1 for o in objects if o["t"].startswith(("tree_", "plant_bamboo")))
    rocks = sum(1 for o in objects if o["t"].startswith(("rock_", "ore_")))
    report.append(f"  tổng vật thể: {len(objects)} (cây {trees}, đá/quặng {rocks}) | ô đi được: "
                  f"{int((~solid).sum())}/{W * H} | ô tới được từ điểm xuất phát: {int(seen.sum())}")

    return {
        "name": "Vùng Điện Áp", "width": W, "height": H, "spawn": list(SPAWN),
        "ground": ground, "solid": solid, "objects": objects,
        "teleporters": [{"id": i, "name": n, "x": x, "y": y} for i, n, x, y in TELEPORTERS],
        "zones": [{"id": i, "name": n, "rect": list(r), "label": list(lb)} for i, n, r, lb in ZONES],
        "report": report, "derived": DERIVED, "extras": extras,
    }
