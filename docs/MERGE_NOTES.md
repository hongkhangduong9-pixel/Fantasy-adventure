# Ghi chú gộp Giai đoạn 3, 4, 5

Ba bản `FantasyAdventure_phase3`, `phase4_v1`, `phase5_full` đều rẽ nhánh từ `phase2_v3`, nên cùng sửa nhiều file chung. Nền của bản gộp là Giai đoạn 3 (có ảnh Toàn, NPC và dữ liệu hội thoại mới), rồi xếp Giai đoạn 4 và 5 lên. `env.zip` và `update.zip` chỉ là ảnh gốc trùng 100% với `art_src/` đã có (kiểm tra từng byte), không có gì mới. `sprites_clean.zip` đã nằm trong bản Giai đoạn 3.

## Xung đột đã xử lý

| Vấn đề | Cách xử lý |
|---|---|
| Ba file cấu hình (`config.dart`, `combat_config.dart`, `p5_config.dart`) | Gộp vào `lib/config.dart` (`GameConfig`, `CombatConfig`, `CraftConfig`) theo yêu cầu "một file cấu hình" của prompt gốc. Bỏ các hằng riêng của Giai đoạn 5 trùng với chiến đấu (thể lực phép, `foodCooldown`, `weaponDamage`) và các công tắc thử nghiệm (`devUnlockAll*`). `GameConfig.maxHp/maxStamina` bỏ vì tối đa nay tăng theo cấp |
| Hai bảng vật phẩm, **mã khác nhau** (`soup` / `fruit_soup`, `meat_cake` / `meat_bun`, `sword_copper` / `copper_sword`, `sword_conductive` / `conduct_sword`, `sword_loi_quang` / `lightning_sword`) | Một bảng `lib/game/items.dart`, dùng mã của Giai đoạn 5 (đã gắn vào công thức, rương, map). Sửa 3 chỗ trong `config.dart` và `combat_system.dart` |
| Hai cơ chế ăn đồ (`GameState.useItem` của G4, `Phase5.useItem` + hồi chiêu riêng của G5) | Giữ `GameState.useItem`. Túi đồ và thanh nhanh đều gọi nó. `ItemDef` có `healHp`, `healStamina`, `useCooldown` thay cho bảng `p5Effects` |
| Hai hệ thống thể lực và hồi máu (`Player.spendStamina/addStamina` của G5, `trySpend/rest` của G4) | Dùng `Player.trySpend` và `Player.rest` của G4; bỏ `spendStamina/addStamina` |
| Hai hộp thoại, hai hệ thống nhiệm vụ (`P5DialogPanel` + `P5Quests` tạm của G5, hệ thống thật của G3) | Bỏ bản tạm. 4 nhiệm vụ phụ của G5 chuyển thành dữ liệu trong `quests.json` và `dialogues.json`; giữ nguyên điều kiện và phần thưởng. Ghi chép của dân cũ dùng `DialogueRunner.say` |
| Hai cờ khóa điều khiển (`inputLocked` của G4, `controlsLocked` của G3) | Giữ `controlsLocked`; sửa `Player`, `CombatSystem`, `FantasyGame` |
| NPC tạm của G5 (`StubNpcObject` + mục `npcs` trong map) và NPC thật của G3 chồng nhau | Bỏ NPC tạm. `tools/map_extras.py` đọc ô NPC từ `lib/world/npc.dart` để giữ chỗ, kiểm tra đi tới được, và đặt bếp lửa Bà Ôm cạnh bà. Map được dựng lại bằng `build_world.py` |
| Trạng thái trùng (`P5State.learned/flags/quest/counters/foodReadyAt/clock`) | Dùng `GameState.flags` (học công thức = cờ `learn_<nhóm>`), `QuestLog`, `GameState.playTime`. `GameplayState` còn lại: cây, đá, câu đố, rương, khối đẩy, tiến độ nối mạch, thanh nhanh |
| `Player`: G3 thêm đi theo kịch bản, G4 viết lại toàn bộ | Lấy bản G4, cấy `walkTo`, `cancelWalk`, `faceToward` của G3 |
| `fantasy_game.dart`: ba nhánh đều sửa `onLoad`, `update`, `interact`, camera | Gộp tay: camera mượt của G3 cộng rung màn hình của G4; thứ tự thêm `GameMap` của G5 |
| `hud.dart`: nút trên cùng, nút hành động, thanh nhanh, bảng menu | Sáu nút trên cùng theo spec mục 3; nút chính Chém/Tương tác của G4; thanh nhanh của G5; bảng theo dõi nhiệm vụ dời xuống `top: 84` vì thanh trạng thái của G4 cao hơn |
| Cây, đá chặt được phủ khắp map, chiếm nút Tương tác nên không chém được quái trong rừng | `Interactable.yieldsToCombat`; có quái trong `gatherYieldRadius` thì nút chính là Chém |
| Quái tấn công khi Toàn đang nói chuyện hoặc xem cảnh phim (không điều khiển được) | `Mob`: không nhắm Toàn khi `controlsLocked` |
| Ảnh chém, hút, Đẩy ở độ phân giải cũ (cao ~258 px), ảnh đi, đứng ở bộ mới (~405 px), game vẽ một tỉ lệ chung | Phóng 1,57 lần bằng `tools/scale_toan_combat.py` (ảnh gốc ở `art_src/toan_combat_old/`). **Phong cách vẫn lệch** (kính, màu tóc), cần vẽ lại |
| Phép trong câu đố dùng bản kiểm tra giả (`devUnlockAllSkills`) và thể lực riêng | `Gameplay.useSkill` dùng `SkillBook.isUnlocked` và `SkillBook.costOf` |
| EXP của câu đố, nhiệm vụ phụ chưa có chỗ cộng | `Gameplay.markSolved` cộng 30 hoặc 80; `QuestDef.exp` cộng khi trả nhiệm vụ |
| Nhiệm vụ đếm quái tính cả quái hạ trước khi nhận nhiệm vụ | `QuestLog` ghi mốc bộ đếm lúc `start` |

