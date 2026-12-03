#!/usr/bin/env python3
"""Kiểm tra tĩnh nhanh cho code Dart khi KHÔNG có Flutter/Dart trong máy.

KHÔNG thay được `flutter build`. Chỉ bắt được những lỗi gộp code hay gặp:
  1. ngoặc ( ) [ ] { } không cân;
  2. import trỏ tới file không tồn tại (đường dẫn tương đối) hoặc package lạ;
  3. dùng tên class/hàm/hằng của project nhưng file chưa import file định nghĩa nó;
  4. gọi thành viên không có thật của một số class dùng chung (GameState, Player, Inventory,
     QuestLog, SkillBook, config...), ví dụ session.inputLocked khi đã đổi tên;
  5. khai báo trùng tên ở hai file khác nhau.

Chạy:  python3 tools/check_dart.py   (từ thư mục gốc project; thoát mã 1 nếu có lỗi)
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIB = os.path.join(ROOT, "lib")
ALLOWED_PACKAGES = ("package:flutter/", "package:flame/")
IDENT = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")


# ------------------------------------------------------------------ bóc chú thích và chuỗi
def scan(src):
    """Trả về (code, idents): code đã thay chuỗi bằng '' và bỏ chú thích; idents gồm cả tên nằm trong ${...}."""
    out = []
    idents = set()
    i, n = 0, len(src)

    def read_string(i, quote, raw):
        # i đang ở ký tự đầu tiên SAU dấu mở. Trả về vị trí sau dấu đóng.
        triple = src.startswith(quote * 3, i - 1) and False
        return i

    while i < n:
        c = src[i]
        if src.startswith("//", i):
            j = src.find("\n", i)
            i = n if j < 0 else j
            continue
        if src.startswith("/*", i):
            j = src.find("*/", i + 2)
            i = n if j < 0 else j + 2
            continue
        if c in "'\"" or (c == "r" and i + 1 < n and src[i + 1] in "'\"" and not (i > 0 and (src[i - 1].isalnum() or src[i - 1] == "_"))):
            raw = c == "r"
            if raw:
                i += 1
                c = src[i]
            q = c
            triple = src.startswith(q * 3, i)
            i += 3 if triple else 1
            while i < n:
                ch = src[i]
                if ch == "\\" and not raw:
                    i += 2
                    continue
                if triple and src.startswith(q * 3, i):
                    i += 3
                    break
                if not triple and ch == q:
                    i += 1
                    break
                if not triple and ch == "\n":
                    break  # chuỗi lỗi, thoát để không nuốt cả file
                if not raw and ch == "$":
                    if i + 1 < n and src[i + 1] == "{":
                        depth, j = 1, i + 2
                        while j < n and depth:
                            if src[j] == "{":
                                depth += 1
                            elif src[j] == "}":
                                depth -= 1
                            j += 1
                        inner = src[i + 2 : j - 1]
                        sub_code, sub_ids = scan(inner)
                        idents |= sub_ids
                        idents |= set(IDENT.findall(sub_code))
                        i = j
                        continue
                    m = IDENT.match(src, i + 1)
                    if m:
                        idents.add(m.group(0))
                        i = m.end()
                        continue
                i += 1
            out.append("''")
            continue
        out.append(c)
        i += 1
    return "".join(out), idents


def balance(code):
    pairs = {")": "(", "]": "[", "}": "{"}
    stack = []
    line = 1
    for ch in code:
        if ch == "\n":
            line += 1
        elif ch in "([{":
            stack.append((ch, line))
        elif ch in pairs:
            if not stack or stack[-1][0] != pairs[ch]:
                return f"ngoặc '{ch}' thừa hoặc sai chỗ ở dòng {line}"
            stack.pop()
    if stack:
        return f"ngoặc '{stack[-1][0]}' mở ở dòng {stack[-1][1]} chưa đóng"
    return None


# ------------------------------------------------------------------ đọc project
class DartFile:
    def __init__(self, path):
        self.path = path
        self.rel = os.path.relpath(path, LIB)
        self.src = open(path, encoding="utf-8").read()
        self.code, self.interp_idents = scan(self.src)
        self.imports = []  # (uri, show_set|None, hide_set)
        self.exports = []
        self.defs = set()
        self.classes = {}  # tên -> thân class (code)

    def parse(self):
        for m in re.finditer(r"^\s*(import|export)\s+'([^']+)'([^;]*);", self.src, re.M):
            kind, uri, tail = m.groups()
            show = re.search(r"\bshow\s+([A-Za-z0-9_,\s]+)", tail)
            hide = re.search(r"\bhide\s+([A-Za-z0-9_,\s]+)", tail)
            entry = (
                uri,
                {s.strip() for s in show.group(1).split(",")} if show else None,
                {s.strip() for s in hide.group(1).split(",")} if hide else set(),
            )
            (self.imports if kind == "import" else self.exports).append(entry)
        # định nghĩa cấp cao nhất (độ sâu ngoặc nhọn = 0)
        depth = 0
        for line in self.code.split("\n"):
            if depth == 0:
                m = re.match(r"\s*(?:abstract\s+|sealed\s+|final\s+|base\s+|interface\s+|mixin\s+)*(?:class|enum|mixin|typedef|extension)\s+([A-Za-z_]\w*)", line)
                if m:
                    self.defs.add(m.group(1))
                else:
                    m = re.match(r"\s*(?:const|final|late\s+final|var)\s+(?:[\w<>?,\s\.]+?\s+)?([A-Za-z_]\w*)\s*=", line)
                    if m:
                        self.defs.add(m.group(1))
                    else:
                        m = re.match(r"\s*(?:Future<[^>]*>|Future|void|bool|int|double|String|[A-Z]\w*(?:<[^>]*>)?\??)\s+([a-zA-Z_]\w*)\s*\(", line)
                        if m and m.group(1) not in ("if", "for", "while", "switch", "return", "Function"):
                            self.defs.add(m.group(1))
            depth += line.count("{") - line.count("}")
        # thân từng class (để kiểm tra thành viên)
        for m in re.finditer(r"(?:abstract\s+|final\s+|base\s+)*(?:class|mixin|enum)\s+([A-Za-z_]\w*)[^{;]*\{", self.code):
            name, start = m.group(1), m.end()
            d, j = 1, start
            while j < len(self.code) and d:
                d += {"{": 1, "}": -1}.get(self.code[j], 0)
                j += 1
            self.classes[name] = self.code[start : j - 1]


def members_of(body):
    """Tên thành viên khai báo ở cấp 1 của thân class (trường, getter, hàm, hằng static, giá trị enum)."""
    names = set()
    depth = 0
    for line in body.split("\n"):
        if depth == 0:
            s = line.strip()
            for m in re.finditer(r"\bget\s+([A-Za-z_]\w*)", s):
                names.add(m.group(1))
            m = re.match(r"(?:static\s+|final\s+|late\s+|const\s+|external\s+|covariant\s+|@override\s+)*(?:[\w<>?,\.\s\(\)]+?\s+)?([A-Za-z_]\w*)\s*(?:=|;|\()", s)
            if m:
                names.add(m.group(1))
            m = re.match(r"(?:this\.)?([A-Za-z_]\w*)\s*,\s*$", s)
            if m:
                names.add(m.group(1))  # giá trị enum
            for m in re.finditer(r"Function\([^;{]*\)\??\s+([A-Za-z_]\w*)\s*[;=]", s):
                names.add(m.group(1))  # trường kiểu hàm
            for m in re.finditer(r"\bthis\.([A-Za-z_]\w*)", s):
                names.add(m.group(1))  # tham số this.xxx trong constructor
            for m in re.finditer(r"\b(?:final|late)\s+[\w<>?,\.\s]+?\s+([A-Za-z_]\w*)\s*[;=]", s):
                names.add(m.group(1))
        depth += line.count("{") - line.count("}") + line.count("(") - line.count(")") + line.count("[") - line.count("]")
    return names


def main():
    files = {}
    for dp, _, fns in os.walk(LIB):
        for fn in fns:
            if fn.endswith(".dart"):
                f = DartFile(os.path.join(dp, fn))
                f.parse()
                files[f.path] = f

    errors, warns = [], []

    # 1 + 2: ngoặc và import
    resolved = {}  # path -> danh sách (path đích, show, hide)
    for f in files.values():
        e = balance(f.code)
        if e:
            errors.append(f"{f.rel}: {e}")
        resolved[f.path] = []
        for kind, lst in (("import", f.imports), ("export", f.exports)):
            for uri, show, hide in lst:
                if uri.startswith("dart:"):
                    continue
                if uri.startswith("package:"):
                    if not uri.startswith(ALLOWED_PACKAGES):
                        errors.append(f"{f.rel}: {kind} package lạ '{uri}' (chưa có trong pubspec)")
                    continue
                target = os.path.normpath(os.path.join(os.path.dirname(f.path), uri))
                if target not in files:
                    errors.append(f"{f.rel}: {kind} '{uri}' trỏ tới file không tồn tại")
                else:
                    resolved[f.path].append((target, show, hide, kind))

    # định nghĩa -> file
    owner = {}
    for f in files.values():
        for d in f.defs:
            if d.startswith("_"):
                continue
            owner.setdefault(d, []).append(f.path)
    for name, paths in owner.items():
        if len(paths) > 1:
            warns.append(f"tên '{name}' khai báo ở nhiều file: " + ", ".join(os.path.relpath(p, LIB) for p in paths))

    def visible(f):
        """Các tên project nhìn thấy được từ file f (import trực tiếp, đi qua export)."""
        seen, out = set(), set()

        def add(path, show, hide):
            tf = files[path]
            names = {d for d in tf.defs if not d.startswith("_")}
            if show is not None:
                names &= show
            names -= hide
            out.update(names)
            for t2, s2, h2, k2 in resolved[path]:
                if k2 == "export" and (t2, show) not in seen:
                    seen.add((t2, show))
                    add(t2, s2, h2)

        for t, show, hide, kind in resolved[f.path]:
            if kind == "import":
                add(t, show, hide)
        return out | f.defs

    # 3: dùng tên chưa import
    for f in files.values():
        vis = visible(f)
        used = set()
        for m in IDENT.finditer(f.code):
            s = m.start()
            prev = f.code[s - 1] if s > 0 else " "
            if prev == ".":
                continue
            used.add(m.group(0))
        used |= f.interp_idents
        for name in sorted(used):
            if name in owner and name not in vis:
                if f.path in owner[name]:
                    continue
                errors.append(f"{f.rel}: dùng '{name}' (định nghĩa ở {os.path.relpath(owner[name][0], LIB)}) nhưng chưa import")

    # 4: thành viên của các class dùng chung
    class_members = {}
    for f in files.values():
        for cname, body in f.classes.items():
            class_members.setdefault(cname, set()).update(members_of(body))
    base_notifier = {"addListener", "removeListener", "notifyListeners", "dispose", "hasListeners", "value"}
    # (mẫu biểu thức nhận) -> tên class. Kiểm tra `<mẫu>.thành_viên`.
    receivers = [
        (r"\bsession", "GameState"),
        (r"\bsession\.inventory", "Inventory"),
        (r"\bsession\.skills", "SkillBook"),
        (r"\bsession\.progress", "PlayerProgress"),
        (r"\bsession\.quests", "QuestLog"),
        (r"\bsession\.dialogue", "DialogueRunner"),
        (r"\bsession\.combat", "CombatEvents"),
        (r"\bGameConfig", "GameConfig"),
        (r"\bCombatConfig", "CombatConfig"),
        (r"\bCraftConfig", "CraftConfig"),
        (r"\bGameplay", "Gameplay"),
        (r"\bGameplay\.state", "GameplayState"),
        (r"\bplayer", "Player"),
        (r"\b_player", "Player"),
    ]
    component_ok = {"position", "size", "anchor", "priority", "angle", "scale", "x", "y", "add", "addAll", "children", "removeFromParent",
                    "isMounted", "parent", "toRect", "absolutePosition", "center", "game", "findGame", "onLoad", "update", "render"}
    extra_ok = base_notifier | {"clone", "toString", "hashCode", "runtimeType"}
    for f in files.values():
        for pat, cname in receivers:
            if cname not in class_members:
                continue
            for m in re.finditer(pat + r"(?!\w)(\??)\.([A-Za-z_]\w*)", f.code):
                if pat == r"\bsession" and f.code[m.end(0) :].startswith(("",)):
                    pass
                name = m.group(2)
                # tránh bắt nhầm khi receiver dài hơn (session.inventory.x được bắt riêng ở mẫu dài hơn)
                if pat in (r"\bsession", r"\bGameplay") and name in ("inventory", "skills", "progress", "quests", "dialogue", "combat", "state") and cname in ("GameState", "Gameplay"):
                    if name in class_members[cname]:
                        continue
                if name.startswith("_") or (cname == "Player" and name in component_ok):
                    continue
                if name not in class_members[cname] and name not in extra_ok:
                    line = f.code.count("\n", 0, m.start()) + 1
                    errors.append(f"{f.rel}:{line}: {cname} không có thành viên '{name}'")

    for w in warns:
        print("CẢNH BÁO:", w)
    for e in sorted(set(errors)):
        print("LỖI:", e)
    print(f"\nĐã kiểm tra {len(files)} file Dart: {len(set(errors))} lỗi, {len(warns)} cảnh báo.")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
