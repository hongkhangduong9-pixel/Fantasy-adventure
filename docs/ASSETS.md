# Danh mục ảnh nguồn (`art_src/`)

File này do `tools/gen_assets_doc.py` sinh ra, đừng sửa tay. Sửa `art_src/world_catalog.json` rồi chạy lại.

Cỡ tính theo ô (1 ô = 16 đơn vị = 44 pixel atlas). `Chân` là phần va chạm ở đáy hình (rộng x sâu, `#` = ô chặn).

## world/ — building

| Tên | Cỡ (ô) | Chân | Chặn | Ghi chú |
|---|---|---|---|---|
| `building_house_blue_cottage` | 4.2 x 4.7 | 4x2 | có | Nhà đá mái xanh, 1 tầng |
| `building_house_blue_manor` | 4.3 x 4.7 | 4x2 | có | Nhà gỗ mái xanh 2 tầng, có hàng rào nhỏ |
| `building_house_red_tudor` | 4.8 x 5.1 | 5x2 | có | Nhà mái đỏ có ban công |
| `building_windmill` | 3.4 x 5.5 | 2x2 | có | Cối xay gió |
| `building_market_stall` | 3.4 x 3.5 | 3x1 | có | Sạp chợ mái sọc đỏ trắng |
| `building_tower_blue_spire` | 1.9 x 5.5 | 2x1 | có | Tháp đá nóc nhọn xanh, có cờ |
| `building_watchtower_wood` | 1.9 x 5.2 | 2x1 | có | Tháp canh gỗ có cờ xanh |
| `building_forge_furnace` | 3.0 x 3.4 | 3x1 | có | Lò rèn đá |

## world/ — prop

| Tên | Cỡ (ô) | Chân | Chặn | Ghi chú |
|---|---|---|---|---|
| `prop_anvil_stump` | 0.9 x 1.0 | 1x1 | có | Đe đặt trên gốc cây (đồ của thợ rèn) |
| `prop_barrel_small` | 0.8 x 1.1 | 1x1 | có | Thùng gỗ nhỏ |
| `prop_tree_stump` | 1.2 x 1.2 | 1x1 | có | Gốc cây đã chặt |
| `prop_fence_wood_h` | 2.0 x 1.1 | 2x1 | có | Hàng rào gỗ nằm ngang (thu về 2 ô rộng) |
| `prop_fence_wood_v` | 1.0 x 1.0 | 1x1 | có | Đoạn hàng rào nhìn thẳng, dùng cho hàng dọc (thu về 1 ô rộng) |
| `prop_barrel` | 1.1 x 1.5 | 1x1 | có | Thùng phuy gỗ |
| `prop_crate` | 1.1 x 1.2 | 1x1 | có | Thùng hàng gỗ |
| `prop_sack` | 0.9 x 1.1 | 1x1 | không | Bao tải |
| `prop_cart_side` | 2.3 x 1.8 | 2x1 | có | Xe đẩy nhìn ngang |
| `prop_well_stone` | 2.9 x 3.4 | 2x1 | có | Giếng đá mái gỗ |
| `prop_signpost` | 2.0 x 3.4 | 1x1 | có | Cột biển chỉ đường |
| `prop_lamp_post` | 1.5 x 3.3 | 1x1 | có | Cột đèn lồng |
| `prop_banner_pole` | 1.4 x 3.2 | 1x1 | có | Cột cờ xanh |
| `prop_wood_barricade` | 3.0 x 2.0 | 3x1 | có | Hàng rào gỗ dày / cổng chặn (thu về 3 ô rộng) |
| `prop_crystal_lantern` | 1.8 x 3.3 | 1x1 | có | Đèn đá tinh thể xanh |
| `prop_crystal_fountain` | 2.5 x 3.3 | 2x1 | có | Đài phun nước tinh thể xanh |
| `prop_campfire` | 1.6 x 1.8 | 1x1 | có | Lửa trại trong vòng đá (thu 70%) |
| `prop_barrel_tall` | 1.2 x 1.7 | 1x1 | có | Thùng gỗ cao |
| `prop_cart_front` | 2.6 x 2.1 | 2x1 | có | Xe đẩy nhìn chéo |

## world/ — ruin

| Tên | Cỡ (ô) | Chân | Chặn | Ghi chú |
|---|---|---|---|---|
| `ruin_arch` | 4.2 x 3.8 | #..# | có | Cổng vòm đá đổ nát phủ rêu |
| `ruin_rune_obelisk` | 1.6 x 3.3 | 2x1 | có | Bia đá khắc chữ rune phát sáng xanh |
| `ruin_stairs_mossy` | 4.3 x 3.2 | 4x2 | có | Bậc đá đổ nát phủ rêu |

