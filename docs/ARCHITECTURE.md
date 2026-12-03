# Kiến trúc và điểm nối

Tài liệu cho người (hoặc agent) làm tiếp. Thay cho `HOOKS.md` (Giai đoạn 5) và `PHASE4_HOOKS.md` (Giai đoạn 4) cũ.
Mọi con số tạm nằm trong `lib/config.dart`. Chưa build thử: xem `README.md`.

## 1. Luồng khởi động (`FantasyGame.onLoad`)

1. Nạp atlas thế giới, map (`voltage.json`), ảnh Toàn (đi, đứng, chém, hút, Đẩy).
2. Tạo `GameMap` (chưa thêm vào thế giới); nạp hội thoại và nhiệm vụ (JSON).
3. Dựng 5 NPC, mỗi người chiếm một ô va chạm (`map.extraBlocked`).
4. Tạo Toàn. `Gameplay.attach(...)` nạp khóa `extras` của map, **rồi mới** `world.add(gameMap)` để chunk đầu dựng đúng loại vật thể.
5. Tạo quái, `MobSpawner`, `CombatSystem`; nối `session.combat.shake`.
6. Mở menu thì `pauseEngine()`, đóng thì `resumeEngine()`. Cảnh mở đầu chạy nếu chưa có cờ `intro_done`.

## 2. Bản đồ file

| Thư mục / file | Việc |
|---|---|
| `lib/config.dart` | `GameConfig`, `CombatConfig`, `CraftConfig`: mọi hằng số |
| `lib/game/game_state.dart` | Trạng thái dùng chung (xem mục 3), `GameMenu`, `useItem`, `runActions` |
| `lib/game/gameplay.dart` | `Gameplay` (cửa vào cho vật thể thế giới và bảng chế tạo, câu đố), `GameplayState` |
| `lib/game/player.dart` | Toàn: đi, chạy nhanh, thể lực, chém, phép, bị đánh, ngất, đi theo kịch bản |
| `lib/game/fantasy_game.dart` | Game Flame: camera, tương tác, dịch chuyển, ngất và hồi sinh, lệnh cho cảnh phim |
| `lib/game/dialogue.dart`, `quest.dart`, `cutscenes.dart` | Hội thoại (đọc JSON), nhiệm vụ, kịch bản cảnh phim |
| `lib/game/items.dart`, `inventory.dart` | Bảng vật phẩm duy nhất, túi đồ 24 ô |
| `lib/combat/` | `mob_defs`, `mob`, `spawner`, `combat_system`, `skills`, `progress`, `effects`, `combat_events` |
| `lib/crafting/recipes.dart` | Công thức (trường `group` = NPC phải dạy) |
| `lib/puzzles/` | `Puzzle` + `puzzle_registry.dart`; mỗi loại một file |
| `lib/world/` | Map, atlas, chunk, vật thể; `gather_objects`, `puzzle_objects`, `object_factory`, `map_extras`, `npc` |
| `lib/ui/` | HUD (`hud.dart`) và mọi bảng; `play_panels.dart` dựng bảng chế tạo và câu đố |

## 3. `GameState` (giao diện lắng nghe, game ghi)

- Máu, thể lực: `hp`, `stamina`, `maxHp`, `maxStamina` (tối đa tăng theo cấp, tính từ `progress`).
- `progress` (cấp, EXP, cấp thế giới), `skills` (6 phép, 3 ô nút, bậc thành thạo), `combat` (sự kiện hạ quái, rung màn hình).
- `quests`, `dialogue`, `flags` (`hasFlag`, `setFlag`), `unlocked` (cổng đã kích hoạt), `inventory`, `menu`, `toast`.
- `controlsLocked` = đang nói chuyện hoặc xem cảnh phim: Toàn đứng yên, không chém, không dùng phép, quái không tấn công. **Chỉ có một cờ khóa này** (đã bỏ `inputLocked` của bản Giai đoạn 4).
- `playTime`: giây chơi (dừng khi menu mở). Đo hồi chiêu ăn đồ và thời gian cây, đá mọc lại.
- `useItem(id)`: **cách duy nhất** để ăn đồ (hồi chiêu 5 giây, trừ Thuốc cỏ). Túi đồ và thanh nhanh đều gọi hàm này.
- `runActions(list)`: chạy việc kèm theo của hội thoại (xem mục 5).

## 4. Các quy tắc ghép đã áp dụng

