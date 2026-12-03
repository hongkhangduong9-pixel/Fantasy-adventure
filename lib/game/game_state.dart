import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../combat/combat_events.dart';
import '../combat/progress.dart';
import '../combat/skills.dart';
import '../config.dart';
import 'dialogue.dart';
import 'inventory.dart';
import 'items.dart';
import 'quest.dart';

/// Các bảng menu toàn màn hình. [craft] và [puzzle] do bàn chế tạo, trụ điện mở ra.
enum GameMenu { none, map, inventory, quests, character, skills, settings, craft, puzzle }

/// Trạng thái dùng chung giữa game (Flame) và giao diện (Flutter).
/// Giao diện lắng nghe các ValueNotifier; game ghi giá trị vào.
class GameState {
  GameState() {
    quests = QuestLog(this);
    dialogue = DialogueRunner(this);
    // túi đồ hoặc cổng dịch chuyển đổi thì nhiệm vụ tự tính lại tiến độ
    inventory.addListener(quests.refresh);
    unlocked.addListener(quests.refresh);

    progress.onLevelUp = _onLevelUp;
    progress.addListener(_syncStats);
    skills.onUnlocked = (def) => showToast('Học được kỹ năng: ${def.name}!');
    // mỗi quái bị hạ cộng bộ đếm 'hunted' cho nhiệm vụ săn thú của Chú Fara
    combat.onKill((KillInfo k) => quests.addCounter('hunted'));
  }

  // ---- Máu và thể lực (tối đa tăng theo cấp, xem PlayerProgress) ----
  final ValueNotifier<double> hp = ValueNotifier<double>(CombatConfig.baseHp);
  final ValueNotifier<double> stamina = ValueNotifier<double>(CombatConfig.baseStamina);
  final ValueNotifier<double> maxHp = ValueNotifier<double>(CombatConfig.baseHp);
  final ValueNotifier<double> maxStamina = ValueNotifier<double>(CombatConfig.baseStamina);

  /// Đang thở dốc vì hết thể lực.
  final ValueNotifier<bool> exhausted = ValueNotifier<bool>(false);

  /// Thể lực được cộng thêm (ăn đồ, lên cấp); Toàn đọc và cộng vào thể lực của mình rồi đặt về 0.
  double pendingStamina = 0;

  /// Lên cấp thì hồi đầy thể lực; Toàn đọc cờ này rồi tắt.
  bool staminaRefill = false;

  // ---- Cấp độ, kỹ năng, chiến đấu ----
  final PlayerProgress progress = PlayerProgress();
  late final SkillBook skills = SkillBook(progress);
  final CombatEvents combat = CombatEvents();

  /// Thời gian chơi (giây), chỉ chạy khi game không tạm dừng. Đo hồi chiêu ăn đồ và thời gian cây, đá mọc lại.
  double playTime = 0;
  double _foodReadyAt = 0;

  // ---- Menu, tương tác, thông báo ----
  final ValueNotifier<GameMenu> menu = ValueNotifier<GameMenu>(GameMenu.none);

  /// Chữ gợi ý của vật đang đứng gần có thể bấm Tương tác (null = không có gì).
  final ValueNotifier<String?> interactLabel = ValueNotifier<String?>(null);

  /// Thông báo ngắn ở giữa trên màn hình.
  final ValueNotifier<String?> toast = ValueNotifier<String?>(null);

  /// Độ đen của màn hình khi chuyển cảnh, 0 (trong) đến 1 (đen kín).
  final ValueNotifier<double> fade = ValueNotifier<double>(0);

  // ---- Hội thoại, nhiệm vụ, cảnh phim ----
  late final QuestLog quests;
  late final DialogueRunner dialogue;

  /// Cờ cốt truyện: đã gặp NPC nào, đã xem cảnh nào, đã học công thức nào (`learn_<nhóm>`)...
  /// Chưa lưu game nên mất khi thoát (Giai đoạn 7).
  final Set<String> flags = <String>{};

  /// Đang chiếu cảnh phim (giao diện ẩn nút điều khiển, hiện nút Bỏ qua).
  final ValueNotifier<bool> cutsceneActive = ValueNotifier<bool>(false);

  /// Độ đen của cảnh phim (nằm dưới giao diện, nên hộp thoại vẫn hiện trên nền đen).
  final ValueNotifier<double> blackout = ValueNotifier<double>(0);

  /// Độ chói trắng của tia sét, 0 đến 1.
  final ValueNotifier<double> flash = ValueNotifier<double>(0);

  /// Mã ngẫu nhiên của tia sét đang vẽ (0 = không vẽ).
  final ValueNotifier<int> bolt = ValueNotifier<int>(0);

  /// Bật tiếng bíp khi chữ hội thoại chạy.
  final ValueNotifier<bool> dialogueBeep = ValueNotifier<bool>(true);

  /// Đang nói chuyện hoặc xem cảnh phim: Toàn không nhận điều khiển, không chém, không dùng phép.
  bool get controlsLocked => cutsceneActive.value || dialogue.active;