## world/ — portal

| Tên | Cỡ (ô) | Chân | Chặn | Ghi chú |
|---|---|---|---|---|
| `portal_arch` | 3.5 x 3.8 | #.# | có | Cổng đá có tinh thể xanh = điểm dịch chuyển (bản tắt được tạo tự động từ ảnh này) |

## world/ — tree

| Tên | Cỡ (ô) | Chân | Chặn | Ghi chú |
|---|---|---|---|---|
| `tree_oak_green` | 3.3 x 3.8 | 1x1 | có | Cây sồi xanh lớn |
| `tree_cherry_pink` | 3.2 x 3.7 | 1x1 | có | Cây anh đào hồng |
| `tree_autumn_orange` | 3.1 x 3.7 | 1x1 | có | Cây lá cam mùa thu (Rừng Khô) |
| `tree_pine_large` | 2.5 x 3.8 | 1x1 | có | Thông lớn |
| `tree_pine_small` | 1.8 x 3.2 | 1x1 | có | Thông nhỏ |
| `tree_dead_bare` | 2.4 x 3.3 | 1x1 | có | Cây khô trụi lá |
| `tree_bushy_round` | 2.2 x 2.6 | 1x1 | có | Cây tròn thấp tán dày |

## world/ — plant

| Tên | Cỡ (ô) | Chân | Chặn | Ghi chú |
|---|---|---|---|---|
| `plant_bamboo_cluster` | 2.5 x 3.2 | 2x1 | có | Bụi tre |
| `plant_flower_bush_white` | 1.8 x 2.2 | 1x1 | không | Bụi hoa trắng |
| `plant_flower_pink` | 1.4 x 1.8 | 1x1 | không | Hoa hồng |
| `plant_flower_white_small` | 0.8 x 1.1 | 1x1 | không | Hoa trắng nhỏ |
| `plant_flower_blue_yellow` | 0.8 x 1.0 | 1x1 | không | Hoa xanh vàng nhỏ |
| `plant_sapling` | 1.2 x 1.3 | 1x1 | không | Cây non |
| `plant_flower_purple` | 0.9 x 1.0 | 1x1 | không | Hoa tím |
| `plant_bush_small` | 1.1 x 1.1 | 1x1 | không | Bụi cây nhỏ |
| `plant_vine_shrub` | 1.2 x 1.3 | 1x1 | không | Bụi dây leo |
| `plant_tall_grass` | 2.4 x 1.7 | 1x1 | không | Cỏ cao |
| `plant_grass_clump` | 1.3 x 0.9 | 1x1 | không | Cụm cỏ |

## world/ — rock

| Tên | Cỡ (ô) | Chân | Chặn | Ghi chú |
|---|---|---|---|---|
| `rock_grey_big` | 2.8 x 2.1 | 2x1 | có | Tảng đá xám lớn |
| `rock_grey_medium` | 2.2 x 1.9 | 2x1 | có | Tảng đá xám vừa |
| `rock_mossy_crystal_small` | 2.2 x 2.0 | 2x1 | có | Đá rêu có vài tinh thể xanh |
| `rock_pebbles_tiny` | 0.9 x 1.2 | 1x1 | không | Vài viên sỏi |
| `rock_mossy_big` | 2.3 x 2.1 | 2x1 | có | Đá lớn phủ rêu |
| `rock_pebble_a` | 0.8 x 0.7 | 1x1 | không | Sỏi nhỏ A |
| `rock_pebble_b` | 0.7 x 0.6 | 1x1 | không | Sỏi nhỏ B |
| `rock_pebble_c` | 0.7 x 0.5 | 1x1 | không | Sỏi nhỏ C |
| `rock_flat` | 1.7 x 1.1 | 1x1 | không | Đá bẹt |
| `rock_crystal_boulder` | 3.2 x 3.0 | 3x2 | có | Tảng đá lớn có tinh thể xanh, cỏ quanh chân |

## world/ — ore

| Tên | Cỡ (ô) | Chân | Chặn | Ghi chú |
|---|---|---|---|---|
| `ore_crystal_blue` | 2.1 x 2.0 | 2x1 | có | Mỏ tinh thể xanh (nguồn Ngọc điện / Tản dụ năng lực) |
| `ore_copper_glow` | 2.0 x 1.8 | 2x1 | có | Mỏ quặng đồng phát sáng cam (nguồn Quặng đồng) |
| `ore_crystal_purple` | 1.7 x 1.5 | 2x1 | có | Mỏ tinh thể tím |

