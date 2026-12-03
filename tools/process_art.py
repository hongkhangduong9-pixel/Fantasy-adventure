#!/usr/bin/env python3
"""Xử lý ảnh thô (nền đặc) thành PNG nền trong suốt cho game.

Cách dùng:
    python3 tools/process_art.py <thư_mục_chứa_sprites_và_ui> <thư_mục_assets_đích>

- sprites/<tên>/: xóa màu nền (loang từ viền vào), cắt sát hình, giữ nguyên tên file.
- ui/: giữ nguyên (đã là ô vuông có viền hoàn chỉnh).
- Ảnh hỏng (quá hẹp / rỗng) bị bỏ qua và in cảnh báo, game sẽ tự dùng hình thay thế.
Cần: pillow, numpy, scipy.
"""
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

TOL = 20          # ngưỡng giống màu nền (khoảng cách RGB)
HALO = 1.6        # viền răng cưa sát nền: nới ngưỡng thêm hệ số này
MIN_SPECK = 4     # điểm sáng nhỏ hơn số pixel này (nhiễu) bị xóa
MIN_SIDE = 60     # ảnh nhỏ hơn cạnh này coi là hỏng


def find_bg(rgb):
    """Màu nền = màu phổ biến nhất ở 4 góc ảnh (gom nhóm để chịu nhiễu).
    Dùng góc thay vì cả viền vì chân dung có khung tối chạy dọc mép ảnh."""
    k = 8
    h, w, _ = rgb.shape
    patches = [rgb[:k, :k], rgb[:k, w - k:], rgb[h - k:, :k], rgb[h - k:, w - k:]]
    corner = np.concatenate([p.reshape(-1, 3) for p in patches]).astype(int)
    keys, inv, counts = np.unique(corner // 6, axis=0, return_inverse=True, return_counts=True)
    top = counts.argmax()
    return np.median(corner[inv.ravel() == top], axis=0)


def remove_bg(img):
    rgb = np.array(img.convert("RGB"))
    bg = find_bg(rgb)
    dist = np.sqrt(((rgb.astype(float) - bg) ** 2).sum(-1))
    lab, _ = ndi.label(dist <= TOL)
    edge = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
    bgmask = np.isin(lab, edge[edge != 0])
    # viền răng cưa nằm sát nền cũng coi là nền
    ring = ndi.binary_dilation(bgmask, structure=np.ones((3, 3), bool)) & ~bgmask
    bgmask |= ring & (dist <= TOL * HALO)
    # xóa điểm nhiễu lẻ tẻ
    lab2, n2 = ndi.label(~bgmask, structure=np.ones((3, 3), bool))
    if n2:
        sizes = ndi.sum(np.ones_like(lab2), lab2, index=np.arange(1, n2 + 1))
        small = np.isin(lab2, np.where(sizes < MIN_SPECK)[0] + 1)
        bgmask |= small
    ys, xs = np.where(~bgmask)
    if len(ys) == 0:
        return None, bg
    alpha = np.where(bgmask, 0, 255).astype(np.uint8)
    out = np.dstack([rgb, alpha])[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    return Image.fromarray(out, "RGBA"), bg


def main(src, dst):
    src, dst = Path(src), Path(dst)
    done = skipped = 0
    for p in sorted((src / "sprites").glob("*/*.png")):
        out = dst / "sprites" / p.parent.name / p.name
        out.parent.mkdir(parents=True, exist_ok=True)
        im = Image.open(p)
        if min(im.size) < MIN_SIDE:
            print(f"BỎ QUA (ảnh hỏng {im.size}): {p.name}")
            skipped += 1
            continue
        res, bg = remove_bg(im)
        if res is None:
            print(f"BỎ QUA (rỗng): {p.name}")
            skipped += 1
            continue
        res.save(out, optimize=True)
        done += 1
    ui_out = dst / "ui"
    ui_out.mkdir(parents=True, exist_ok=True)
    n_ui = 0
    for p in sorted((src / "ui").glob("*.png")):
        shutil.copy2(p, ui_out / p.name)
        n_ui += 1
    print(f"Xong: {done} sprite, {n_ui} ảnh UI, bỏ qua {skipped}.")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