  bool hasFlag(String id) => flags.contains(id);

  void setFlag(String id) {
    if (flags.add(id)) quests.refresh();
  }

  // ---- Thế giới ----
  /// Mã các điểm dịch chuyển đã kích hoạt.
  final ValueNotifier<Set<String>> unlocked = ValueNotifier<Set<String>>(<String>{});

  /// Mã các vật phẩm trên map đã nhặt (để chunk nạp lại không hiện ra nữa).
  final Set<int> removedObjects = <int>{};

  final Inventory inventory = Inventory();

  // ---- Cài đặt ----
  final ValueNotifier<bool> showFps = ValueNotifier<bool>(false);
  final ValueNotifier<bool> showCollision = ValueNotifier<bool>(false);
  final ValueNotifier<int> fps = ValueNotifier<int>(0);

  void unlock(String id) {
    unlocked.value = <String>{...unlocked.value, id};
  }

  /// Hiện thông báo; đặt về null trước để cùng một câu vẫn hiện lại được.
  void showToast(String text) {
    toast.value = null;
    toast.value = text;
  }

  // ---------------------------------------------------------------- hội thoại: việc kèm theo

  /// Chạy các việc kèm theo câu thoại hoặc lựa chọn (xem DialogueAction). Các việc có sẵn:
  /// flag, quest (op: start / finish), give (có thể kèm once: mã cờ để chỉ tặng một lần), take,
  /// learn (học nhóm công thức), toast.
  void runActions(List<DialogueAction> actions) {
    for (final a in actions) {
      switch (a.kind) {
        case 'flag':
          {
            final id = a.str('id');
            if (id != null) setFlag(id);
          }
        case 'quest':
          {
            final id = a.str('id');
            final op = a.str('op');
            if (id != null && op == 'start') quests.start(id);
            if (id != null && op == 'finish') quests.finish(id);
          }
        case 'give':
          {
            final item = a.str('item');
            final once = a.str('once');
            if (item != null && (once == null || !hasFlag(once))) {
              final left = inventory.add(item, a.intOr('n', 1));
              if (left > 0) {
                showToast('Túi đồ đã đầy');
              } else if (once != null) {
                setFlag(once);
              }
            }
          }
        case 'take':
          {
            final item = a.str('item');
            if (item != null) inventory.remove(item, a.intOr('n', 1));
          }
        case 'learn':
          {
            final group = a.str('group');
            if (group != null) {
              setFlag('learn_$group');
              showToast('Học được công thức mới');
            }
          }
        case 'toast':
          {
            final text = a.str('text');
            if (text != null) showToast(text);
          }
        default:
          break;
      }
    }
  }

  // ---------------------------------------------------------------- cấp độ

  int _lastWorldLevel = 1;

  void _syncStats() {
    maxHp.value = progress.maxHp;
    maxStamina.value = progress.maxStamina;
    if (hp.value > maxHp.value) hp.value = maxHp.value;
  }

  /// Lên cấp: tăng máu, thể lực tối đa, hồi đầy (spec 6.2); cấp thế giới đổi thì báo rõ.
  void _onLevelUp(int level) {
    _syncStats();
    hp.value = maxHp.value;
    staminaRefill = true;
    final world = progress.worldLevel;
    if (world != _lastWorldLevel) {
      _lastWorldLevel = world;
      showToast('Lên cấp $level! Cấp thế giới tăng lên $world, quái mạnh hơn');
    } else {
      showToast('Lên cấp $level!');
    }
  }

  // ---------------------------------------------------------------- ăn đồ

  /// Dùng một món đồ ăn trong túi (spec 6.1). Trả về true nếu đã dùng.
  /// Túi đồ và thanh nhanh đều gọi hàm này, không có chỗ nào khác tự hồi máu bằng đồ ăn.
  bool useItem(String id) {
    final def = itemDefs[id];
    if (def == null || !def.usable) return false;
    if (inventory.countOf(id) <= 0) return false;
    if (hp.value <= 0) return false;
    if (def.useCooldown > 0 && playTime < _foodReadyAt) {
      final left = (_foodReadyAt - playTime).ceil();
      showToast('Chưa ăn tiếp được, đợi $left giây');
      return false;
    }
    final needHp = def.healHp > 0 && hp.value < maxHp.value;
    final needSt = def.healStamina > 0 && stamina.value < maxStamina.value;
    if (!needHp && !needSt) {
      showToast('Máu và thể lực đã đầy');
      return false;
    }
    inventory.remove(id);
    if (def.healHp > 0) hp.value = math.min(maxHp.value, hp.value + def.healHp);
    if (def.healStamina > 0) pendingStamina += def.healStamina;
    if (def.useCooldown > 0) _foodReadyAt = playTime + def.useCooldown;
    final parts = <String>[
      if (def.healHp > 0) '+${def.healHp.round()} máu',
      if (def.healStamina > 0) '+${def.healStamina.round()} thể lực',
    ];
    showToast('Dùng ${def.name}: ${parts.join(', ')}');
    return true;
  }
}
