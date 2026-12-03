import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../combat/skills.dart';
import '../config.dart';
import '../crafting/recipes.dart';
import '../world/map_data.dart';
import '../world/map_extras.dart';
import 'game_state.dart';
import 'items.dart';
import 'player.dart';

/// Trạng thái thu thập, chế tạo và câu đố trong thế giới. Có toJson/loadJson sẵn để Giai đoạn 7 (lưu game) gọi.
/// Thời điểm cây, đá bị chặt, đào là `GameState.playTime`, nên khi lưu game phải lưu cả playTime.
class GameplayState extends ChangeNotifier {
  /// Mã vật thể -> thời điểm (playTime) bị chặt / đào xong, để mọc lại sau CraftConfig.regrowSeconds.
  final Map<int, double> chopped = <int, double>{};
  final Map<int, double> mined = <int, double>{};

  /// Câu đố đã giải và rương đã mở.
  final Set<String> solved = <String>{};
  final Set<String> opened = <String>{};

  /// Ô hiện tại của khối đẩy: mã -> [x, y].
  final Map<String, List<int>> blockCell = <String, List<int>>{};

  /// Tiến độ câu đố nhiều màn (ví dụ `circuit_stage_quarry_circuit` = màn đang chơi).
  final Map<String, int> puzzleStage = <String, int>{};

  /// Thanh nhanh 4 ô: mã vật phẩm hoặc null.
  final List<String?> quick = List<String?>.filled(4, null);

  void changed() => notifyListeners();

  Map<String, dynamic> toJson() => {
        'chopped': chopped.map((k, v) => MapEntry('$k', v)),
        'mined': mined.map((k, v) => MapEntry('$k', v)),
        'solved': solved.toList(),
        'opened': opened.toList(),
        'blockCell': blockCell,
        'puzzleStage': puzzleStage,
        'quick': quick,
      };

  void loadJson(Map<String, dynamic> j) {
    chopped
      ..clear()
      ..addAll(((j['chopped'] as Map?) ?? {}).map((k, v) => MapEntry(int.parse('$k'), (v as num).toDouble())));
    mined
      ..clear()
      ..addAll(((j['mined'] as Map?) ?? {}).map((k, v) => MapEntry(int.parse('$k'), (v as num).toDouble())));
    solved
      ..clear()
      ..addAll(((j['solved'] as List?) ?? []).cast<String>());
    opened
      ..clear()
      ..addAll(((j['opened'] as List?) ?? []).cast<String>());
    blockCell
      ..clear()
      ..addAll(((j['blockCell'] as Map?) ?? {}).map((k, v) => MapEntry('$k', (v as List).cast<int>())));
    puzzleStage
      ..clear()
      ..addAll(((j['puzzleStage'] as Map?) ?? {}).map((k, v) => MapEntry('$k', (v as num).toInt())));
    final q = (j['quick'] as List?) ?? const <dynamic>[];
    for (var i = 0; i < quick.length; i++) {
      quick[i] = i < q.length ? q[i] as String? : null;
    }
    notifyListeners();
  }
}

/// Cửa vào của phần thu thập, chế tạo, câu đố: vật thể trong thế giới (cây, đá, rương, trụ điện...)
/// và các bảng giao diện chỉ gọi qua lớp này. Máu, thể lực, EXP, phép, túi đồ, hội thoại, nhiệm vụ
/// đều lấy từ [GameState] nên không có bản sao riêng.
class Gameplay {
  Gameplay._();

  static final GameplayState state = GameplayState();
  static MapExtras data = MapExtras.empty();
  static GameState? _session;
  static MapData? map;
  static Player? player;

  static GameState get session => _session!;

  // ---- trạng thái các bảng giao diện (menu tương ứng nằm trong GameMenu)
  static final ValueNotifier<CraftStation?> craftStation = ValueNotifier<CraftStation?>(null);
  static final ValueNotifier<String?> puzzleId = ValueNotifier<String?>(null);

  static final math.Random rng = math.Random();

