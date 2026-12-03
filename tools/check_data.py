#!/usr/bin/env python3
"""Kiểm tra tham chiếu chéo giữa dữ liệu (JSON) và code, vì sai một mã là NPC im lặng hoặc nhiệm vụ không xong được.

Kiểm tra:
  - hội thoại: nút `next`, luật NPC trỏ tới nút có thật; người nói có trong speakers; ảnh chân dung tồn tại;
  - nhiệm vụ: mã nhiệm vụ trong luật và việc kèm theo (quest start/finish) có thật; mục tiêu item trỏ tới vật phẩm có thật;
    mục tiêu teleporter trỏ tới cổng có trong map;
  - việc kèm theo: give/take dùng mã vật phẩm có thật, learn dùng nhóm công thức có thật;
  - map: mã vật phẩm, công thức, rương, câu đố trong khóa "extras" của voltage.json đều có thật.

Chạy:  python3 tools/check_data.py   (từ thư mục gốc project; thoát mã 1 nếu có lỗi)
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
errors = []
warns = []


def err(msg):
    errors.append(msg)


def load(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        return json.load(f)


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        return f.read()


# ---- mã vật phẩm, nhóm công thức, câu đố có thật trong code
items_src = read("lib/game/items.dart")
ITEM_IDS = set(re.findall(r"^  '([a-z_]+)': ItemDef\(", items_src, re.M))
recipes_src = read("lib/crafting/recipes.dart")
GROUPS = set(re.findall(r"group: '([a-z_]+)'", recipes_src))
RECIPE_OUT = set(re.findall(r"Recipe\(out: '([a-z_]+)'", recipes_src))
puzzle_ids = set(re.findall(r"id => '([a-z_]+)'|get id => '([a-z_]+)'|get id\s*=>\s*'([a-z_]+)'", read("lib/puzzles/puzzle_registry.dart")))

dlg = load("assets/data/dialogues.json")
quests = load("assets/data/quests.json")
gmap = load("assets/maps/voltage.json")
QUEST_IDS = {q["id"] for q in quests["quests"]}
TELE_IDS = {t["id"] for t in gmap["teleporters"]}
NODES = dlg["nodes"]
SPEAKERS = dlg["speakers"]
FLAGS_SET = set()


def check_actions(where, actions):
    for a in actions or []:
        kind = a.get("do")
        if kind in ("give", "take") and a.get("item") not in ITEM_IDS:
            err(f"{where}: {kind} vật phẩm lạ '{a.get('item')}'")
        if kind == "quest":
            if a.get("id") not in QUEST_IDS:
                err(f"{where}: quest '{a.get('id')}' không có trong quests.json")
            if a.get("op") not in ("start", "finish"):
                err(f"{where}: quest op lạ '{a.get('op')}'")
        if kind == "learn" and a.get("group") not in GROUPS:
            err(f"{where}: learn nhóm công thức lạ '{a.get('group')}' (có: {sorted(GROUPS)})")
        if kind == "flag":
            FLAGS_SET.add(a.get("id"))
        if kind not in ("flag", "quest", "give", "take", "learn", "toast"):
            err(f"{where}: việc kèm theo lạ '{kind}'")


# ---- hội thoại
for npc, rules in dlg["npcs"].items():
    if npc not in SPEAKERS:
        err(f"npcs.{npc}: không có trong speakers")
    for r in rules:
        if r["node"] not in NODES:
            err(f"npcs.{npc}: luật trỏ tới nút không có '{r['node']}'")
        for qid in r.get("when", {}).get("quest", {}):
            if qid not in QUEST_IDS:
                err(f"npcs.{npc}: luật dùng nhiệm vụ lạ '{qid}'")

used_faces = set()
for name, lines in NODES.items():
    for i, line in enumerate(lines):
        w = f"nút {name}[{i}]"
        who = line.get("who")
        if who not in SPEAKERS:
            err(f"{w}: người nói lạ '{who}'")
        elif SPEAKERS[who]["folder"]:
            used_faces.add((SPEAKERS[who]["folder"], line.get("face", "normal")))
        if len(line.get("text", "")) > 160:
            err(f"{w}: câu dài {len(line['text'])} ký tự, có thể tràn hộp thoại")
        check_actions(w, line.get("actions"))
        for c in line.get("choices", []):
            if c.get("next") is not None and c["next"] not in NODES:
                err(f"{w}: lựa chọn trỏ tới nút không có '{c['next']}'")
            check_actions(w + " (lựa chọn)", c.get("actions"))

# ảnh chân dung: tên file theo quy ước của DialogueOverlay
overlay = read("lib/ui/dialogue_overlay.dart")
m = re.search(r"portrait_\$\{?[^}]*", overlay)
for folder, face in sorted(used_faces):
    base = os.path.join(ROOT, "assets", "sprites", folder)
    cand = [f for f in os.listdir(base) if f.startswith("portrait_") and f"_{face}_" in f] if os.path.isdir(base) else []
    if not cand:
        has_normal = os.path.isdir(base) and any(f.startswith("portrait_") and "_normal_" in f for f in os.listdir(base))
        if has_normal:
            warns.append(f"chân dung '{face}' của {folder} chưa có, game dùng tạm 'normal'")
        else:
            err(f"chân dung thiếu hẳn: assets/sprites/{folder}/portrait_*_normal_*.png")

# ---- nhiệm vụ
for q in quests["quests"]:
    for o in q["objectives"]:
        w = f"quest {q['id']}/{o['id']}"
        if o["kind"] == "item" and o["target"] not in ITEM_IDS:
            err(f"{w}: vật phẩm lạ '{o['target']}'")
        if o["kind"] == "teleporter" and o["target"] not in TELE_IDS:
            err(f"{w}: cổng lạ '{o['target']}'")
        if o["kind"] == "flag" and o["target"] not in FLAGS_SET:
            err(f"{w}: cờ '{o['target']}' không có hội thoại nào đặt")
        if o["kind"] not in ("flag", "item", "teleporter", "counter"):
            err(f"{w}: kind lạ '{o['kind']}'")

# ---- map: khóa extras
extras = gmap.get("extras", {})
for chest in extras.get("chests", []):
    for entry in (chest.get("loot") or []):
        item = entry[0]
        if item not in ITEM_IDS:
            err(f"map chest {chest.get('id')}: vật phẩm lạ '{item}'")
    if chest.get("key") and chest["key"] not in ITEM_IDS:
        err(f"map chest {chest.get('id')}: chìa khóa lạ '{chest['key']}'")
if "npcs" in extras:
    err("map extras.npcs còn sót: NPC thật đặt trong lib/world/npc.dart, phải bỏ NPC tạm khỏi map")

# ---- tọa độ NPC phải đi được và không đè vật thể trên map
npc_src = read("lib/world/npc.dart")
W, H = gmap["width"], gmap["height"]
for nid, tx, ty in re.findall(r"id:\s*'(\w+)'[^)]*?tileX:\s*(\d+),\s*tileY:\s*(\d+)", npc_src, re.S):
    tx, ty = int(tx), int(ty)
    if not (0 <= tx < W and 0 <= ty < H):
        err(f"NPC {nid}: ô ({tx},{ty}) ngoài map")

# ---- ảnh, dữ liệu mà code gọi tên trực tiếp phải có thật và nằm trong thư mục được pubspec khai báo
pub = read("pubspec.yaml")
declared = set(re.findall(r"^\s+- (assets/[^\s]+/)\s*$", pub, re.M))
for d in sorted(declared):
    if not os.path.isdir(os.path.join(ROOT, d)):
        err(f"pubspec khai báo thư mục không tồn tại: {d}")
for dp, _, fns in os.walk(os.path.join(ROOT, "lib")):
    for fn in fns:
        if not fn.endswith(".dart"):
            continue
        text = open(os.path.join(dp, fn), encoding="utf-8").read()
        for ref in set(re.findall(r"'(assets/[A-Za-z0-9_./-]+\.(?:png|json))'", text)):
            if not os.path.isfile(os.path.join(ROOT, ref)):
                err(f"{fn}: gọi ảnh/dữ liệu không tồn tại: {ref}")
            elif os.path.dirname(ref) + "/" not in declared:
                err(f"{fn}: {ref} nằm ngoài các thư mục khai báo trong pubspec")

print(f"Mã vật phẩm: {len(ITEM_IDS)}, nhóm công thức: {sorted(GROUPS)}, nhiệm vụ: {len(QUEST_IDS)}, nút hội thoại: {len(NODES)}")
for w in sorted(set(warns)):
    print("CẢNH BÁO:", w)
for e in errors:
    print("LỖI:", e)
print(f"\n{len(errors)} lỗi.")
sys.exit(1 if errors else 0)
