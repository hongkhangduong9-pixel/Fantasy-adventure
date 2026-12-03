#!/usr/bin/env python3
"""Căn lại các khung đứng yên của NPC để thân không bị xê dịch khi đổi khung.

Ảnh gốc trong art_src/npc/<id>/<id>_idle_down_N.png đã cắt sát hình nên mỗi khung rộng hẹp
khác nhau (ví dụ búa hay cung chỉ hiện ở vài khung). Game vẽ ảnh căn giữa theo chiều rộng,
nên không căn lại thì thân người bị giật sang hai bên.

Cách làm: lấy trọng tâm ngang của phần bàn chân (10% hàng dưới cùng) làm điểm neo, rồi đặt mọi
khung lên cùng một khung ảnh sao cho điểm neo trùng nhau và đáy chân thẳng hàng.
Kết quả ghi vào assets/sprites/<id>/ (chân dung không đụng tới).

Chạy:  python3 tools/align_npc_frames.py   (cần pillow, numpy)
"""
import glob
import os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NPCS = ["von", "om", "ampe", "tu", "fara"]


def feet_center(im):
    """Trọng tâm ngang của phần chân (tính theo pixel không trong suốt ở 10% hàng dưới cùng)."""
    a = np.array(im)[:, :, 3] > 0
    h = a.shape[0]
    rows = a[max(0, h - max(2, h // 10)):, :]
    xs = np.nonzero(rows)[1]
    return float(xs.mean()) if len(xs) else im.size[0] / 2


def main():
    for npc in NPCS:
        files = sorted(glob.glob(os.path.join(ROOT, "art_src", "npc", npc, f"{npc}_idle_down_*.png")))
        frames = []
        for f in files:
            im = Image.open(f).convert("RGBA")
            bb = im.getbbox()
            im = im.crop(bb)
            frames.append((os.path.basename(f), im, feet_center(im)))
        half = int(np.ceil(max(max(c, im.size[0] - c) for _, im, c in frames)))
        width = half * 2
        height = max(im.size[1] for _, im, _ in frames)
        for name, im, c in frames:
            canvas = Image.new("RGBA", (width, height), (0, 0, 0, 0))
            canvas.alpha_composite(im, (int(round(half - c)), height - im.size[1]))
            canvas.save(os.path.join(ROOT, "assets", "sprites", npc, name))
        print(npc, "->", len(frames), "khung", width, "x", height)


if __name__ == "__main__":
    main()
