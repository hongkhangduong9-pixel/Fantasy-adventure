# Prompt bàn giao cho agent làm bản cập nhật tiếp theo

Dán nguyên văn phần dưới (từ dòng "Bạn là...") cho agent. Đính kèm toàn bộ dự án này (zip).

---

Bạn là lập trình viên Flutter/Flame và là người sắp xếp tài nguyên đồ họa cho game **Fantasy Adventure** (game 2D pixel, thế giới mở, giải đố, Android; nhân vật chính Toàn, tiếng Việt). Bạn nhận một dự án đã gộp xong Giai đoạn 1 đến 5 (thế giới, hội thoại và nhiệm vụ, chiến đấu và phép, chế tạo và câu đố) nhưng **chưa build thử** vì môi trường gộp không có Flutter. Hãy đọc kỹ phần này trước khi sửa bất cứ thứ gì.

## 1. Đọc theo thứ tự
1. `README.md` (tổng quan, hạn chế đã biết, cách build APK bằng GitHub Actions, cách kiểm tra không cần Flutter).
2. `docs/ARCHITECTURE.md` (bản đồ code, quy tắc ghép, cách thêm nội dung, việc cho Giai đoạn 6 và 7, danh sách kiểm tra sau khi build) và `docs/MERGE_NOTES.md` (đã gộp ba bản thế nào).
3. `docs/ASSETS.md` (danh mục toàn bộ ảnh nguồn: tên, cỡ, chân va chạm, công dụng).
4. `docs/map_preview.png` (ảnh toàn map đã dựng, để nhìn bố cục).
5. `lib/config.dart` (mọi hằng số), rồi `lib/game/*`, `lib/combat/*`, `lib/world/*`.

## 2. Nguyên tắc quan trọng về tài nguyên
- **`art_src/` là ảnh gốc, không đóng vào APK.** `assets/` là thứ đóng vào APK. Ảnh thế giới đi qua `tools/build_world.py` rồi mới thành `assets/atlas/world.png` + `world.json`.
- **Không bao giờ sửa tay** `assets/maps/voltage.json`, `assets/atlas/world.png`, `assets/atlas/world.json`. Chúng do script sinh ra và sẽ bị ghi đè. Muốn đổi map: sửa `tools/make_map.py` (bố cục) hoặc `tools/map_extras.py` (bàn chế tạo, câu đố, rương, ghi chép, chỗ NPC) rồi chạy `python3 tools/build_world.py` (cần pillow, numpy, scipy). Script tự kiểm tra từ điểm xuất phát đi tới được mọi cổng dịch chuyển và vật phẩm; nếu báo lỗi `assert` thì bố cục sai, sửa rồi chạy lại.
- Mỗi ảnh vật thể có một mục trong `art_src/world_catalog.json`: `kind`, `foot` (phần chân va chạm, `[rộng, sâu]` theo ô, hoặc mảng chuỗi `#`/`.` cho hình có lối đi xuyên như cổng vòm), `solid`, `scale`, `note`. **Thêm ảnh mới = chép PNG vào `art_src/world/` với tên `loai_ten_mo_ta.png` (loại: building, tree, plant, rock, ore, prop, wall, ruin, portal, cliff, mine, ground) + thêm mục vào catalog + chạy `tools/gen_assets_doc.py`.** Ảnh đã được script tự xóa mảnh vụn thừa và cắt sát viền, nên không cần xử lý trước.
- Đặt tên: chữ thường, gạch dưới, tiền tố loại. Tên trong catalog = tên sprite trong atlas = trường `"t"` của vật thể trong map. Biểu tượng vật phẩm vào atlas với tên `item_<tên file trong art_src/items>`.
- Tỉ lệ: 1 ô = 16 đơn vị thế giới = 44 pixel atlas (`PPU = 2.75`). Nhân vật cao 2 ô. Giữ đúng tỉ lệ này khi thêm ảnh mới (nhà ~4-5 ô rộng, cây ~3 ô rộng); ảnh lệch cỡ thì dùng `scale` trong catalog chứ không vẽ lại.

## 3. Cách dựng map (`tools/make_map.py`)
- Lưới nền là ký tự: `g` cỏ, `d` cỏ khô, `m` đất lầy, `t` đường đất, `e` đất nâu, `s` cát, `r` đá, `R` đá rêu, `c` đá lát, `M` đá tối (chặn), `f` ván gỗ, `w` nước, `l` nước có sen. Thứ tự ưu tiên lấn viền nằm ở `TERRAIN_ORDER` trong `tools/world_art.py`. Chỗ hai loại nền gặp nhau, `build_world.py` tự dựng ô chuyển tiếp lượn tự nhiên (hiện ~1000 ô, mã ký tự từ U+4E00 trở đi; atlas hiện 2048x2096, đừng để vượt 4096). Đừng tự vẽ viền.
- Vật thể: `place()` (có kiểm tra va chạm, dùng trong `scatter()` để rải ngẫu nhiên kiểu Poisson) và `put()` (đặt cố định, bỏ qua kiểm tra). `(x, y)` là ô trên-trái của phần chân; hình bám đáy-giữa vào chân. Lưới va chạm tự sinh từ chân của catalog, nước và đá tối.
- Cổng dịch chuyển `portal_arch` rộng 3 ô (`#.#`): ô giữa đi xuyên được. Trong `TELEPORTERS`, `(x, y)` là **ô giữa** của chân cổng, người chơi hiện ra tại `(x, y+2)`.
- Hình suy ra từ hình gốc bằng đổi màu khai báo trong `DERIVED` (cây đầm lầy, nhà đổi màu mái: `building_house_green_cottage`, `..._purple_manor`, `..._blue_tudor`...). Muốn thêm màu mới thì thêm một dòng `_shift(...)` hoặc `_roof(...)`, không cần ảnh mới.
- **Mật độ (người dùng từng góp ý "cây và đá hơi dày đặc", "làng hơi nhỏ")**: map hiện 160x112, làng ~47x38 ô. Cây rải theo lùm (nhiễu `fnoise(21, 7)` quyết định chỗ nào là rừng), khoảng cách tối thiểu 3.1 ô trong lùm, 8 ô với cây lẻ; đá lớn cách nhau 7+ ô; hoa theo cụm (`patches`). Khi thêm vùng mới, giữ mức thưa này, chừa đồng trống và dùng `POI` để giữ trống quanh điểm tham quan. Một màn hình nhìn thấy khoảng 24x11 ô, nên một "căn cứ" hay "làng" cần tối thiểu 2 màn hình mới thấy là lớn.
- Để thử một kiểu rải khác: `python3 tools/build_world.py --seed 7`. Xem kết quả trong `docs/map_preview.png`.

