#!/usr/bin/env python3
"""Dựng toàn bộ thế giới: map JSON + atlas hình. Chạy một lệnh duy nhất từ thư mục gốc dự án:

    python3 tools/build_world.py            # ghi assets/maps/voltage.json, assets/atlas/world.{png,json}, docs/map_preview.png
    python3 tools/build_world.py --seed 7   # thử bố cục ngẫu nhiên khác (rải cây, đá, hoa đổi theo)

Các bước: make_map.build_layout() thiết kế bố cục -> world_art dựng ô nền + ô chuyển tiếp + vật thể -> gói atlas
-> ghi map -> vẽ ảnh xem trước. Cần: numpy, scipy, pillow. KHÔNG sửa tay voltage.json hoặc world.json; sửa
tools/make_map.py (bố cục) hoặc art_src/ (ảnh gốc, world_catalog.json) rồi chạy lại.
"""
import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_map  # noqa: E402
import world_art as wa  # noqa: E402

ROOT = wa.ROOT
DIRS = wa.DIRS
LEGEND_BASE_COLOR = {}


def avg_color(tile):
    c = tile.reshape(-1, 3).mean(0)
    return "#%02x%02x%02x" % tuple(int(v) for v in c)


def to_img(arr):
    return Image.fromarray(arr.clip(0, 255).astype(np.uint8)).convert("RGBA")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seed", type=int, default=20261201)
    ap.add_argument("--no-preview", action="store_true")
    args = ap.parse_args()

    lay = make_map.build_layout(args.seed)
    G, H, W = lay["ground"], lay["height"], lay["width"]
    terrain = wa.build_terrain()
    atlas = wa.Atlas()

    # ------------------------------------------------------------ nền: ô gốc
    legend, char_of = {}, {}

    def add_base(c):
        frames = 2 if c in wa.WATER else 1
        variants = 1 if frames > 1 else len(terrain[c])
        name = wa.TERRAIN_NAME[c]
        for i, t in enumerate(terrain[c]):
            atlas.add(f"{name}_{i}", to_img(t))
        legend[c] = {"tile": name, "variants": variants, "frames": frames, "blocked": c in wa.BLOCKED,
                     "color": avg_color(terrain[c][0])}
        char_of[("base", c)] = c

    used = sorted(set(G.flatten().tolist()), key=lambda c: wa.PRIORITY[c])
    for c in used:
        add_base(c)

    # ------------------------------------------------------------ nền: ô chuyển tiếp (mỗi kiểu ghép dựng một lần)
    sig_char, nsig = {}, 0
    final = np.empty((H, W), dtype="<U1")

    def nb_of(x, y):
        t = G[y, x]
        out = []
        for dx, dy in DIRS:
            nx, ny = min(max(x + dx, 0), W - 1), min(max(y + dy, 0), H - 1)
            c = G[ny, nx]
            out.append(c if (c != t and c not in wa.NO_BLEED and wa.PRIORITY[c] > wa.PRIORITY[t]) else "")
        return tuple(out)

    for y in range(H):
        for x in range(W):
            t = G[y, x]
            nb = wa.canon_signature(nb_of(x, y))
            if not any(nb):
                final[y, x] = t
                continue
            nvar = 1
            v = ((x * 73856093) ^ (y * 19349663)) % nvar
            key = (t, v, nb)
            if key not in sig_char:
                ch = chr(0x4E00 + nsig)
                name = f"x{nsig:03d}"
                nsig += 1
                sig_char[key] = ch
                frames = terrain[t] if t in wa.WATER else [terrain[t][v]]
                for f, base in enumerate(frames):
                    atlas.add(f"{name}_{f}", to_img(wa.make_transition(base, nb, terrain, t in wa.WATER)))
                legend[ch] = {"tile": name, "variants": 1, "frames": len(frames), "blocked": t in wa.BLOCKED,
                              "color": legend[t]["color"]}
            final[y, x] = sig_char[key]

    # ------------------------------------------------------------ vật thể, vật phẩm
    cat = wa.CATALOG
    sprites = {}
    for name, e in cat.items():
        if e["kind"] == "ground":
            continue
        sprites[name] = wa.load_object(name)
    for name, spec in lay["derived"].items():
        sprites[name] = wa.derive_sprite(spec, sprites[spec["src"]])
    sprites["teleporter_on"] = sprites["portal_arch"]
    sprites["teleporter_off"] = wa.portal_off(sprites["portal_arch"])
    for name, im in sprites.items():
        atlas.add(name, im)
    for f in sorted((wa.SRC / "items").glob("*.png")):
        atlas.add(f"item_{f.stem}", wa.load_item(f.stem))

    sheet, meta = atlas.pack()
    out_atlas = ROOT / "assets" / "atlas"
    out_atlas.mkdir(parents=True, exist_ok=True)
    sheet.save(out_atlas / "world.png", optimize=True)
    with open(out_atlas / "world.json", "w", encoding="utf-8") as f:
        json.dump({"ppu": wa.PPU, "sprites": meta}, f, separators=(",", ":"))

    # ------------------------------------------------------------ map
    for o in lay["objects"]:
        assert o["t"] in meta, f"vật thể dùng hình không có trong atlas: {o['t']}"
    data = {
        "name": lay["name"], "tile": wa.TILE, "width": W, "height": H, "spawn": lay["spawn"],
        "legend": legend,
        "ground": ["".join(row) for row in final],
        "collision": ["".join("1" if v else "0" for v in row) for row in lay["solid"]],
        "objects": lay["objects"],
        "teleporters": lay["teleporters"],
        "zones": lay["zones"],
        "extras": lay.get("extras", {}),
    }
    out_map = ROOT / "assets" / "maps"
    out_map.mkdir(parents=True, exist_ok=True)
    with open(out_map / "voltage.json", "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))

    print("Kiểm tra bố cục:")
    print("\n".join(lay["report"]))
    print(f"  ô chuyển tiếp dựng riêng: {nsig} | ảnh trong atlas: {len(meta)} | atlas {sheet.size[0]}x{sheet.size[1]}")
    print(f"  kích thước: world.png {(out_atlas / 'world.png').stat().st_size // 1024} KB, "
          f"voltage.json {(out_map / 'voltage.json').stat().st_size // 1024} KB")

    if not args.no_preview:
        preview(data, final, atlas, meta, sheet, ROOT / "docs" / "map_preview.png")


def preview(data, final, atlas, meta, sheet, out):
    """Ghép ảnh xem trước đúng như game vẽ: nền (khung nước 0) rồi vật thể sắp theo y của chân."""
    W, H = data["width"], data["height"]
    T = wa.TILE_PX
    full = Image.new("RGBA", (W * T, H * T))
    names = {}
    for ch, e in data["legend"].items():
        names[ch] = f"{e['tile']}_0"
    for y in range(H):
        for x in range(W):
            r = meta[names[final[y, x]]]
            full.paste(sheet.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"])), (x * T, y * T))
    objs = []
    for o in data["objects"]:
        w, h = o.get("w", 1), o.get("h", 1)
        objs.append(((o["y"] + h) * wa.TILE, o))
    objs.sort(key=lambda p: p[0])
    for _, o in objs:
        w, h = o.get("w", 1), o.get("h", 1)
        name = o["t"]
        if name == "portal_arch":
            name = "teleporter_on"
        r = meta[name]
        im = sheet.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"]))
        fx = (o["x"] + w / 2) * wa.TILE * wa.PPU
        fy = (o["y"] + h) * wa.TILE * wa.PPU
        if "item" in o:
            fy -= 2
        full.alpha_composite(im, (int(fx - im.width / 2), int(fy - im.height))) if (
            0 <= fx - im.width / 2 and fx + im.width / 2 <= full.width and fy - im.height >= 0
        ) else _paste_clipped(full, im, int(fx - im.width / 2), int(fy - im.height))
    out.parent.mkdir(parents=True, exist_ok=True)
    full.save(Path("/tmp/map_full.png"))  # bản đầy đủ 5632x4224 chỉ để soi chi tiết, không đưa vào dự án
    small = full.resize((full.width // 4, full.height // 4), Image.LANCZOS).convert("RGB")
    small.save(out, optimize=True)
    print("  ảnh xem trước:", out)


def _paste_clipped(dst, im, x, y):
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(dst.width, x + im.width), min(dst.height, y + im.height)
    if x1 <= x0 or y1 <= y0:
        return
    dst.alpha_composite(im.crop((x0 - x, y0 - y, x1 - x, y1 - y)), (x0, y0))


if __name__ == "__main__":
    main()