  /// Câu đố chính của từng khu (thưởng EXP lớn hơn). Các câu đố còn lại là câu đố nhỏ.
  static const Set<String> _mainPuzzles = {'dry_conduct', 'quarry_circuit', 'swamp_rods'};

  /// Gắn vào game. Gọi một lần trong FantasyGame.onLoad sau khi đã tạo Toàn và trước khi thêm GameMap,
  /// để các chunk đầu tiên dựng đúng loại vật thể.
  static Future<void> attach({
    required MapData mapData,
    required Player playerRef,
    required GameState gameSession,
  }) async {
    map = mapData;
    player = playerRef;
    _session = gameSession;
    data = await MapExtras.load();
    applyWorldState();
  }

  // ------------------------------------------------------------------ ô chặn trên map

  /// Đặt lại va chạm theo trạng thái đã lưu (khối đã đẩy). Gọi sau khi nạp save.
  static void applyWorldState() {
    for (final e in state.blockCell.entries) {
      final b = data.blocks[e.key];
      if (b == null) continue;
      setSolid(b['x'] as int, b['y'] as int, false);
      setSolid(e.value[0], e.value[1], true);
    }
  }

  /// Bật/tắt ô chặn. Khi tắt thì không mở ô nền vốn bị chặn (nước, vách đá).
  static void setSolid(int x, int y, bool solid) {
    final m = map;
    if (m == null || x < 0 || y < 0 || x >= m.width || y >= m.height) return;
    final i = y * m.width + x;
    if (!solid && m.types[m.groundIds[i]].blocked) return;
    m.collision[i] = solid ? 1 : 0;
  }

  /// Toàn đang đứng trong ô (x, y)?
  static bool playerInTile(int x, int y) {
    final p = player;
    if (p == null) return false;
    const t = GameConfig.tile;
    final tx = (p.position.x / t).floor();
    final ty = ((p.position.y - 1) / t).floor();
    return tx == x && ty == y;
  }

  // ------------------------------------------------------------------ thể lực, máu, phép

  /// Trừ thể lực cho một hành động (chặt cây, đào đá). false nếu không đủ (đã báo lý do).
  static bool spendStamina(double cost) {
    final p = player;
    if (p == null || p.trySpend(cost)) return true;
    session.showToast(p.exhaustedNow ? 'Hết thể lực, đang thở dốc' : 'Không đủ thể lực');
    return false;
  }

  /// Trừ máu khi nối sai câu đố làm điện giật, không bao giờ xuống dưới 1 (câu đố không làm Toàn ngất).
  static void hurt(double dmg) {
    session.hp.value = math.max(1.0, session.hp.value - dmg);
  }

  static SkillId? _skillId(String id) => switch (id) {
        'hut' => SkillId.hut,
        'day' => SkillId.day,
        'goi_set' => SkillId.goiSet,
        _ => null,
      };

  /// Toàn đã học phép [id] ('hut', 'day', 'goi_set') chưa.
  static bool hasSkill(String id) {
    final s = _skillId(id);
    return s != null && session.skills.isUnlocked(s);
  }

  /// Dùng phép [id] cho câu đố: kiểm tra đã học và trừ thể lực theo bậc thành thạo (như dùng phép khi đánh quái).
  /// false nếu không dùng được (đã báo lý do).
  static bool useSkill(String id) {
    final s = _skillId(id);
    if (s == null || !session.skills.isUnlocked(s)) {
      session.showToast('Chưa học phép ${s == null ? id : skillDefs[s]!.name}');
      return false;
    }
    return spendStamina(session.skills.costOf(s));
  }

  // ------------------------------------------------------------------ túi đồ

  static int count(String id) => session.inventory.countOf(id);

  /// Nhận vật phẩm vào túi, báo bằng thông báo. Trả về false nếu túi đầy (không nhận gì).
  static bool give(String id, int n, {bool toast = true}) {
    if (!session.inventory.canFit(id, n)) {
      session.showToast('Túi đồ đã đầy');
      return false;
    }
    session.inventory.add(id, n);
    if (toast) session.showToast('Nhận ${itemDefs[id]?.name ?? id} x$n');
    return true;
  }

