# Fantasy Adventure

Game 2D pixel, thế giới mở, giải đố cho Android. Viết bằng Flutter + Flame, GitHub Actions tự build ra APK.

## Lấy APK (không cần Android Studio)

1. Đẩy toàn bộ thư mục này lên nhánh `main` của repo (nhớ thư mục ẩn `.github`). Tải qua web GitHub chỉ được tối đa 100 file mỗi lần, nên tải `assets/` thành các đợt riêng.
2. Vào tab **Actions**, chọn **Build APK**. Workflow tự chạy mỗi lần push, hoặc bấm **Run workflow**.
3. Chạy xong, mở lượt chạy, mục **Artifacts** có `FantasyAdventure-debug`. Tải về, giải nén ra `FantasyAdventure-debug.apk`.
4. Build lỗi thì copy đoạn log đỏ gửi lại, sẽ sửa đúng lỗi đó.

Muốn đăng APK lên **Releases**: **Run workflow**, tick "Đăng APK lên Releases".

## Giai đoạn hiện tại: 5 - đã gộp Giai đoạn 3, 4, 5 (CHƯA BUILD THỬ)

Ba giai đoạn do ba người làm riêng từ cùng bản Giai đoạn 2 nay đã gộp thành một project. Môi trường gộp **không có Flutter/Dart**, nên chưa chạy `flutter build` lần nào. Việc đầu tiên: đẩy lên GitHub, chạy workflow **Build APK**, gửi log đỏ nếu có. Cách đã kiểm tra thay thế: xem mục **Kiểm tra không cần Flutter** bên dưới.

**Giai đoạn 3 - Hội thoại, NPC, nhiệm vụ, cảnh phim**
- Hộp thoại kiểu Undertale (chữ chạy từng ký tự, chân dung, lựa chọn) đọc từ `assets/data/dialogues.json`; 5 NPC trong làng (`lib/world/npc.dart`); nhiệm vụ (`lib/game/quest.dart`, `assets/data/quests.json`); cảnh mở đầu và cảnh vào làng (`lib/game/cutscenes.dart`, có nút Bỏ qua).

**Giai đoạn 4 - Chiến đấu, phép, cấp độ** (`lib/combat/`)
- Quái theo khu (xác sói, xác gấu đá, xác chim), nút chính **Chém/Tương tác**, 6 phép học bằng chiến đấu, 3 nút kỹ năng, cấp 1-10, cấp thế giới 1-4, ngất và hồi sinh, menu **Nhân vật** và **Kỹ năng**.

**Giai đoạn 5 - Thu thập, chế tạo, câu đố**
- Chặt cây bằng Rìu, đào đá và quặng bằng Cuốc; bàn thủ công, lò rèn, bếp lửa với 10 công thức (`lib/crafting/recipes.dart`); thanh nhanh 4 ô; 6 loại câu đố (`lib/puzzles/` và khối đẩy trong `lib/world/puzzle_objects.dart`); rương, ghi chép của dân cũ, khối đẩy.

**Phần ghép mới (không có trong bản nào trước)**
- 4 nhiệm vụ phụ thật bằng hội thoại JSON: *Gỗ và đá cho Ampe* (học chế Rìu, Cuốc, dùng lò rèn), *Quả điện cho bà Ôm* (tặng súp, học nấu súp và làm thuốc cỏ), *Săn xác thú* của Chú Fara (đếm quái từ lúc nhận nhiệm vụ, học làm bánh thịt), *Dây dẫn cho Bé Tụ* (đèn giữa làng sáng lên). Mỗi nhiệm vụ phụ thưởng 60 EXP. Câu đố chính của khu thưởng 80 EXP, câu đố nhỏ 30 EXP.
- Phép trong câu đố (Hút, Đẩy, Gọi sét) dùng chính kỹ năng đã học và trừ thể lực theo bậc thành thạo như khi đánh quái.
- Một cơ chế ăn đồ duy nhất (`GameState.useItem`, hồi chiêu 5 giây, trừ Thuốc cỏ) cho cả Túi đồ và thanh nhanh. Máu, thể lực, EXP, hội thoại, nhiệm vụ của câu đố đều đi qua hệ thống thật, không còn bản tạm.
- Có quái ở gần thì nút chính là **Chém** chứ không phải chặt cây (cả map toàn cây đá chặt được). Khi nói chuyện hoặc xem cảnh phim, quái không tấn công và Toàn bị khóa điều khiển.
- Chỉ còn **một** file cấu hình `lib/config.dart` (`GameConfig`, `CombatConfig`, `CraftConfig`) và **một** bảng vật phẩm `lib/game/items.dart`.

