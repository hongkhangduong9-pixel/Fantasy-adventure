import 'package:flutter/foundation.dart';

import '../config.dart';

/// Cấp nhân vật, EXP và cấp thế giới (spec mục 6.2).
/// Máu, thể lực tối đa và sức mạnh đều suy ra từ cấp nên không phải lưu riêng.
class PlayerProgress extends ChangeNotifier {
  int level = 1;
  int exp = 0;

  /// Số cấp người chơi tự hạ cấp thế giới trong Cài đặt (0 = không hạ).
  int worldLevelDown = 0;

  /// Gọi khi lên cấp (cấp mới). Game dùng để hồi đầy máu và hiện thông báo.
  void Function(int newLevel)? onLevelUp;

  bool get maxed => level >= CombatConfig.maxLevel;

  double get maxHp => CombatConfig.baseHp + CombatConfig.hpPerLevel * (level - 1);
  double get maxStamina => CombatConfig.baseStamina + CombatConfig.staminaPerLevel * (level - 1);

  /// Sức mạnh cộng vào sát thương.
  double get strength => CombatConfig.strengthPerLevel * (level - 1);

  /// EXP cần để lên cấp kế tiếp (0 nếu đã tối đa).
  int get expToNext => maxed ? 0 : CombatConfig.expPerLevel * level;

  /// Cấp thế giới theo cấp nhân vật: 1-3 là 1, 4-6 là 2, 7-9 là 3, 10 là 4.
  int get naturalWorldLevel {
    if (level >= 10) return 4;
    if (level >= 7) return 3;
    if (level >= 4) return 2;
    return 1;
  }

  /// Cấp thế giới đang áp dụng (đã trừ phần người chơi hạ xuống, thấp nhất là 1).
  int get worldLevel {
    final w = naturalWorldLevel - worldLevelDown;
    return w < 1 ? 1 : w;
  }

  double get mobHpMult => CombatConfig.mobHpMult[worldLevel - 1];
  double get mobDamageMult => CombatConfig.mobDamageMult[worldLevel - 1];

  /// Hệ số EXP và đồ rơi (hạ cấp thế giới thì giảm theo).
  double get rewardMult => CombatConfig.rewardMult[worldLevel - 1];

  /// Cộng EXP (đã nhân hệ số thưởng nếu [scaled]). Trả về số lần lên cấp.
  int addExp(int amount, {bool scaled = false}) {
    if (maxed || amount <= 0) return 0;
    var gain = scaled ? (amount * rewardMult).round() : amount;
    if (gain < 1) gain = 1;
    exp += gain;
    var ups = 0;
    while (!maxed && exp >= expToNext) {
      exp -= expToNext;
      level++;
      ups++;
    }
    if (maxed) exp = 0;
    notifyListeners();
    if (ups > 0) onLevelUp?.call(level);
    return ups;
  }

  /// Hạ hoặc nâng lại cấp thế giới trong Cài đặt: [down] từ 0 tới (cấp thế giới tự nhiên - 1).
  void setWorldLevelDown(int down) {
    final maxDown = naturalWorldLevel - 1;
    worldLevelDown = down < 0 ? 0 : (down > maxDown ? maxDown : down);
    notifyListeners();
  }
}
