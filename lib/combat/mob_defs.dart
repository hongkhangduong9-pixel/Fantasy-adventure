/// Một món có thể rơi khi quái bị hạ.
class DropDef {
  const DropDef(this.item, this.chance, this.min, this.max);

  final String item;

  /// Xác suất ở cấp thế giới 1 (được nhân hệ số "EXP và đồ rơi" của cấp thế giới).
  final double chance;
  final int min;
  final int max;
}

/// Thông số một loại quái ở cấp thế giới 1 (spec 6.1: máu 40-60, mỗi đòn trúng gây 8-12).
class MobDef {
  const MobDef({
    required this.id,
    required this.name,
    required this.folder,
    required this.height,
    required this.hp,
    required this.damage,
    required this.speed,
    required this.aggro,
    required this.attackRange,
    required this.windup,
    required this.cooldown,
    required this.drops,
    this.flying = false,
    this.hitRadius = 12,
    this.lunge = 90,
    this.attackArt = true,
  });

  final String id;
  final String name;

  /// Thư mục ảnh trong assets/sprites/ (cũng là tiền tố tên file, ví dụ `mob_thu_rung_walk_0.png`).
  final String folder;

  /// Chiều cao hiển thị (đơn vị thế giới; Toàn cao 32).
  final double height;

  final double hp;
  final double damage;
  final double speed;

  /// Thấy Toàn trong tầm này thì đuổi theo.
  final double aggro;

  /// Vào tầm này thì dừng lại báo hiệu đòn.
  final double attackRange;

  /// Thời gian báo hiệu trước khi ra đòn (để Toàn né).
  final double windup;

  /// Nghỉ sau đòn.
  final double cooldown;

  final bool flying;

  /// Bán kính thân để tính trúng đòn.
  final double hitRadius;

  /// Lực lao tới khi ra đòn.
  final double lunge;

  /// Có dùng ảnh attack không. Ảnh tấn công của sói có cả tia sét rất rộng nên bỏ, thay bằng lao tới.
  final bool attackArt;

  final List<DropDef> drops;
}

const Map<String, MobDef> mobDefs = {
  'thu_rung': MobDef(
    id: 'thu_rung',
    name: 'Xác sói điện',
    folder: 'mob_thu_rung',
    height: 20,
    hp: 45,
    damage: 9,
    speed: 52,
    aggro: 96,
    attackRange: 20,
    windup: 0.55,
    cooldown: 1.1,
    hitRadius: 11,
    lunge: 110,
    attackArt: false,
    drops: [
      DropDef('meat', 0.8, 1, 2),
      DropDef('hide', 0.5, 1, 1),
    ],
  ),
  'quai_da': MobDef(
    id: 'quai_da',
    name: 'Xác gấu đá',
    folder: 'mob_quai_da',
    height: 30,
    hp: 60,
    damage: 12,
    speed: 34,
    aggro: 80,
    attackRange: 24,
    windup: 0.7,
    cooldown: 1.4,
    hitRadius: 14,
    lunge: 60,
    drops: [
      DropDef('meat', 0.7, 1, 2),
      DropDef('hide', 0.6, 1, 2),
    ],
  ),
  'xac_chim': MobDef(
    id: 'xac_chim',
    name: 'Xác chim',
    folder: 'mob_xac_chim',
    height: 18,
    hp: 40,
    damage: 8,
    speed: 62,
    aggro: 110,
    attackRange: 22,
    windup: 0.5,
    cooldown: 1.2,
    flying: true,
    hitRadius: 10,
    lunge: 130,
    drops: [
      DropDef('meat', 0.6, 1, 1),
    ],
  ),
};

/// Số quái xuất hiện ở từng khu (mã khu lấy từ map). Khu làng và hang không có quái;
/// hang Lôi Ngư sẽ có quái và boss ở Giai đoạn 6.
const Map<String, Map<String, int>> spawnTable = {
  'start': {'thu_rung': 9},
  'dry': {'thu_rung': 16},
  'quarry': {'quai_da': 14, 'thu_rung': 4},
  'swamp': {'xac_chim': 10, 'thu_rung': 7},
};

/// Khu nào rơi Tàn dư năng lực (dùng để học phép). Quái đầu tiên bị hạ ở mỗi khu chắc chắn rơi.
const Set<String> remnantDropZones = {'dry', 'quarry', 'swamp'};

/// Xác suất rơi Tàn dư năng lực ở các lần sau (ở cấp thế giới 1).
const double remnantChance = 0.25;