## Đổi tên, di chuyển

`lib/phase5/` bỏ hẳn, mã chuyển theo chức năng:

| Cũ | Mới |
|---|---|
| `Phase5` / `P5State` / `P5Data` | `Gameplay` / `GameplayState` / `MapExtras` |
| `phase5/p5_state.dart` | `lib/game/gameplay.dart` |
| `phase5/p5_data.dart` | `lib/world/map_extras.dart` |
| `phase5/p5_world.dart` | `lib/world/gather_objects.dart`, `puzzle_objects.dart`, `object_factory.dart` |
| `phase5/p5_recipes.dart` (`P5Recipe`, `p5Recipes`) | `lib/crafting/recipes.dart` (`Recipe`, `craftRecipes`) |
| `phase5/puzzles/*` (`p5Puzzles`) | `lib/puzzles/*` (`puzzleRegistry`) |
| `phase5/ui/*` | `lib/ui/` (`craft_panel`, `quick_bar`, `item_actions`, `ui_kit`, `play_panels`) |
| `P5Material` | `ItemMaterial` (trong `items.dart`) |
| khóa `p5` trong `voltage.json`, `tools/phase5_map.py` | khóa `extras`, `tools/map_extras.py` |

Đã xóa: `p5_quests.dart`, `dialog_panel.dart`, `Phase5Controller`, `GameMenu.p5dialog`, `P5Inv` (thành `Inventory.canFit` và `Inventory.remove`), `docs/HOOKS.md`, `docs/PHASE4_HOOKS.md` (nội dung gộp vào `ARCHITECTURE.md`).

## Cách đã kiểm tra

- `tools/build_world.py` chạy nguyên bản tái tạo **y hệt từng byte** `voltage.json` và atlas của Giai đoạn 5, nên môi trường dựng map đáng tin; sau khi bỏ NPC tạm thì atlas không đổi, map đổi đúng phần NPC và bếp lửa. Mọi cổng, vật phẩm, ô phía nam của từng NPC và trụ câu đố đều đi tới được.
- `tools/check_dart.py` và `tools/check_data.py` (xem `README.md`) báo 0 lỗi. Hai script này đã được hiệu chỉnh trên cả bốn bản gốc (cho 0 lỗi) và thử bằng lỗi cố ý (bắt được).
- **Chưa** chạy `flutter build` hay chạy game.