- **Nút chính**: có `Interactable` gần đó thì tương tác, không thì Chém. Cây và đá (`yieldsToCombat`) nhường cho Chém khi có quái trong `GameConfig.gatherYieldRadius`.
- **Hạ quái**: `session.combat.onKill` cộng bộ đếm `hunted`. Nhiệm vụ dạng `counter` ghi mốc lúc nhận nhiệm vụ, nên quái hạ trước đó không tính.
- **EXP**: quái 10 (nhân hệ số cấp thế giới); câu đố nhỏ 30, câu đố chính của khu (`dry_conduct`, `quarry_circuit`, `swamp_rods`) 80; nhiệm vụ phụ 60 (trường `exp` trong `quests.json`); boss 300 (`CombatConfig.expBoss`, chưa dùng).
- **Phép trong câu đố**: `Gameplay.useSkill('hut' | 'day' | 'goi_set')` kiểm tra đã học trong `SkillBook` và trừ thể lực theo `SkillBook.costOf`. Hút, Đẩy, Gọi sét mở ở cấp 1, 2, 4 (xem menu Kỹ năng).
- **Học công thức**: việc `learn` đặt cờ `learn_<nhóm>`; `Gameplay.isLearned` đọc cờ đó. Nhóm: `ampe` (Rìu, Cuốc, Găng cao su, Dây dẫn đồng, ba loại kiếm), `om` (Súp quả điện, Thuốc cỏ), `fara` (Bánh thịt).
- **Đèn của Bé Tụ**: nhiệm vụ xong thì đặt cờ `lamp_lit`, `LampObject` đọc cờ để phát sáng.
- **Ghi chép của dân cũ** hiện bằng hộp thoại thật (`Gameplay.say` -> `DialogueRunner.say`, người nói `note` trong `dialogues.json`).
- **Đá, quặng, cây**: thời điểm bị chặt, đào lưu theo `session.playTime`.

## 5. Cách thêm nội dung

**Vật phẩm**: thêm vào `itemDefs` (`lib/game/items.dart`); biểu tượng là sprite `item_<tên>` trong atlas (ảnh vào `art_src/items/`, chạy `build_world.py`). Đồ ăn: đặt `healHp`, `healStamina`, `useCooldown`. Vũ khí: thêm sát thương vào `CombatConfig.weaponDamage`. Chạy `check_data.py`.

**Công thức**: thêm một dòng vào `craftRecipes`. `group: null` là biết sẵn; có nhóm thì NPC phải có việc `learn` cho nhóm đó.

**Hội thoại và nhiệm vụ** (không cần sửa code):
- `assets/data/quests.json`: `kind` = `flag` | `item` | `teleporter` | `counter`.
- `assets/data/dialogues.json`: mục `npcs` là danh sách luật chọn nút theo thứ tự (`when`: `quest: {id: ready|active|done}`, `flags: [...]`); mục `nodes` là các câu (`who`, `face`, `text`, `actions`, `choices`).
- Việc kèm theo (`actions`): `flag {id}`, `quest {op: start|finish, id}`, `give {item, n, once?}` (`once` = cờ để chỉ tặng một lần), `take {item, n}`, `learn {group}`, `toast {text}`. Trả nhiệm vụ: đặt `quest finish` **trước** `take`.
- Thêm NPC: thêm vào `npcDefs` (`lib/world/npc.dart`) và ảnh `assets/sprites/<tên>/`, khai báo thư mục trong `pubspec.yaml`, chạy lại `build_world.py` (để giữ chỗ ô và kiểm tra đi tới được).

**Câu đố**: viết class kế thừa `Puzzle` trong `lib/puzzles/`, thêm một dòng vào `puzzle_registry.dart`, thêm `terminals` và `chests` trong `tools/map_extras.py`, chạy `build_world.py`. Mật khẩu rương mật khẩu (3768) nằm ở `puzzle_registry.dart` (`quarry_code`) và 4 ghi chép trong `tools/map_extras.py`.

**Quái**: thêm `MobDef` và bảng xuất hiện, bảng rơi đồ trong `lib/combat/mob_defs.dart`; ảnh `assets/sprites/<folder>/` và khai báo trong `pubspec.yaml`.

**Bàn chế tạo mới**: thêm vào `stations` trong `tools/map_extras.py` (vật thể có sẵn trên map); mọi `prop_campfire` tự là bếp lửa.

## 6. Việc cho Giai đoạn 6 (boss)

