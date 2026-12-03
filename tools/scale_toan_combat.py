#!/usr/bin/env python3
"""Phóng các khung chém, hút, Đẩy của Toàn (bộ ảnh cũ, cao khoảng 258 px) lên cùng độ phân giải bộ ảnh mới
(đứng, đi: cao khoảng 405 px), vì game vẽ mọi khung của Toàn bằng MỘT tỉ lệ chung.

    python3 tools/scale_toan_combat.py

Đọc art_src/toan_combat_old/*.png (ảnh gốc, không sửa), ghi đè assets/sprites/toan/toan_{slash,hut,day}_*.png.
Khi có bộ ảnh chém, hút, Đẩy vẽ lại cùng độ phân giải bộ mới thì bỏ script này, chép ảnh thẳng vào assets/sprites/toan/.
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art_src" / "toan_combat_old"
DST = ROOT / "assets" / "sprites" / "toan"

OLD_BODY_H = 258   # chiều cao thân khung toan_idle_down_0 của bộ ảnh cũ
NEW_BODY_H = 405   # chiều cao thân khung toan_idle_down_0 của bộ ảnh mới
FACTOR = NEW_BODY_H / OLD_BODY_H

for f in sorted(SRC.glob("*.png")):
    im = Image.open(f).convert("RGBA")
    w, h = im.size
    out = im.resize((round(w * FACTOR), round(h * FACTOR)), Image.LANCZOS)
    out.save(DST / f.name, optimize=True)
    print(f"{f.name}: {w}x{h} -> {out.size[0]}x{out.size[1]}")
