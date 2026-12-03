#!/usr/bin/env python3
"""Đặt lên map các vật thể của chế tạo, thu thập và câu đố: bàn chế tạo, trụ câu đố, rương, ghi chép, khối đẩy,
nguyên liệu nhặt tay; đồng thời giữ chỗ cho 5 NPC thật và đặt bếp lửa của Bà Ôm cạnh bà.

Không chạy trực tiếp. make_map.build_layout() gọi build(ctx) sau khi mọi thứ khác đã đặt xong,
nên các vật thể ở đây luôn nằm CUỐI danh sách objects (mã vật thể cũ không bị xê dịch)
và dùng bộ sinh ngẫu nhiên riêng (không làm đổi bố cục cây, đá cũ).

Kết quả trả về là dict "extras" được build_world.py ghi vào voltage.json. Phía game (lib/world/map_extras.dart)
đọc dict này, rồi khớp từng vật thể theo khóa "x,y,tên_hình" để tạo đúng loại thành phần.

Quy ước trong extras:
  stations   vật thể CÓ SẴN trên map được dùng làm bàn chế tạo / lò rèn (khớp theo x, y, t)
  lamps      cây đèn của làng, sáng lên khi xong nhiệm vụ của Bé Tụ
  terminals  trụ điện mở bảng câu đố (type: conductivity | circuit | rods)
  chests     rương: needs = "" (mở thẳng) | "puzzle:<id>" | "key" | "code:<id>"
  notes      bảng ghi chép của dân cũ (nội dung chữ nằm ở đây, sửa không cần sửa code)
  blocks     khối gỗ để đẩy, plates: tấm cơ quan (khối nằm lên là giải xong câu đố cùng id)
  reach      các ô phải đi tới được (make_map kiểm tra)

NPC KHÔNG nằm trong extras: vị trí NPC viết trong lib/world/npc.dart (npcDefs). File này đọc lại các ô đó để
giữ chỗ (không đặt rương, bếp lên đó) và kiểm tra Toàn đi tới được.
"""
import re
from pathlib import Path
from types import SimpleNamespace  # noqa: F401  (ctx do make_map dựng)

NPC_FILE = Path(__file__).resolve().parent.parent / "lib" / "world" / "npc.dart"

WALK = "gdmtreRcs"   # các loại nền đi được


def read_npc_tiles():
    """Đọc ô đứng của NPC từ lib/world/npc.dart: {"von": (x, y), ...}."""
    src = NPC_FILE.read_text(encoding="utf-8")
    tiles = {m[0]: (int(m[1]), int(m[2]))
             for m in re.findall(r"NpcDef\(id: '(\w+)', name: '[^']*', tileX: (\d+), tileY: (\d+)\)", src)}
    assert len(tiles) == 5, f"map_extras: đọc được {len(tiles)}/5 NPC từ {NPC_FILE}"
    return tiles


