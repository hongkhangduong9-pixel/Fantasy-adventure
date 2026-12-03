#!/usr/bin/env python3
"""Dựng lại ảnh Toàn trong assets/sprites/toan/ từ khung gốc art_src/toan/frames/.

Việc làm:
- Đổi tên khung gốc (01_down_idle_1.png...) sang quy ước game (toan_idle_down_0.png...).
- Cắt bỏ khoảng trống phía trên/dưới (giữ nguyên chiều ngang để thân không bị lệch khi đổi khung),
  để đáy ảnh luôn là bàn chân đang chạm đất. Nhờ vậy Toàn không "nhấp nhô" khi đổi hướng.
- Xóa các khung đi/đứng cũ không còn dùng (toan_walk_*_3 cũ), giữ nguyên hut/day/slash.
- Cắt chân dung portrait_toan_normal_0.png từ phần đầu và vai của khung đứng yên hướng xuống.

Chạy:  python3 tools/make_toan_sprites.py   (cần pillow)
"""
import glob
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art_src", "toan", "frames")
OUT = os.path.join(ROOT, "assets", "sprites", "toan")

# số thứ tự khung gốc -> tên game
MAP = {
    "01_down_idle_1": "toan_idle_down_0",
    "02_down_idle_2": "toan_idle_down_1",
    "03_down_walk_1": "toan_walk_down_0",
    "04_down_walk_2": "toan_walk_down_1",
    "05_down_walk_3": "toan_walk_down_2",
    "06_right_walk_1": "toan_walk_right_0",
    "07_right_walk_2": "toan_walk_right_1",
    "08_right_walk_3": "toan_walk_right_2",
    "09_up_idle_1": "toan_idle_up_0",
    "10_up_idle_2": "toan_idle_up_1",
    "11_up_walk_1": "toan_walk_up_0",
    "12_up_walk_2": "toan_walk_up_1",
    "13_up_walk_3": "toan_walk_up_2",
    "14_right_idle_1": "toan_idle_right_0",
    "15_right_idle_2": "toan_idle_right_1",
    "16_interact": "toan_interact_right_0",
}


def main():
    os.makedirs(OUT, exist_ok=True)
    # xóa khung đi/đứng cũ (kể cả khung thứ 4 của bộ cũ) để loader không nạp lẫn ảnh cũ
    for f in glob.glob(os.path.join(OUT, "toan_walk_*.png")) + glob.glob(os.path.join(OUT, "toan_idle_*.png")):
        os.remove(f)
    for src_name, dst_name in MAP.items():
        im = Image.open(os.path.join(SRC, src_name + ".png")).convert("RGBA")
        top, bottom = im.getbbox()[1], im.getbbox()[3]
        im.crop((0, top, im.size[0], bottom)).save(os.path.join(OUT, dst_name + ".png"))
        print("ok", dst_name)
    # chân dung: đầu và vai, hình vuông
    base = Image.open(os.path.join(SRC, "01_down_idle_1.png")).convert("RGBA")
    base.crop((0, 0, 225, 225)).save(os.path.join(OUT, "portrait_toan_normal_0.png"))
    print("ok portrait_toan_normal_0")


if __name__ == "__main__":
    main()
