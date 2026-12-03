import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'game_state.dart';

/// none = chưa nhận, active = đang làm, ready = làm xong chờ trả, done = đã trả.
enum QuestState { none, active, ready, done }

/// Một mục tiêu nhỏ. [kind]: flag (cờ cốt truyện), item (số vật phẩm trong túi),
/// teleporter (đã kích hoạt cổng), counter (bộ đếm do game cộng, tính từ lúc nhận nhiệm vụ,
/// ví dụ `hunted` = số quái đã hạ).
class QuestObjective {
  const QuestObjective({
    this.questId = '',
    required this.id,
    required this.text,
    required this.kind,
    required this.target,
    this.need = 1,
  });

  /// Mã nhiệm vụ chứa mục tiêu này (để tìm mốc bắt đầu của bộ đếm).
  final String questId;
  final String id;
  final String text;
  final String kind;
  final String target;
  final int need;
}

class QuestDef {
  const QuestDef({
    required this.id,
    required this.type,
    required this.title,
    required this.desc,
    required this.turnIn,
    required this.objectives,
    this.exp = 0,
  });

  final String id;

  /// main (chính) hoặc side (phụ).
  final String type;
  final String title;
  final String desc;

  /// Tên người để báo cáo khi xong.
  final String turnIn;
  final List<QuestObjective> objectives;

  /// EXP thưởng khi trả nhiệm vụ (nhiệm vụ phụ 60, xem CombatConfig.expSideQuest).
  final int exp;

  bool get isMain => type == 'main';
}

/// Sổ nhiệm vụ. Tự cập nhật khi túi đồ, cổng dịch chuyển hoặc cờ cốt truyện thay đổi.
/// Giao diện lắng nghe đối tượng này.
class QuestLog extends ChangeNotifier {
  QuestLog(this.session);

  final GameState session;
  final Map<String, QuestDef> defs = <String, QuestDef>{};
  final Map<String, QuestState> _state = <String, QuestState>{};
  final Map<String, int> counters = <String, int>{};

  /// Giá trị bộ đếm lúc nhận nhiệm vụ, khóa là `mã_nhiệm_vụ/mã_mục_tiêu`.
  final Map<String, int> _counterBase = <String, int>{};

  /// Có nội dung nếu đọc file nhiệm vụ lỗi.
  String? loadError;

  Future<void> load(String path) async {
    try {
      final text = await rootBundle.loadString(path);
      final j = jsonDecode(text) as Map<String, dynamic>;
      final list = j['quests'];
      if (list is List) {
        for (final q in list) {
          if (q is! Map) continue;
          final qid = (q['id'] as String?) ?? '';
          final objectives = <QuestObjective>[];
          final rawObjectives = q['objectives'];
          if (rawObjectives is List) {
            for (final o in rawObjectives) {
              if (o is! Map) continue;
              objectives.add(QuestObjective(
                questId: qid,
                id: (o['id'] as String?) ?? '',
                text: (o['text'] as String?) ?? '',
                kind: (o['kind'] as String?) ?? 'flag',
                target: (o['target'] as String?) ?? '',
                need: (o['need'] as num?)?.toInt() ?? 1,
              ));
            }
          }
          final id = qid;
          if (id.isEmpty) continue;
          defs[id] = QuestDef(
            id: id,
            type: (q['type'] as String?) ?? 'side',
            title: (q['title'] as String?) ?? id,
            desc: (q['desc'] as String?) ?? '',
            turnIn: (q['turnIn'] as String?) ?? '',
            objectives: objectives,
            exp: (q['exp'] as num?)?.toInt() ?? 0,
          );
        }
      }
    } catch (e) {
      loadError = 'Không đọc được nhiệm vụ: $e';
    }
    notifyListeners();
  }

  QuestState stateOf(String id) => _state[id] ?? QuestState.none;

  /// Tiến độ của một mục tiêu, tối đa bằng [QuestObjective.need].
  int progressOf(QuestObjective o) {
    final int have = switch (o.kind) {
      'flag' => session.hasFlag(o.target) ? 1 : 0,
      'item' => session.inventory.countOf(o.target),
      'teleporter' => session.unlocked.value.contains(o.target) ? 1 : 0,
      'counter' => (counters[o.target] ?? 0) - (_counterBase['${o.questId}/${o.id}'] ?? 0),
      _ => 0,
    };
    return math.min(have, o.need);
  }

  bool objectiveDone(QuestObjective o) => progressOf(o) >= o.need;

  bool allDone(QuestDef q) => q.objectives.every(objectiveDone);

  /// Nhận nhiệm vụ (chỉ khi chưa nhận).
  void start(String id) {
    final q = defs[id];
    if (q == null || stateOf(id) != QuestState.none) return;
    _state[id] = QuestState.active;
    for (final o in q.objectives) {
      if (o.kind == 'counter') _counterBase['${q.id}/${o.id}'] = counters[o.target] ?? 0;
    }
    session.showToast('Nhiệm vụ mới: ${q.title}');
    refresh(); // có thể đã đủ điều kiện ngay (ví dụ đã có sẵn vật phẩm)
  }

  /// Trả nhiệm vụ (chỉ khi đang ở trạng thái ready).
  void finish(String id) {
    final q = defs[id];
    if (q == null || stateOf(id) != QuestState.ready) return;
    _state[id] = QuestState.done;
    session.showToast(q.exp > 0 ? 'Hoàn thành: ${q.title} (+${q.exp} EXP)' : 'Hoàn thành: ${q.title}');
    if (q.exp > 0) session.progress.addExp(q.exp);
    notifyListeners();
  }

  /// Cộng bộ đếm [id] (dùng cho mục tiêu kind = counter).
  void addCounter(String id, [int n = 1]) {
    counters[id] = (counters[id] ?? 0) + n;
    refresh();
  }

  /// Tính lại trạng thái các nhiệm vụ đang làm theo tiến độ hiện tại.
  void refresh() {
    for (final q in defs.values) {
      final st = stateOf(q.id);
      if (st != QuestState.active && st != QuestState.ready) continue;
      final complete = allDone(q);
      if (complete && st == QuestState.active) {
        _state[q.id] = QuestState.ready;
        session.showToast('${q.title}: đã xong, về gặp ${q.turnIn}');
      } else if (!complete && st == QuestState.ready) {
        _state[q.id] = QuestState.active; // ví dụ đã lỡ bỏ bớt vật phẩm
      }
    }
    notifyListeners();
  }

  List<QuestDef> questsIn(Set<QuestState> states) => [
        for (final q in defs.values)
          if (states.contains(stateOf(q.id))) q,
      ];

  /// Nhiệm vụ hiện ở góc màn hình: ưu tiên nhiệm vụ chính đang làm, không có thì nhiệm vụ phụ.
  QuestDef? tracked() {
    QuestDef? side;
    for (final q in defs.values) {
      final st = stateOf(q.id);
      if (st != QuestState.active && st != QuestState.ready) continue;
      if (q.isMain) return q;
      side ??= q;
    }
    return side;
  }
}