  static bool hasAll(Map<String, int> need) {
    for (final e in need.entries) {
      if (count(e.key) < e.value) return false;
    }
    return true;
  }

  static void takeAll(Map<String, int> need) {
    for (final e in need.entries) {
      session.inventory.remove(e.key, e.value);
    }
  }

  // ------------------------------------------------------------------ chế tạo

  /// Công thức đã học: không có nhóm thì biết sẵn; có nhóm thì cần cờ `learn_<nhóm>` (NPC dạy qua hội thoại).
  static bool isLearned(Recipe r) => r.group == null || session.hasFlag('learn_${r.group}');

  /// Chế [r]. Trả về true nếu thành công.
  static bool craft(Recipe r) {
    if (!isLearned(r)) {
      session.showToast('Chưa biết công thức này');
      return false;
    }
    if (!hasAll(r.inputs)) {
      session.showToast('Thiếu nguyên liệu');
      return false;
    }
    final inv = session.inventory;
    takeAll(r.inputs);
    if (!inv.canFit(r.out, r.outCount)) {
      for (final e in r.inputs.entries) {
        inv.add(e.key, e.value); // trả lại nguyên liệu
      }
      session.showToast('Túi đồ đã đầy');
      return false;
    }
    inv.add(r.out, r.outCount);
    session.showToast('Đã chế ${itemDefs[r.out]?.name ?? r.out}');
    state.changed();
    return true;
  }

  // ------------------------------------------------------------------ thanh nhanh, nghỉ

  /// Gắn vật phẩm vào thanh nhanh: vào ô trống đầu tiên, hết chỗ thì thay ô cuối. Gắn lại thì gỡ ra.
  static void toggleQuick(String id) {
    final i = state.quick.indexOf(id);
    if (i >= 0) {
      state.quick[i] = null;
    } else {
      final empty = state.quick.indexOf(null);
      state.quick[empty >= 0 ? empty : state.quick.length - 1] = id;
    }
    state.changed();
  }

  /// Dùng món ở ô [i] của thanh nhanh (cơ chế ăn, hồi chiêu nằm ở GameState.useItem).
  static void useQuick(int i) {
    final id = state.quick[i];
    if (id == null) return;
    if (count(id) <= 0) {
      session.showToast('Hết ${itemDefs[id]?.name ?? id}');
      return;
    }
    session.useItem(id);
  }

  /// Ngồi nghỉ ở lửa trại: hồi đầy máu và thể lực (spec mục 6.1).
  static void rest() {
    player?.rest();
    session.showToast('Nghỉ ngơi: hồi đầy máu và thể lực');
  }

  // ------------------------------------------------------------------ mở bảng giao diện

  /// Hiện vài câu thoại ngắn bằng hộp thoại thật (ví dụ ghi chép của dân cũ, người nói là mã trong dialogues.json).
  static void say(String who, List<String> lines) {
    session.dialogue.say(who, lines);
  }

  static void openCraft(CraftStation s) {
    craftStation.value = s;
    session.menu.value = GameMenu.craft;
  }

  static void openPuzzle(String id) {
    puzzleId.value = id;
    session.menu.value = GameMenu.puzzle;
  }

  /// Đóng bảng đang mở (chế tạo, câu đố).
  static void closePanel() {
    craftStation.value = null;
    puzzleId.value = null;
    session.menu.value = GameMenu.none;
  }

  /// Đánh dấu câu đố đã giải (một lần), cộng EXP (câu đố chính của khu 80, câu đố nhỏ 30) và báo.
  static void markSolved(String id, {int? exp, String? message}) {
    if (state.solved.contains(id)) return;
    state.solved.add(id);
    final gain = exp ?? (_mainPuzzles.contains(id) ? CombatConfig.expPuzzleMain : CombatConfig.expPuzzleSmall);
    session.progress.addExp(gain);
    session.showToast('${message ?? 'Đã giải xong câu đố!'} (+$gain EXP)');
    state.changed();
  }
}
