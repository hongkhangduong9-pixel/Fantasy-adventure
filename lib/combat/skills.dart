import 'package:flutter/foundation.dart';

import '../config.dart';
import 'progress.dart';

/// Sáu kỹ năng của Chương 1 (spec mục 6.2).
enum SkillId { hut, day, goiSet, phong, bay, phongDien }

class SkillDef {
  const SkillDef({
    required this.id,
    required this.name,
    required this.desc,
    required this.icon,
    required this.cost,
    required this.cooldown,
    required this.unlockHint,
  });

  final SkillId id;
  final String name;
  final String desc;

  /// Ảnh nút (trong assets/ui/).
  final String icon;

  /// Thể lực tiêu hao ở bậc 1.
  final double cost;

  /// Hồi chiêu (giây).
  final double cooldown;

  /// Điều kiện mở khóa, hiện trong menu Kỹ năng khi chưa học.
  final String unlockHint;
}

const Map<SkillId, SkillDef> skillDefs = {
  SkillId.hut: SkillDef(
    id: SkillId.hut,
    name: 'Hút',
    desc: 'Hút electron từ xung quanh. Quái gần bị kéo lại, mang điện dương và Toàn tích điện cho đòn Đẩy.',
    icon: 'assets/ui/skill_hut.png',
    cost: 15,
    cooldown: 1.2,
    unlockHint: 'Cấp 1, nhặt Tàn dư năng lực từ xác thú ở Rừng khô.',
  ),
  SkillId.day: SkillDef(
    id: SkillId.day,
    name: 'Đẩy',
    desc: 'Dồn electron vào tay rồi phóng điện vào mục tiêu gần phía trước, hất lùi mạnh.',
    icon: 'assets/ui/skill_day.png',
    cost: 20,
    cooldown: 0.9,
    unlockHint: 'Cấp 2, nhặt Tàn dư năng lực từ xác thú ở Mỏ đá.',
  ),
  SkillId.goiSet: SkillDef(
    id: SkillId.goiSet,
    name: 'Gọi sét',
    desc: 'Hút electron dưới chân đối thủ rồi gọi sét đánh xuống đúng chỗ. Mạnh hơn nếu mục tiêu đang mang điện dương.',
    icon: 'assets/ui/skill_goi_set.png',
    cost: 35,
    cooldown: 3,
    unlockHint: 'Cấp 4, nhặt Tàn dư năng lực từ xác thú ở Đầm lầy sấm.',
  ),
  SkillId.phong: SkillDef(
    id: SkillId.phong,
    name: 'Phóng',
    desc: 'Bắn quả cầu điện bay thẳng ra xa.',
    icon: 'assets/ui/skill_phong.png',
    cost: 12,
    cooldown: 0.6,
    unlockHint: 'Cấp 3, dùng Đẩy trúng quái 15 lần.',
  ),
  SkillId.bay: SkillDef(
    id: SkillId.bay,
    name: 'Bay',
    desc: 'Đẩy electron xuống đất để bay lơ lửng khoảng 3 giây, né đòn đánh của quái.',
    icon: 'assets/ui/skill_bay.png',
    cost: 25,
    cooldown: 8,
    unlockHint: 'Cấp 5, hạ 3 xác chim ở Đầm lầy sấm.',
  ),
  SkillId.phongDien: SkillDef(
    id: SkillId.phongDien,
    name: 'Phóng điện',
    desc: 'Xả điện thành vòng quanh người, trúng nhiều quái cùng lúc.',
    icon: 'assets/ui/skill_phong_dien.png',
    cost: 40,
    cooldown: 4,
    unlockHint: 'Cấp 7, đánh trúng 3 quái cùng lúc 5 lần.',
  ),
};

/// Kỹ năng đã mở, ba ô gắn nút trên màn hình, số lần dùng trúng (để lên bậc thành thạo)
/// và các bộ đếm điều kiện mở khóa. Không có cây kỹ năng để tiêu điểm (spec 6.2).
class SkillBook extends ChangeNotifier {
  SkillBook(this.progress) {
    progress.addListener(evaluate);
  }

  final PlayerProgress progress;

  final Set<SkillId> unlocked = <SkillId>{};