Đường chơi thử: xem cảnh mở đầu, nhặt gậy, vào làng nói chuyện 4 người rồi báo Lão Vôn; nhận nhiệm vụ của Ampe (nhặt 3 Gỗ, 3 Đá), chế Rìu/Cuốc ở bàn thủ công (xe đẩy gần lò rèn ở phía tây nam làng); đánh sói ở Rừng Khô để học Hút, giải trụ điện dẫn điện; đào Quặng đồng ở Mỏ Đá, rèn Dây dẫn đồng cho Bé Tụ.

Chưa có: boss Lôi Ngư và cổng chặn đường mở bằng câu đố (Giai đoạn 6), âm thanh, màn hình chính, lưu game (7). Vì chưa lưu game nên cấp, đồ, nhiệm vụ, cờ cốt truyện và câu đố đã giải mất khi thoát app, cảnh mở đầu chiếu lại mỗi lần vào game.

**Hạn chế đã biết của bản gộp**
- **Ảnh chém, hút, Đẩy của Toàn lệch phong cách với ảnh đi, đứng.** Ảnh đi và đứng là bộ mới (không kính, có ba lô), ảnh chiêu là bộ cũ (có kính, màu tóc khác). Đã phóng bộ cũ lên cùng cỡ (`tools/scale_toan_combat.py`) nhưng cần vẽ lại cho cùng phong cách (xem `docs/ASSETS.md`).
- Chân dung `toan sad` và `fara sad` chưa có (dùng tạm `normal`).
- Tiếng bíp hội thoại dùng âm click của hệ thống, chưa chắc nghe được trên mọi máy.
- Ảnh chém chỉ có hướng phải (lật cho trái); quái, Toàn chưa có khung bị đánh; Bay chưa bay qua nước (chờ cổng chặn đường ở Giai đoạn 6). Chi tiết: `docs/ARCHITECTURE.md`.
- Số cân bằng (máu quái, sát thương, EXP, hồi chiêu) đều tạm, chỉnh trong `lib/config.dart`.

## Kiểm tra không cần Flutter

Chạy từ thư mục gốc (chỉ cần Python):

- `python3 tools/check_dart.py`: cân ngoặc, import tồn tại, dùng tên chưa import, gọi thành viên không có thật của `GameState`, `Player`, `Inventory`, `QuestLog`, `SkillBook`, các lớp cấu hình. **Không thay được `flutter build`**: không bắt lỗi kiểu dữ liệu, sai tham số, thiếu `await`.
- `python3 tools/check_data.py`: nút hội thoại và luật NPC, nhiệm vụ, mã vật phẩm, nhóm công thức, rương trong map, ảnh gọi tên trong code có thật và nằm trong thư mục khai báo ở `pubspec.yaml`.
- `python3 tools/build_world.py`: dựng lại map và atlas, tự kiểm tra đi tới được mọi cổng, vật phẩm, ô trước NPC và trụ câu đố.

## Cấu trúc