def build(ctx):
    place, zmask, rng = ctx.place, ctx.zmask, ctx.rng
    solid, occ, dec, protect, ground, objects = ctx.solid, ctx.occ, ctx.dec, ctx.protect, ctx.ground, ctx.objects
    W, H = ctx.W, ctx.H
    CAT = ctx.CAT

    extras = {"stations": [], "lamps": [], "terminals": [], "chests": [], "notes": [], "blocks": [],
          "plates": [], "reach": []}
    used_items = set()

    # ---- giữ chỗ cho 5 NPC thật (lib/world/npc.dart): chặn ô, không cho đặt gì đè lên, ô phía nam phải đi được
    npc_tiles = read_npc_tiles()
    for nid, (nx, ny) in npc_tiles.items():
        assert not solid[ny, nx], f"map_extras: ô của NPC {nid} ({nx},{ny}) đã bị chặn sẵn, đổi tileX/tileY trong npc.dart"
        solid[ny, nx] = True
        occ[ny, nx] = True
        extras["reach"].append([nx, ny + 1])

    def foot(name):
        e = CAT[name]
        f = e["foot"]
        return (len(f[0]), len(f)) if isinstance(f[0], str) else (f[0], f[1])

    def front_ok(x, y, w, h):
        """Ô ngay trước (phía nam) chân vật thể phải đi được để Toàn đứng bấm."""
        fy = y + h
        for i in range(w):
            fx = x + i
            if not (0 <= fx < W and 0 <= fy < H):
                return False
            if solid[fy, fx] or ground[fy, fx] not in WALK:
                return False
        return True

    def near(name, cx, cy, maxr=14, protected_ok=False, **kw):
        """Đặt vật thể gần (cx, cy): thử các ô theo vòng tròn mở rộng dần. Trả về (x, y).
        protected_ok=True cho phép đặt trên ô giữ trống (đường lát, sân làng): tự kiểm tra ô trống rồi đặt cưỡng bức."""
        w, h = foot(name)
        for r in range(0, maxr + 1):
            cand = [(cx + dx, cy + dy) for dy in range(-r, r + 1) for dx in range(-r, r + 1)
                    if max(abs(dx), abs(dy)) == r]
            order = rng.permutation(len(cand))
            for k in order:
                x, y = cand[int(k)]
                if not (6 <= x < W - 6 and 6 <= y < H - 6):
                    continue
                if not front_ok(x, y, w, h):
                    continue
                if protected_ok:
                    cells = [(x + i, y + j) for j in range(h) for i in range(w)]
                    if any(solid[b, a] or occ[b, a] or dec[b, a] or ground[b, a] not in WALK for a, b in cells):
                        continue
                    ok = place(name, x, y, force=True, **kw)
                else:
                    ok = place(name, x, y, **kw)
                if ok:
                    extras["reach"].append([x, y + h])
                    return x, y
        raise AssertionError(f"map_extras: không đặt được {name} gần ({cx},{cy})")

    def sprinkle(item_t, item_id, n, zone_name, min_dist=6.0, center=None, radius=None):
        """Rải n vật phẩm nhặt tay trong khu zone_name, cách nhau ít nhất min_dist ô."""
        mask = zmask(zone_name)
        cand = [(int(x), int(y)) for y, x in zip(*mask.nonzero()) if ground[y, x] in "gdt"]
        if center is not None:
            cand = [(x, y) for x, y in cand if (x - center[0]) ** 2 + (y - center[1]) ** 2 <= radius ** 2]
        order = rng.permutation(len(cand))
        pts = []
        for k in order:
            x, y = cand[int(k)]
            if (x, y) in used_items or dec[y, x]:
                continue
            if any((x - a) ** 2 + (y - b) ** 2 < min_dist ** 2 for a, b in pts):
                continue
            if place(item_t, x, y, item=item_id):
                pts.append((x, y))
                used_items.add((x, y))
                extras["reach"].append([x, y])
            if len(pts) >= n:
                break
        assert len(pts) == n, f"map_extras: chỉ rải được {len(pts)}/{n} {item_id} ở {zone_name}"

    def pickup_near(item_t, item_id, cx, cy, maxr=8):
        for r in range(0, maxr + 1):
            cand = [(cx + dx, cy + dy) for dy in range(-r, r + 1) for dx in range(-r, r + 1)
                    if max(abs(dx), abs(dy)) == r]
            for k in rng.permutation(len(cand)):
                x, y = cand[int(k)]
                if (x, y) in used_items or solid[y, x] or dec[y, x] or ground[y, x] not in "gdt":
                    continue
                if place(item_t, x, y, item=item_id):
                    used_items.add((x, y))
                    extras["reach"].append([x, y])
                    return
        raise AssertionError(f"map_extras: không đặt được {item_id} gần ({cx},{cy})")

    def find_obj(t, x, y):
        for o in objects:
            if o["t"] == t and o["x"] == x and o["y"] == y:
                return o
        raise AssertionError(f"map_extras: không thấy {t} ở ({x},{y})")

    # ------------------------------------------------------------ bàn chế tạo, lò rèn, đèn làng (có sẵn trên map)
    find_obj("prop_cart_front", 61, 75)
    find_obj("building_forge_furnace", 66, 74)
    find_obj("prop_lamp_post", 76, 50)
    extras["stations"] = [
        {"k": "workbench", "t": "prop_cart_front", "x": 61, "y": 75},
        {"k": "forge", "t": "building_forge_furnace", "x": 66, "y": 74},
    ]
    extras["lamps"] = [{"t": "prop_lamp_post", "x": 76, "y": 50}]

    # ------------------------------------------------------------ nguyên liệu nhặt tay đầu game
    # Gỗ và Đá nhặt tay: đủ cho nhiệm vụ của Ampe và chế Rìu, Cuốc trước khi có dụng cụ.
    sprinkle("item_go", "wood", 10, "start", 7.0, center=(40, 92), radius=34)
    sprinkle("item_da", "stone", 10, "start", 7.0, center=(60, 92), radius=34)
    sprinkle("item_go", "wood", 4, "village", 6.0)
    sprinkle("item_da", "stone", 4, "village", 6.0)
    # Quặng đồng: thêm ở Mỏ Đá (map gốc chỉ có 2 mỏm), cần Cuốc để đào
    ctx.scatter([("ore_copper_glow", 1)], zmask("quarry") & (ground != "M"), 6.0, 10)

    # ------------------------------------------------------------ Rừng Khô: đố dẫn điện / cách điện (cần Hút)
    tx, ty = near("prop_crystal_lantern", 16, 36)
    extras["terminals"].append({"id": "dry_conduct", "type": "conductivity", "t": "prop_crystal_lantern", "x": tx, "y": ty})
    cx, cy = near("prop_barrel_tall", tx + 3, ty + 2)
    extras["chests"].append({"id": "dry_chest", "t": "prop_barrel_tall", "x": cx, "y": cy, "needs": "puzzle:dry_conduct",
                         "name": "Rương cổ", "loot": [["key", 1], ["herb", 2], ["sap", 2]]})
    for _ in range(2):
        pickup_near("item_thanh_kim_loai", "metal_rod", tx, ty, 10)
        pickup_near("item_thanh_go", "wood_rod", tx, ty, 10)
    # ghi chép số 1 và 2 (mật khẩu rương ở Mỏ Đá)
    nx, ny = near("prop_signpost", 24, 40)
    extras["notes"].append({"id": "note1", "t": "prop_signpost", "x": nx, "y": ny, "title": "Ghi chép của dân cũ (I)",
                        "text": "Rương ở mỏ khóa bằng bốn con số. Số thứ nhất bằng số thanh kim loại ta mang vào mỏ chuyến đầu: ba."})
    nx, ny = near("prop_signpost", 36, 68)
    extras["notes"].append({"id": "note2", "t": "prop_signpost", "x": nx, "y": ny, "title": "Ghi chép của dân cũ (II)",
                        "text": "Số thứ hai là số tia sét giáng xuống trong đêm cuối cùng của làng: bảy."})

    # ------------------------------------------------------------ Mỏ Đá: mạch điện (cần Đẩy), đẩy khối, rương khóa, mật khẩu
    tx, ty = near("prop_crystal_lantern", 126, 68)
    extras["terminals"].append({"id": "quarry_circuit", "type": "circuit", "t": "prop_crystal_lantern", "x": tx, "y": ty})
    cx, cy = near("prop_barrel_tall", tx + 3, ty + 2)
    extras["chests"].append({"id": "quarry_circuit_chest", "t": "prop_barrel_tall", "x": cx, "y": cy,
                         "needs": "puzzle:quarry_circuit", "name": "Hòm thợ mỏ",
                         "loot": [["fruit_soup", 1], ["copper_ore", 3]]})
    # đẩy khối: tìm một hàng 6 ô thoáng trong mỏ, khối ở ô đầu, tấm cơ quan cách 3 ô
    spot = None
    for y in range(58, 84):
        for x in range(122, 146):
            cells = [(x + i, y) for i in range(-1, 5)]
            if all(0 <= a < W and not solid[y, a] and not occ[y, a] and not protect[y, a] and not dec[y, a]
                   and ground[y, a] in "gdtre" for a, _ in cells):
                if front_ok(x, y, 5, 1) and not solid[y - 1, x:x + 5].any() and not solid[y - 1, x - 1]:
                    spot = (x, y)
                    break
        if spot:
            break
    assert spot, "map_extras: không có chỗ đặt câu đố đẩy khối ở Mỏ Đá"
    bx, by = spot
    assert place("prop_crate", bx, by)
    assert place("rock_flat", bx + 3, by)
    extras["blocks"].append({"id": "quarry_push", "t": "prop_crate", "x": bx, "y": by})
    extras["plates"].append({"id": "quarry_push", "t": "rock_flat", "x": bx + 3, "y": by})
    extras["reach"] += [[bx - 1, by], [bx + 3, by + 1]]
    for i in range(-1, 5):
        protect[by, bx + i] = True      # giữ trống hàng ray để khối trượt
    cx, cy = near("prop_barrel_tall", bx + 5, by + 3)
    extras["chests"].append({"id": "quarry_push_chest", "t": "prop_barrel_tall", "x": cx, "y": cy,
                         "needs": "puzzle:quarry_push", "name": "Hòm cơ quan",
                         "loot": [["herb", 3], ["wood", 3], ["copper_ore", 2]]})
    # rương khóa cần chìa (chìa nằm trong Rương cổ ở Rừng Khô)
    cx, cy = near("prop_barrel_tall", 134, 62)
    extras["chests"].append({"id": "quarry_key_chest", "t": "prop_barrel_tall", "x": cx, "y": cy, "needs": "key",
                         "name": "Kho khóa", "loot": [["stone_battery", 1], ["fruit", 2], ["herb_potion", 1]]})
    # rương mật khẩu 3768
    cx, cy = near("prop_barrel_tall", 142, 74)
    extras["chests"].append({"id": "quarry_code_chest", "t": "prop_barrel_tall", "x": cx, "y": cy, "needs": "code:quarry_code",
                         "name": "Rương mật khẩu", "loot": [["herb_potion", 2], ["stone_battery", 1], ["copper_ore", 2]]})
    nx, ny = near("prop_signpost", 128, 78)
    extras["notes"].append({"id": "note3", "t": "prop_signpost", "x": nx, "y": ny, "title": "Ghi chép của dân cũ (III)",
                        "text": "Số thứ ba gấp đôi số thứ nhất."})

    # ------------------------------------------------------------ Đầm Lầy Sấm: cột thu lôi dẫn sét (cần Gọi sét)
    tx, ty = near("prop_crystal_lantern", 49, 26)
    extras["terminals"].append({"id": "swamp_rods", "type": "rods", "t": "prop_crystal_lantern", "x": tx, "y": ty})
    cx, cy = near("prop_barrel_tall", tx + 3, ty + 1)
    extras["chests"].append({"id": "swamp_chest", "t": "prop_barrel_tall", "x": cx, "y": cy, "needs": "puzzle:swamp_rods",
                         "name": "Hòm bia đá", "loot": [["herb_potion", 1], ["fruit", 3], ["copper_ore", 2]]})
    for _ in range(4):
        pickup_near("item_thanh_kim_loai", "metal_rod", tx, ty, 14)
    nx, ny = near("prop_signpost", 78, 30)
    extras["notes"].append({"id": "note4", "t": "prop_signpost", "x": nx, "y": ny, "title": "Ghi chép của dân cũ (IV)",
                        "text": "Số cuối bằng tổng hai số đầu trừ đi hai."})

    # ------------------------------------------------------------ rương rải rác (mở thẳng)
    for z, cen, loot in [("start", (34, 90), [["herb", 2], ["fruit", 2]]),
                         ("start", (70, 100), [["wood", 3], ["stone", 2]]),
                         ("dry", (30, 60), [["herb", 2], ["sap", 1]]),
                         ("swamp", (100, 20), [["fruit", 3]])]:
        cx, cy = near("prop_barrel_tall", cen[0], cen[1], 20)
        extras["chests"].append({"id": f"loose_{cx}_{cy}", "t": "prop_barrel_tall", "x": cx, "y": cy, "needs": "",
                             "name": "Thùng gỗ", "loot": loot})

    # ------------------------------------------------------------ bếp lửa của Bà Ôm (cạnh bà)
    kx, ky = near("prop_campfire", npc_tiles["om"][0] + 2, npc_tiles["om"][1], 5, protected_ok=True)
    extras["reach"].append([kx, ky + 1])

    return extras