  /// Ba ô nút kỹ năng; null là ô trống (nút không hiện).
  final List<SkillId?> slots = <SkillId?>[null, null, null];

  /// Số lần dùng trúng mục tiêu của từng kỹ năng.
  final Map<SkillId, int> uses = {for (final s in SkillId.values) s: 0};

  /// Các khu đã nhặt Tàn dư năng lực: `dry`, `quarry`, `swamp`.
  final Set<String> remnantZones = <String>{};

  int birdKills = 0;
  int multiHits = 0;

  /// Hồi chiêu còn lại của từng kỹ năng, 0..1 (1 = vừa dùng xong). Do CombatSystem cập nhật.
  final Map<SkillId, ValueNotifier<double>> cooldown = {
    for (final s in SkillId.values) s: ValueNotifier<double>(0),
  };

  /// Gọi khi học được kỹ năng mới (để hiện thông báo).
  void Function(SkillDef def)? onUnlocked;

  bool isUnlocked(SkillId id) => unlocked.contains(id);

  /// Bậc thành thạo 1..3.
  int mastery(SkillId id) {
    final n = uses[id] ?? 0;
    if (n >= CombatConfig.masteryTier3) return 3;
    if (n >= CombatConfig.masteryTier2) return 2;
    return 1;
  }

  double damageMult(SkillId id) => CombatConfig.masteryDamage[mastery(id) - 1];

  /// Thể lực thực tế phải tiêu (đã giảm theo bậc).
  double costOf(SkillId id) => (skillDefs[id]!.cost * CombatConfig.masteryCost[mastery(id) - 1]).roundToDouble();

  /// Số lần dùng trúng cần để lên bậc kế tiếp, null nếu đã bậc 3.
  int? nextTierAt(SkillId id) {
    switch (mastery(id)) {
      case 1:
        return CombatConfig.masteryTier2;
      case 2:
        return CombatConfig.masteryTier3;
      default:
        return null;
    }
  }

  /// Ghi một lần dùng trúng mục tiêu.
  void recordUse(SkillId id) {
    uses[id] = (uses[id] ?? 0) + 1;
    notifyListeners();
    evaluate();
  }

  void recordRemnant(String zone) {
    if (remnantZones.add(zone)) {
      notifyListeners();
      evaluate();
    }
  }

  void recordBirdKill() {
    birdKills++;
    evaluate();
  }

  /// Một đòn trúng [count] quái cùng lúc; từ 3 trở lên tính vào điều kiện Phóng điện.
  void recordMultiHit(int count) {
    if (count >= 3) {
      multiHits++;
      evaluate();
    }
  }

  bool _met(SkillId id) {
    final lv = progress.level;
    switch (id) {
      case SkillId.hut:
        return lv >= 1 && remnantZones.contains('dry');
      case SkillId.day:
        return lv >= 2 && remnantZones.contains('quarry');
      case SkillId.goiSet:
        return lv >= 4 && remnantZones.contains('swamp');
      case SkillId.phong:
        return lv >= 3 && (uses[SkillId.day] ?? 0) >= 15;
      case SkillId.bay:
        return lv >= 5 && birdKills >= 3;
      case SkillId.phongDien:
        return lv >= 7 && multiHits >= 5;
    }
  }

  /// Kiểm tra điều kiện mở khóa, kỹ năng mới học tự gắn vào ô trống đầu tiên.
  void evaluate() {
    var changed = false;
    for (final id in SkillId.values) {
      if (unlocked.contains(id) || !_met(id)) continue;
      unlocked.add(id);
      final empty = slots.indexOf(null);
      if (empty >= 0) slots[empty] = id;
      changed = true;
      onUnlocked?.call(skillDefs[id]!);
    }
    if (changed) notifyListeners();
  }

  /// Gắn kỹ năng [id] vào ô [slot] (0..2); mỗi kỹ năng chỉ nằm ở một ô.
  void equip(int slot, SkillId? id) {
    if (slot < 0 || slot >= slots.length) return;
    if (id != null && !unlocked.contains(id)) return;
    if (id != null) {
      for (var i = 0; i < slots.length; i++) {
        if (slots[i] == id) slots[i] = null;
      }
    }
    slots[slot] = id;
    notifyListeners();
  }
}
