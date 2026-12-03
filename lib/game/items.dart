/// Định nghĩa vật phẩm của cả game (spec mục 6.1): đồ nhặt tay, nguyên liệu, dụng cụ, vũ khí, đồ ăn.
/// Chỉ có MỘT bảng [itemDefs]; mã vật phẩm ở đây là mã dùng khắp nơi (công thức, quái rơi, rương, nhiệm vụ).
class ItemDef {
  const ItemDef({
    required this.id,
    required this.name,
    required this.desc,
    required this.icon,
    this.healHp = 0,
    this.healStamina = 0,
    this.useCooldown = 5,
  });

  final String id;
  final String name;
  final String desc;

  /// Tên hình trong atlas thế giới.
  final String icon;

  /// Đồ ăn, thuốc dùng được: hồi từng này máu và thể lực khi dùng (cả hai 0 = không dùng được).
  final double healHp;
  final double healStamina;

  /// Hồi chiêu ăn đồ (giây); 0 là không có (spec 6.1: ăn đồ hồi chiêu 5 giây, Thuốc cỏ thì không).
  final double useCooldown;

  bool get usable => healHp > 0 || healStamina > 0;
}

const Map<String, ItemDef> itemDefs = {
  // ---- nhặt tay đầu game
  'stick': ItemDef(
    id: 'stick',
    name: 'Gậy gỗ',
    desc: 'Vũ khí đầu tiên của Toàn. Gây 10 sát thương.',
    icon: 'item_gay_go',
  ),
  'herb': ItemDef(
    id: 'herb',
    name: 'Cỏ thuốc',
    desc: 'Dùng để làm thuốc cỏ và bánh thịt.',
    icon: 'item_co_thuoc',
  ),
  'fruit': ItemDef(
    id: 'fruit',
    name: 'Quả điện',
    desc: 'Quả mang điện nhẹ. Nấu súp quả điện để hồi 30 máu.',
    icon: 'item_qua_dien',
  ),

  // ---- nguyên liệu thu thập
  'wood': ItemDef(id: 'wood', name: 'Gỗ', desc: 'Chặt từ cây bằng Rìu, hoặc nhặt cành gỗ trên đường. Cách điện.', icon: 'item_go'),
  'stone': ItemDef(id: 'stone', name: 'Đá', desc: 'Đào bằng Cuốc, hoặc nhặt trên đường. Cách điện.', icon: 'item_da'),
  'copper_ore': ItemDef(
    id: 'copper_ore',
    name: 'Quặng đồng',
    desc: 'Đào ở Mỏ Đá bằng Cuốc. Kim loại dẫn điện, đem rèn thành dây dẫn.',
    icon: 'item_quang_dong',
  ),
  'sap': ItemDef(id: 'sap', name: 'Nhựa cây', desc: 'Nhựa dẻo, cách điện. Dùng làm găng cao su.', icon: 'item_nhua_cay'),

  // ---- vật rơi từ quái
  'meat': ItemDef(
    id: 'meat',
    name: 'Thịt',
    desc: 'Thịt của xác thú. Làm bánh thịt cùng Cỏ thuốc.',
    icon: 'item_thit',
  ),
  'hide': ItemDef(
    id: 'hide',
    name: 'Da thú',
    desc: 'Da dày, cách điện tốt. Dùng để chế Găng cao su.',
    icon: 'item_da_thu',
  ),
  'remnant': ItemDef(
    id: 'remnant',
    name: 'Tàn dư năng lực',
    desc: 'Mảnh năng lượng còn sót lại trong xác thú bị Lôi Ngư điều khiển. Giúp Toàn học phép và chế kiếm dẫn điện.',
    icon: 'item_tan_du_nang_luc',
  ),

  // ---- vật liệu cho câu đố
  'metal_rod': ItemDef(id: 'metal_rod', name: 'Thanh kim loại', desc: 'Thanh kim loại dẫn điện. Dùng trong các câu đố.', icon: 'item_thanh_kim_loai'),
  'wood_rod': ItemDef(id: 'wood_rod', name: 'Thanh gỗ', desc: 'Thanh gỗ khô, cách điện. Dùng trong các câu đố.', icon: 'item_thanh_go'),
  'stone_battery': ItemDef(id: 'stone_battery', name: 'Pin đá', desc: 'Viên đá tích điện cũ của dân làng.', icon: 'item_pin_da'),
  'key': ItemDef(id: 'key', name: 'Chìa khóa', desc: 'Chìa khóa cũ kỹ. Mở được một cái kho khóa.', icon: 'item_chia_khoa'),
  'jewel': ItemDef(id: 'jewel', name: 'Ngọc Điện', desc: 'Viên ngọc mang sức mạnh của cả vùng.', icon: 'item_ngoc_dien'),
  'copper_wire': ItemDef(id: 'copper_wire', name: 'Dây dẫn đồng', desc: 'Dùng để nối mạch trong câu đố.', icon: 'item_day_dan_dong'),

  // ---- dụng cụ
  'axe': ItemDef(
    id: 'axe',
    name: 'Rìu',
    desc: 'Có Rìu trong túi là chặt được cây (bấm Tương tác trước cây). Mỗi cú tốn 8 thể lực.',
    icon: 'item_riu',
  ),
  'pickaxe': ItemDef(
    id: 'pickaxe',
    name: 'Cuốc',
    desc: 'Có Cuốc trong túi là đào được đá và quặng (bấm Tương tác trước đá). Mỗi cú tốn 10 thể lực.',
    icon: 'item_cuoc',
  ),

  // ---- vũ khí và đồ phòng thân (sát thương nằm ở CombatConfig.weaponDamage)
  'copper_sword': ItemDef(id: 'copper_sword', name: 'Kiếm đồng', desc: 'Thay Gậy gỗ. Gây 18 sát thương.', icon: 'item_kiem_dong'),
  'conduct_sword': ItemDef(
    id: 'conduct_sword',
    name: 'Kiếm dẫn điện',
    desc: 'Gây 22 sát thương. Đòn Đẩy mạnh hơn 50%.',
    icon: 'item_kiem_dan_dien',
  ),
  'lightning_sword': ItemDef(
    id: 'lightning_sword',
    name: 'Kiếm Lôi Quang',
    desc: 'Gây 30 sát thương. Phần thưởng cuối Chương 1.',
    icon: 'item_kiem_loi_quang',
  ),
  'rubber_glove': ItemDef(
    id: 'rubber_glove',
    name: 'Găng cao su',
    desc: 'Cầm trụ điện của boss mà không bị giật.',
    icon: 'item_gang_cao_su',
  ),

  // ---- đồ ăn và thuốc (dùng trong Túi đồ hoặc thanh nhanh; cơ chế dùng nằm ở GameState.useItem)
  'fruit_soup': ItemDef(
    id: 'fruit_soup',
    name: 'Súp quả điện',
    desc: 'Hồi 30 máu. Ăn xong chờ 5 giây mới ăn tiếp.',
    icon: 'item_sup_qua_dien',
    healHp: 30,
  ),
  'meat_bun': ItemDef(
    id: 'meat_bun',
    name: 'Bánh thịt',
    desc: 'Hồi 50 máu và 30 thể lực. Ăn xong chờ 5 giây mới ăn tiếp.',
    icon: 'item_banh_thit',
    healHp: 50,
    healStamina: 30,
  ),
  'herb_potion': ItemDef(
    id: 'herb_potion',
    name: 'Thuốc cỏ',
    desc: 'Hồi 20 máu, dùng liên tục không hồi chiêu.',
    icon: 'item_thuoc_co',
    healHp: 20,
    useCooldown: 0,
  ),
};

/// Vật liệu dẫn điện hay cách điện (dùng trong câu đố dẫn điện và cột thu lôi).
class ItemMaterial {
  ItemMaterial._();

  static const Set<String> conductors = {'copper_ore', 'copper_wire', 'metal_rod', 'stone_battery'};
  static const Set<String> insulators = {'wood', 'wood_rod', 'stone', 'sap', 'hide', 'rubber_glove'};

  static bool isMaterial(String id) => conductors.contains(id) || insulators.contains(id);
}