- `lib/config.dart`: **mọi** con số tạm (`GameConfig` thế giới, camera, hội thoại; `CombatConfig` chiến đấu, cấp độ, kỹ năng; `CraftConfig` thu thập, chế tạo, câu đố).
- `lib/art/`: bảng màu, nạp ảnh PNG, bộ ảnh nhân vật.
- `lib/world/`: dữ liệu map, atlas, nền theo chunk, vật thể (nhà, cột dịch chuyển, vật phẩm), `npc.dart` (vị trí 5 NPC nằm ở đây), `gather_objects.dart` (cây, đá, bàn chế tạo, đèn), `puzzle_objects.dart` (trụ câu đố, rương, ghi chép, khối đẩy), `object_factory.dart` (chọn loại vật thể), `map_extras.dart` (đọc khóa `extras` trong map).
- `lib/game/`: game, Toàn, `game_state.dart` (trạng thái dùng chung), túi đồ, `items.dart`, hội thoại, nhiệm vụ, cảnh phim, `gameplay.dart` (cửa vào cho thu thập, chế tạo, câu đố).
- `lib/combat/`: quái, bộ sinh quái, hệ thống chiến đấu, phép, cấp độ, hiệu ứng.
- `lib/crafting/recipes.dart`: bảng công thức. `lib/puzzles/`: mỗi loại câu đố một class kế thừa `Puzzle` (`puzzle_registry.dart` là danh sách).
- `lib/ui/`: giao diện nằm đè lên game (joystick, nút, thanh máu, thanh nhanh, mọi menu và bảng).
- `assets/maps/voltage.json` và `assets/atlas/`: **do `tools/build_world.py` sinh ra, không sửa tay.**
- `assets/data/`: `dialogues.json` (hội thoại, luật chọn thoại theo tiến độ), `quests.json` (nhiệm vụ).
- `assets/sprites/<tên>/`: ảnh rời `nhanvat_hanhdong_huong_sokhung.png`, đã xóa nền. `assets/ui/`: nút, joystick, biểu tượng.
- `art_src/`: ảnh gốc (`world/`, `items/`, `ui/`, `toan/` khung Toàn mới, `toan_combat_old/` khung chiêu cũ chưa phóng, `npc/`) và `world_catalog.json`. Không đóng vào APK.
- `docs/`: `ARCHITECTURE.md` (bản đồ code, điểm nối, cách thêm vật phẩm, công thức, câu đố, nhiệm vụ, quái), `MERGE_NOTES.md` (đã gộp thế nào), `ASSETS.md` (danh mục ảnh), `NEXT_AGENT_PROMPT.md` (hướng dẫn cho người làm tiếp), `map_preview.png`.

## Công cụ trong `tools/` (Python với pillow, numpy, scipy)

- `build_world.py`: một lệnh dựng lại map + atlas + ảnh xem trước. `make_map.py`: thiết kế bố cục map. `map_extras.py`: đặt bàn chế tạo, trụ câu đố, rương, ghi chép, giữ chỗ NPC, bếp Bà Ôm. `world_art.py`: thư viện xử lý ảnh.
- `process_art.py`: xóa nền ảnh sprite thô. `make_toan_sprites.py`: dựng ảnh Toàn mới từ `art_src/toan/frames/`. `scale_toan_combat.py`: phóng khung chiêu cũ cho khớp cỡ. `align_npc_frames.py`: căn khung đứng yên của NPC. `gen_assets_doc.py`: sinh lại `docs/ASSETS.md`.
- `check_dart.py`, `check_data.py`: xem mục **Kiểm tra không cần Flutter**.
- `make_idle.py`: **đã lỗi thời** (bộ ảnh Toàn mới có sẵn dáng đứng yên), chạy sẽ ghi đè nên phải thêm `--force`.

## Ghi chú về ảnh

- `portrait_fara_sad_0.png` bị hỏng ở bản gốc (rộng 34px), đã bỏ khỏi `assets/`. Cần xuất lại.
- Ảnh Toàn đi và đứng yên 4 hướng lấy từ `sprites_clean.zip`; khung đi sang phải không còn cầm kiếm. `skipFrames` trong `config.dart` bỏ qua khung 3 phòng khi còn sót file cũ.
- `boss_loingu_die_1` vốn là hình mờ dần nên sau khi xóa nền còn lại các mảng rời. Mắt boss có hào quang, sau khi xóa nền còn một vòng tối quanh mắt. Xử lý khi làm boss.