## world/ — wall

| Tên | Cỡ (ô) | Chân | Chặn | Ghi chú |
|---|---|---|---|---|
| `wall_stone_low` | 2.0 x 1.0 | 2x1 | có | Tường đá thấp (thu về 2 ô rộng) |
| `wall_stone_block` | 3.3 x 3.0 | 3x2 | có | Khối tường đá |
| `wall_stone_mossy` | 2.9 x 2.8 | 3x2 | có | Khối tường đá phủ rêu |
| `wall_stone_pillar` | 1.7 x 2.9 | 2x1 | có | Trụ đá |

## world/ — ground

| Tên | Cỡ (ô) | Chân | Chặn | Ghi chú |
|---|---|---|---|---|
| `ground_grass` | ô nền 1x1 | - | - | Nền cỏ |
| `ground_dirt_light` | ô nền 1x1 | - | - | Nền đất sáng (đường mòn) |
| `ground_cobble_light` | ô nền 1x1 | - | - | Nền đá lát sáng (sân làng) |
| `ground_cobble_dark` | ô nền 1x1 | - | - | Nền đá lát tối |
| `ground_sand_light` | ô nền 1x1 | - | - | Nền cát sáng |
| `ground_grass_flowers` | ô nền 1x1 | - | - | Nền cỏ có hoa |
| `ground_dirt_brown` | ô nền 1x1 | - | - | Nền đất nâu có cỏ dại |
| `ground_stone_grey` | ô nền 1x1 | - | - | Nền đá xám |
| `ground_stone_mossy` | ô nền 1x1 | - | - | Nền đá phủ rêu |
| `ground_water_shallow` | ô nền 1x1 | - | - | Nước nông (xanh lơ sáng) |
| `ground_water_deep` | ô nền 1x1 | - | - | Nước sâu (xanh đậm) |
| `ground_water_lily` | ô nền 1x1 | - | - | Nước có sen và lá súng |
| `ground_shore_water_sand` | ô nền 1x1 | - | - | Bờ biển: nước trên, cát dưới (tham khảo, chưa dùng) |
| `ground_sand_wavy` | ô nền 1x1 | - | - | Cát gợn sóng |
| `ground_wood_planks` | ô nền 1x1 | - | - | Ván gỗ (cầu, bến tàu) |

## world/ — cliff

| Tên | Cỡ (ô) | Chân | Chặn | Ghi chú |
|---|---|---|---|---|
| `cliff_grass_stone` | 3.0 x 3.4 | 3x2 | có | Khối vách đá phủ cỏ phía trên |
| `cliff_grass_stone_narrow` | 2.3 x 3.0 | 2x2 | có | Vách đá phủ cỏ, bản hẹp |
| `cliff_grass_dirt` | 3.3 x 3.1 | 3x2 | có | Vách đất phủ cỏ |

## world/ — mine

| Tên | Cỡ (ô) | Chân | Chặn | Ghi chú |
|---|---|---|---|---|
| `mine_entrance_wood` | 4.2 x 3.4 | ####/#..# | có | Cửa hầm mỏ khung gỗ, có đèn |
| `mine_tunnel_rails` | 3.5 x 3.2 | ###/#.# | có | Cửa hang đá có đường ray |
| `mine_gate_rails` | 3.3 x 3.5 | ###/#.# | có | Cổng đá có đường ray và bậc thang |

## Hình suy ra bằng đổi màu (khai báo trong tools/make_map.py, mục DERIVED)

| Tên | Từ hình gốc | Cách đổi |
|---|---|---|
| `tree_oak_swamp` | `tree_oak_green` | nhuộm cả hình |
| `tree_pine_swamp` | `tree_pine_large` | nhuộm cả hình |
| `tree_bushy_swamp` | `tree_bushy_round` | nhuộm cả hình |
| `building_house_green_cottage` | `building_house_blue_cottage` | chỉ đổi màu mái/phần xanh |
| `building_house_orange_cottage` | `building_house_blue_cottage` | chỉ đổi màu mái/phần xanh |
| `building_house_purple_cottage` | `building_house_blue_cottage` | chỉ đổi màu mái/phần xanh |
| `building_house_green_manor` | `building_house_blue_manor` | chỉ đổi màu mái/phần xanh |
| `building_house_purple_manor` | `building_house_blue_manor` | chỉ đổi màu mái/phần xanh |
| `building_house_blue_tudor` | `building_house_red_tudor` | chỉ đổi màu mái/phần xanh |
| `building_house_purple_tudor` | `building_house_red_tudor` | chỉ đổi màu mái/phần xanh |
| `building_house_gold_tudor` | `building_house_red_tudor` | chỉ đổi màu mái/phần xanh |