## 4. Việc có thể làm trong bản cập nhật (chọn theo yêu cầu người dùng, mỗi lần làm đúng một giai đoạn)
- **Việc đầu tiên, nếu người dùng gửi log build đỏ**: sửa đúng các lỗi biên dịch đó, không làm thêm gì khác. Sau khi build xong, chạy danh sách kiểm tra cuối `docs/ARCHITECTURE.md` rồi sửa lỗi chơi thật.
- **Giai đoạn 6 (boss Lôi Ngư)** và **Giai đoạn 7 (lưu game, màn hình chính, âm thanh, hoàn thiện)**: điểm nối và danh sách trạng thái cần lưu nằm ở `docs/ARCHITECTURE.md` mục 6 và 7. Mỗi lần chỉ làm một giai đoạn.
- **Ảnh**: vẽ lại ảnh chém, hút, Đẩy của Toàn cùng phong cách và độ phân giải với bộ đi, đứng (hiện là bộ cũ, có kính, phóng 1,57 lần); chân dung `toan sad`, `fara sad`; khung bị đánh của Toàn và quái.
- **Giao diện (đang dùng bộ ảnh cũ trong `assets/ui/`)**: bộ mới nằm ở `art_src/ui/` (xem bảng đối chiếu cũ -> mới trong `docs/ASSETS.md`). Chép ảnh cần dùng sang `assets/ui/`, đổi tên gọi trong `lib/ui/`, giữ nguyên hành vi. Ảnh `hud_player_stats` thay cho thanh máu/thể lực tự vẽ, `quick_bar_slots` là thanh dùng nhanh, `dialogue_box_undertale` + `dialogue_portrait_frame` + `panel_speaker_or_prompt` dùng cho hội thoại (đã dùng `dialogue_box`, `dialogue_name_panel`).
- **Vật phẩm**: 25 biểu tượng trong atlas đều đã có định nghĩa trong `lib/game/items.dart`. Vật phẩm mới: thêm định nghĩa vào `items.dart` (một bảng duy nhất), đặt vật phẩm nhặt trong `make_map.py` (hàm `items()` hoặc `put(..., item=...)`) hoặc làm vật rơi, rương, phần thưởng.
- **Hầm và hang**: `mine_entrance_wood` (110,36) và `mine_gate_rails` (107,10) là cửa vào bản đồ phụ sau này. Chân hình có một ô lõm cho người chơi bước vào; chưa có logic chuyển cảnh.
- Mở rộng map: thêm vùng vào `ZONES`, thêm đường vào `ROADS`, thêm điểm vào `TELEPORTERS`. Nhớ sửa nhãn trong `ZONES` nếu đổi vị trí vùng vì bản đồ nhỏ dùng nó.

## 5. Quy tắc làm việc
- Sau mỗi thay đổi map hoặc ảnh: chạy `python3 tools/build_world.py` và **xem lại `docs/map_preview.png`** trước khi báo xong.
- Không có Flutter trong môi trường này thì không tuyên bố "đã build chạy được". Chỉ báo phần đã kiểm tra thật (script Python, JSON hợp lệ) và nói rõ phần chưa chạy thử trên máy.
- Trước khi báo xong, chạy `python3 tools/check_dart.py` và `python3 tools/check_data.py` (0 lỗi). Chúng bắt được thiếu import, gọi thành viên không có thật, sai mã vật phẩm, sai nút hội thoại, nhưng **không thay được `flutter build`**.
- Một mã vật phẩm, một cơ chế cho mỗi việc: ăn đồ chỉ qua `GameState.useItem`, khóa điều khiển chỉ qua `GameState.controlsLocked`, cấu hình chỉ trong `lib/config.dart`, hội thoại và nhiệm vụ chỉ trong JSON. Không làm bản "tạm" song song rồi để người sau gộp.
- Mọi con số điều chỉnh được đặt trong `lib/config.dart`, không rải số rời trong code.
- Chú thích code và tài liệu bằng tiếng Việt, ngắn gọn. Khi đổi cấu trúc thì cập nhật `README.md`.
- Không xóa ảnh trong `art_src/`. Ảnh nào không dùng cứ để đó.
- Hạn chế đã biết: chưa build thử, chưa lưu game, xem danh sách đầy đủ ở `docs/ARCHITECTURE.md` mục 8; `portrait_fara_sad_0` hỏng (xem README); nước chỉ có 2 khung hình dịch nhẹ; ô chuyển tiếp dùng một biến thể duy nhất nên viền hơi lặp ở đường dài.
