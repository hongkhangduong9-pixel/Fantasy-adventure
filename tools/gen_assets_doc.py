#!/usr/bin/env python3
"""Sinh docs/ASSETS.md (danh mục ảnh nguồn) từ art_src/. Chạy lại mỗi khi thêm hoặc đổi tên ảnh."""
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art_src"
cat = json.load(open(SRC / "world_catalog.json", encoding="utf-8"))["world"]
PPU = 44 / 16

L = ["# Danh mục ảnh nguồn (`art_src/`)", "",
     "File này do `tools/gen_assets_doc.py` sinh ra, đừng sửa tay. Sửa `art_src/world_catalog.json` rồi chạy lại.", "",
     "Cỡ tính theo ô (1 ô = 16 đơn vị = 44 pixel atlas). `Chân` là phần va chạm ở đáy hình (rộng x sâu, `#` = ô chặn).", ""]
kinds = {}
for n, e in cat.items():
    kinds.setdefault(e["kind"], []).append(n)
for k, names in kinds.items():
    L += [f"## world/ — {k}", "", "| Tên | Cỡ (ô) | Chân | Chặn | Ghi chú |", "|---|---|---|---|---|"]
    for n in names:
        e = cat[n]
        w, h = Image.open(SRC / "world" / f"{n}.png").size
        s = e.get("scale", 1)
        size = "ô nền 1x1" if k == "ground" else f"{w * s / 44:.1f} x {h * s / 44:.1f}"
        foot = "-" if "foot" not in e else ("/".join(e["foot"]) if isinstance(e["foot"][0], str) else f"{e['foot'][0]}x{e['foot'][1]}")
        L.append(f"| `{n}` | {size} | {foot} | {'có' if e.get('solid') else ('không' if 'foot' in e else '-')} | {e['note']} |")
    L.append("")
import sys
sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_map  # noqa: E402
L += ["## Hình suy ra bằng đổi màu (khai báo trong tools/make_map.py, mục DERIVED)", "",
      "| Tên | Từ hình gốc | Cách đổi |", "|---|---|---|"]
for n, sp in make_map.DERIVED.items():
    how = "nhuộm cả hình" if sp["mode"] == "tint" else "chỉ đổi màu mái/phần xanh"
    L.append(f"| `{n}` | `{sp['src']}` | {how} |")
L.append("")
L += ["## items/ (25 biểu tượng vật phẩm, vào atlas với tên `item_<tên file>`)", "",
      "| File | Là gì | id trong code |", "|---|---|---|"]
ITEMS = {"banh_thit": "Bánh thịt", "chia_khoa": "Chìa khóa", "co_thuoc": "Cỏ thuốc (id `herb`)", "cuoc": "Cuốc",
         "da": "Đá", "da_thu": "Da thú", "day_dan_dong": "Dây dẫn đồng", "gang_cao_su": "Găng cao su",
         "gay_go": "Gậy gỗ (id `stick`)", "go": "Khúc gỗ", "kiem_dan_dien": "Kiếm dẫn điện", "kiem_dong": "Kiếm đồng",
         "kiem_loi_quang": "Kiếm lôi quang", "ngoc_dien": "Ngọc điện", "nhua_cay": "Nhựa cây", "pin_da": "Pin đá",
         "qua_dien": "Quả điện (id `fruit`)", "quang_dong": "Quặng đồng", "riu": "Rìu", "sup_qua_dien": "Súp quả điện",
         "tan_du_nang_luc": "Tàn dư năng lực (tinh thể)", "thanh_go": "Thanh gỗ", "thanh_kim_loai": "Thanh kim loại",
         "thit": "Thịt", "thuoc_co": "Thuốc cỏ (bình thuốc xanh)"}
for f in sorted((SRC / "items").glob("*.png")):
    L.append(f"| `{f.stem}` | {ITEMS.get(f.stem, '?')} | `item_{f.stem}` |")
L += ["", "## ui/ (21 ảnh giao diện kiểu mới, CHƯA dùng trong code)", "",
      "Giao diện hiện tại vẫn dùng `assets/ui/` cũ. Bộ mới đang nằm ở `art_src/ui/`; khi làm lại giao diện hãy chép ảnh cần dùng",
      "sang `assets/ui/` (hoặc thư mục mới khai báo trong `pubspec.yaml`) và đổi tên gọi trong `lib/ui/`.", "",
      "| Ảnh mới | Thay cho ảnh cũ / công dụng |", "|---|---|"]
UI = {"btn_action_attack_interact": "nút hành động (tấn công / tương tác); thay `btn_interact`, `btn_slash`",
      "btn_skill_attract": "kỹ năng Hút", "btn_skill_lightning": "kỹ năng Sét", "btn_skill_push": "kỹ năng Đẩy",
      "boss_health_bar": "thanh máu boss", "dialogue_box_undertale": "khung hội thoại có ô chân dung (Giai đoạn 3)",
      "dialogue_portrait_frame": "khung chân dung", "hud_player_stats": "khung HUD máu + thể lực; thay `icon_heart`, `icon_stamina`",
      "joystick_base": "cần điều khiển (cùng tên với bản cũ, kích thước khác)", "joystick_knob": "núm cần điều khiển",
      "menu_btn_character": "thay `btn_character`", "menu_btn_inventory": "thay `btn_inventory`",
      "menu_btn_map": "thay `btn_map`", "menu_btn_npc_status": "mới: trạng thái NPC", "menu_btn_quest": "thay `btn_quest`",
      "menu_btn_settings": "thay `btn_settings`", "menu_btn_skills": "thay `btn_skills`",
      "panel_speaker_or_prompt": "ô tên người nói / gợi ý", "quick_bar_slots": "thanh 3 ô dùng nhanh",
      "slot_inventory_normal": "thay `slot_frame`", "slot_inventory_selected": "thay `slot_selected`"}
for f in sorted((SRC / "ui").glob("*.png")):
    L.append(f"| `{f.stem}` | {UI.get(f.stem, '?')} |")
(ROOT / "docs" / "ASSETS.md").write_text("\n".join(L) + "\n", encoding="utf-8")
print("đã ghi docs/ASSETS.md")