- Quái hiện là `Mob` + `MobDef`; chiến đấu duyệt `MobSpawner.alive`. Boss Lôi Ngư nên là component riêng cung cấp cùng giao diện: `alive`, `center`, `position`, `def.hitRadius`, `charged`, `takeDamage()`, `applyCharge()`, `pull()`, `freeze()`, rồi đăng ký vào `spawner.mobs`.
- Hang Lôi Ngư chưa có quái thường (`spawnTable` chưa có khu `cave`).
- Kiếm Lôi Quang cần `jewel` (Ngọc Điện), vật phẩm phần thưởng của boss; hiện không có cách nào kiếm được.
- Cổng chặn đường mở bằng câu đố **chưa làm**: phần thưởng câu đố hiện là rương. Cổng thật nên làm cùng bản đồ chính.
- Găng cao su (cầm trụ điện của boss) đã chế được nhưng chưa có tác dụng.
- Boss cần: máu 4 mức theo cấp thế giới, nhiều pha, trụ điện, phần thưởng `expBoss` (300) và `jewel`.

## 7. Việc cho Giai đoạn 7 (lưu game)

Các trạng thái chưa có `toJson`, cần thêm:

| Nguồn | Cần lưu |
|---|---|
| `GameState` | `hp`, `stamina`, `flags`, `unlocked`, `removedObjects`, `playTime`, `inventory.slots` |
| `PlayerProgress` | `level`, `exp`, `worldLevelDown` |
| `SkillBook` | `unlocked`, `slots`, `uses`, `remnantZones`, `birdKills`, `multiHits` |
| `QuestLog` | `_state`, `counters`, `_counterBase` |
| `Player` | vị trí |

`GameplayState` đã có `toJson/loadJson` (cây, đá đã chặt, câu đố đã giải, rương đã mở, khối đã đẩy, tiến độ nối mạch, thanh nhanh). Nạp xong gọi `Gameplay.applyWorldState()`. Cờ `intro_done`, `village_entered` cũng nằm trong `flags`.

## 8. Hạn chế đã biết

1. **Chưa build thử.** Có thể còn lỗi biên dịch nhỏ (xem `README.md`).
2. Ảnh chiêu của Toàn (chém, hút, Đẩy) lệch phong cách với ảnh đi, đứng; chém chỉ có hướng phải (lật cho trái), chém lên, xuống vẫn vẽ tư thế quay phải.
3. Quái chưa có khung bị đánh (nháy trắng và hất lùi), Toàn chưa có khung bị đánh, ngã. Ảnh `mob_thu_rung_attack_0` có tia sét rất rộng nên chưa dùng.
4. Chưa có hoạt ảnh vung rìu, cuốc (cây và đá chỉ rung).
5. Bay chỉ lơ lửng và né đòn, chưa bay qua nước hoặc hố.
6. Số cân bằng đều tạm; quái ở khu xa làng chưa tăng mạnh theo khu.
7. Các nút kỹ năng quanh nút chính và thanh nhanh ở giữa dưới cần thử trên màn hình thật xem có vướng ngón cái không.
8. Chân dung `toan sad`, `fara sad` chưa có (dùng `normal`).
9. Cảnh vào làng chỉ cho Toàn đi bộ khi đường thẳng tới Lão Vôn không bị chặn.

## 9. Danh sách kiểm tra sau khi build

1. Cảnh mở đầu chạy, nhặt gậy, vào làng thì cảnh vào làng chạy. Nói chuyện với 4 người, quay lại Lão Vôn: nhiệm vụ chính tiến triển.
2. Ampe: nhận nhiệm vụ, nhặt 3 Gỗ và 3 Đá, trả: hiện "Học được công thức mới", bàn thủ công chế được Rìu và Cuốc.
3. Chặt cây bằng Rìu (tốn 8 thể lực, nhận Gỗ), đào đá bằng Cuốc. Đứng cạnh cây khi có sói gần: nút chính là Chém, không phải chặt cây.
4. Bà Ôm: nhận nhiệm vụ được tặng 1 Súp quả điện; ăn từ Túi đồ và từ thanh nhanh đều hồi máu, hồi chiêu 5 giây. Nấu súp ở bếp lửa cạnh bà.
5. Chú Fara: nhận nhiệm vụ rồi hạ 3 quái: nhiệm vụ sẵn sàng trả, học làm Bánh thịt. Quái hạ trước khi nhận không tính.
6. Hạ quái đầu tiên ở Rừng Khô: rơi Tàn dư năng lực, học Hút. Giải câu đố dẫn điện ở trụ điện Rừng Khô: nhận 80 EXP.
7. Mỏ Đá: đào Quặng đồng, rèn Dây dẫn đồng ở lò rèn, đưa Bé Tụ: đèn giữa làng sáng, nhận 60 EXP.
8. Đọc ghi chép của dân cũ: hiện hộp thoại tên "Ghi chép của dân cũ".
9. Đang nói chuyện hoặc xem cảnh phim, quái đứng gần không đánh Toàn.
10. Hết máu thì ngất, hồi sinh ở cổng đá gần nhất, không mất đồ.