## items/ (25 biểu tượng vật phẩm, vào atlas với tên `item_<tên file>`)

| File | Là gì | id trong code |
|---|---|---|
| `banh_thit` | Bánh thịt | `item_banh_thit` |
| `chia_khoa` | Chìa khóa | `item_chia_khoa` |
| `co_thuoc` | Cỏ thuốc (id `herb`) | `item_co_thuoc` |
| `cuoc` | Cuốc | `item_cuoc` |
| `da` | Đá | `item_da` |
| `da_thu` | Da thú | `item_da_thu` |
| `day_dan_dong` | Dây dẫn đồng | `item_day_dan_dong` |
| `gang_cao_su` | Găng cao su | `item_gang_cao_su` |
| `gay_go` | Gậy gỗ (id `stick`) | `item_gay_go` |
| `go` | Khúc gỗ | `item_go` |
| `kiem_dan_dien` | Kiếm dẫn điện | `item_kiem_dan_dien` |
| `kiem_dong` | Kiếm đồng | `item_kiem_dong` |
| `kiem_loi_quang` | Kiếm lôi quang | `item_kiem_loi_quang` |
| `ngoc_dien` | Ngọc điện | `item_ngoc_dien` |
| `nhua_cay` | Nhựa cây | `item_nhua_cay` |
| `pin_da` | Pin đá | `item_pin_da` |
| `qua_dien` | Quả điện (id `fruit`) | `item_qua_dien` |
| `quang_dong` | Quặng đồng | `item_quang_dong` |
| `riu` | Rìu | `item_riu` |
| `sup_qua_dien` | Súp quả điện | `item_sup_qua_dien` |
| `tan_du_nang_luc` | Tàn dư năng lực (tinh thể) | `item_tan_du_nang_luc` |
| `thanh_go` | Thanh gỗ | `item_thanh_go` |
| `thanh_kim_loai` | Thanh kim loại | `item_thanh_kim_loai` |
| `thit` | Thịt | `item_thit` |
| `thuoc_co` | Thuốc cỏ (bình thuốc xanh) | `item_thuoc_co` |

## ui/ (21 ảnh giao diện kiểu mới, CHƯA dùng trong code)

Giao diện hiện tại vẫn dùng `assets/ui/` cũ. Bộ mới đang nằm ở `art_src/ui/`; khi làm lại giao diện hãy chép ảnh cần dùng
sang `assets/ui/` (hoặc thư mục mới khai báo trong `pubspec.yaml`) và đổi tên gọi trong `lib/ui/`.

| Ảnh mới | Thay cho ảnh cũ / công dụng |
|---|---|
| `boss_health_bar` | thanh máu boss |
| `btn_action_attack_interact` | nút hành động (tấn công / tương tác); thay `btn_interact`, `btn_slash` |
| `btn_skill_attract` | kỹ năng Hút |
| `btn_skill_lightning` | kỹ năng Sét |
| `btn_skill_push` | kỹ năng Đẩy |
| `dialogue_box_undertale` | khung hội thoại có ô chân dung (Giai đoạn 3) |
| `dialogue_portrait_frame` | khung chân dung |
| `hud_player_stats` | khung HUD máu + thể lực; thay `icon_heart`, `icon_stamina` |
| `joystick_base` | cần điều khiển (cùng tên với bản cũ, kích thước khác) |
| `joystick_knob` | núm cần điều khiển |
| `menu_btn_character` | thay `btn_character` |
| `menu_btn_inventory` | thay `btn_inventory` |
| `menu_btn_map` | thay `btn_map` |
| `menu_btn_npc_status` | mới: trạng thái NPC |
| `menu_btn_quest` | thay `btn_quest` |
| `menu_btn_settings` | thay `btn_settings` |
| `menu_btn_skills` | thay `btn_skills` |
| `panel_speaker_or_prompt` | ô tên người nói / gợi ý |
| `quick_bar_slots` | thanh 3 ô dùng nhanh |
| `slot_inventory_normal` | thay `slot_frame` |
| `slot_inventory_selected` | thay `slot_selected` |
