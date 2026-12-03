#!/usr/bin/env python3
"""Dựng dáng đứng yên (idle) cho Toàn ở hướng lên và hướng phải.

Không có công cụ vẽ ảnh nên ghép từ chính các khung đã có để khớp nét vẽ:
  - idle_up   : lấy toan_walk_up_0 (đứng thẳng), cho hai chân dài bằng nhau, bỏ chấm lạ trên đầu.
  - idle_right: thân trên của toan_walk_right_0, chân đứng thẳng lấy từ toan_walk_up_0, giày lấy từ
                toan_walk_right_0 (mũi giày quay sang phải).
  - Khung 1 của mỗi dáng là khung 0 với phần thân trên hạ xuống vài pixel (nhịp thở), giống idle_down.
Cách dùng: python3 tools/make_idle.py <thư_mục_assets/sprites/toan>
Cần: pillow, numpy, scipy.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

BREATH = 3  # số pixel ảnh gốc mà thân trên hạ xuống ở khung thở


def load(d, name):
    return Image.open(d / f"{name}.png").convert("RGBA")


def trim(img):
    box = img.getchannel("A").getbbox()
    return img.crop(box)


def drop_specks(img, min_frac=0.02):
    """Xóa các mảng nhỏ rời rạc (chấm nhiễu) nhỏ hơn min_frac tổng diện tích."""
    a = np.array(img)
    op = a[..., 3] > 0
    lab, n = ndi.label(op, structure=np.ones((3, 3), bool))
    if n == 0:
        return img
    sizes = ndi.sum(op, lab, range(1, n + 1))
    keep = np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s >= min_frac * op.sum()])
    a[~keep, 3] = 0
    return Image.fromarray(a)


def paste(base, patch, x, y):
    """Dán patch lên base (mảng numpy RGBA) tại (x, y), chỉ ghi đè điểm đục."""
    h, w = patch.shape[:2]
    reg = base[y:y + h, x:x + w]
    m = patch[..., 3] > 0
    reg[m] = patch[m]


def gap_column(a, y):
    """Cột giữa khe hở lớn nhất giữa hai chân ở hàng y."""
    op = a[y, :, 3] > 0
    xs = np.where(op)[0]
    gaps = [(xs[i + 1] - xs[i], xs[i], xs[i + 1]) for i in range(len(xs) - 1) if xs[i + 1] - xs[i] > 1]
    g = max(gaps)
    return (g[1] + g[2]) // 2


def equalize_legs(img):
    """Chân phải của walk_up_0 dài hơn chân trái (đang bước). Kéo dài chân trái cho bằng,
    bằng cách nhân hàng quần, để dáng đứng không thấp hơn các khung đi."""
    a = np.array(img)
    H = a.shape[0]
    x_mid = gap_column(a, int(H * 0.88))
    op = a[..., 3] > 0
    left_bottom = np.where(op[:, :x_mid].any(1))[0].max()
    right_bottom = np.where(op[:, x_mid:].any(1))[0].max()
    d = right_bottom - left_bottom
    if d > 0:
        y_cut = left_bottom - 38
        band = a[y_cut:left_bottom + 1, :x_mid].copy()
        a[y_cut:, :x_mid] = 0
        a[y_cut:y_cut + d, :x_mid] = band[0]      # lặp hàng quần đầu dải d lần
        paste(a, band, 0, y_cut + d)              # phần còn lại (gồm giày) dịch xuống d
    return Image.fromarray(a)


def breathe(img, split_frac, k=BREATH):
    """Khung thở: phần trên đường chia hạ xuống k pixel, chân giữ nguyên."""
    a = np.array(img)
    H, W, _ = a.shape
    s = int(H * split_frac)
    out = np.zeros_like(a)
    out[s:] = a[s:]
    upper = a[:s].copy()
    paste(out, upper, 0, k)
    return trim(Image.fromarray(out))


def make_up(d):
    base = trim(drop_specks(load(d, "toan_walk_up_0")))
    base = trim(equalize_legs(base))
    return base, breathe(base, 0.72)


def make_right(d):
    wr = np.array(load(d, "toan_walk_right_0"))      # 132x270: thân trên + giày
    wu = np.array(load(d, "toan_walk_up_0"))         # 144x282: chân đứng thẳng
    H, W, _ = wr.shape
    hem = 200                                        # từ hàng này trở xuống là phần quần
    out = np.zeros_like(wr)
    out[:hem] = wr[:hem]
    # --- chân: dải quần từ walk_up_0 (hàng 203..240, cột 35..111), kéo dài cho đủ cao
    band = wu[203:241, 35:112]
    leg_h = 246 - hem
    idx = (np.arange(leg_h) * band.shape[0] / leg_h).astype(int)
    legs = band[idx]
    far = legs[:, :37]                               # chân xa (trái)
    near = legs[:, 40:77]                            # chân gần (phải)
    cx = 70
    paste(out, far, cx - 24, hem)
    paste(out, near, cx - 10, hem)
    # --- giày từ walk_right_0: giày trước x 85..131, giày sau x 5..47, hàng 243..269
    shoe_near = wr[243:270, 85:132]
    shoe_far = wr[243:270, 5:48]
    paste(out, shoe_far, cx - 24 - 6, H - shoe_far.shape[0])
    paste(out, shoe_near, cx - 10 - 6, H - shoe_near.shape[0])
    base = trim(Image.fromarray(out))
    return base, breathe(Image.fromarray(out), 0.74)


def main(d):
    d = Path(d)
    for name, (a, b) in {"up": make_up(d), "right": make_right(d)}.items():
        a.save(d / f"toan_idle_{name}_0.png", optimize=True)
        b.save(d / f"toan_idle_{name}_1.png", optimize=True)
        print(f"toan_idle_{name}: {a.size} và {b.size}")


if __name__ == "__main__":
    print("CẢNH BÁO: bộ ảnh Toàn mới (art_src/toan) đã có sẵn dáng đứng yên hướng lên và phải.")
    print("Tool này sẽ GHI ĐÈ chúng bằng ảnh ghép từ bộ cũ. Chỉ chạy nếu thật sự muốn (thêm --force).")
    if "--force" not in sys.argv:
        sys.exit(1)
    sys.argv.remove("--force")
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
