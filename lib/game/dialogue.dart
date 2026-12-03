import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'game_state.dart';

/// Người nói trong hội thoại. [folder] là thư mục ảnh chân dung (assets/sprites/<folder>/),
/// null = người dẫn truyện (không có chân dung). [beepEvery]: cứ mấy ký tự thì bíp một tiếng.
class SpeakerDef {
  const SpeakerDef({required this.id, required this.name, this.folder, this.beepEvery = 3});

  final String id;
  final String name;
  final String? folder;
  final int beepEvery;
}

/// Một việc làm kèm theo câu thoại, ví dụ {"do": "flag", "id": "met_von"}.
/// Các việc có sẵn: flag, quest (op: start / finish), give, take, toast. Xem GameState.runActions.
class DialogueAction {
  const DialogueAction(this.kind, this.args);

  final String kind;
  final Map<String, dynamic> args;

  String? str(String key) {
    final v = args[key];
    return v is String ? v : null;
  }

  int intOr(String key, int fallback) {
    final v = args[key];
    return v is num ? v.toInt() : fallback;
  }
}

List<DialogueAction> _parseActions(Object? raw) {
  if (raw is! List) return const <DialogueAction>[];
  final out = <DialogueAction>[];
  for (final a in raw) {
    if (a is Map) {
      final m = Map<String, dynamic>.from(a);
      final kind = m['do'];
      if (kind is String) out.add(DialogueAction(kind, m));
    }
  }
  return out;
}

/// Một lựa chọn trả lời. [next] là mã đoạn thoại nói tiếp, null = kết thúc.
class DialogueChoice {
  const DialogueChoice({required this.text, this.next, this.actions = const <DialogueAction>[]});

  final String text;
  final String? next;
  final List<DialogueAction> actions;

  factory DialogueChoice.fromJson(Map<String, dynamic> j) => DialogueChoice(
        text: (j['text'] as String?) ?? '',
        next: j['next'] as String?,
        actions: _parseActions(j['actions']),
      );
}

/// Một câu thoại. [who] là mã người nói, [face] là biểu cảm chân dung (normal, happy, sad).
/// Có [choices] thì sau khi chữ chạy xong, người chơi phải chọn một đáp án.
class DialogueLine {
  const DialogueLine({
    required this.who,
    required this.face,
    required this.text,
    this.choices = const <DialogueChoice>[],
    this.actions = const <DialogueAction>[],
  });

  final String who;
  final String face;
  final String text;
  final List<DialogueChoice> choices;
  final List<DialogueAction> actions;

  factory DialogueLine.fromJson(Map<String, dynamic> j) {
    final choices = <DialogueChoice>[];
    final raw = j['choices'];
    if (raw is List) {
      for (final c in raw) {
        if (c is Map) choices.add(DialogueChoice.fromJson(Map<String, dynamic>.from(c)));
      }
    }
    return DialogueLine(
      who: (j['who'] as String?) ?? 'narrator',
      face: (j['face'] as String?) ?? 'normal',
      text: (j['text'] as String?) ?? '',
      choices: choices,
      actions: _parseActions(j['actions']),
    );
  }
}

/// Luật chọn đoạn thoại cho một NPC: luật đầu tiên khớp điều kiện [when] thì dùng đoạn [node].
/// Điều kiện (đều tùy chọn): flags (các cờ phải bật), notFlags (các cờ phải tắt),
/// quest (mã nhiệm vụ -> trạng thái none / active / ready / done). Rỗng = luôn khớp.
class NpcRule {
  const NpcRule(this.when, this.node);

  final Map<String, dynamic> when;
  final String node;
}

/// Toàn bộ dữ liệu hội thoại đọc từ assets/data/dialogues.json.
class DialogueDb {
  DialogueDb({
    required this.speakers,
    required this.nodes,
    required this.npcRules,
    this.error,
  });

  factory DialogueDb.empty([String? error]) => DialogueDb(
        speakers: <String, SpeakerDef>{},
        nodes: <String, List<DialogueLine>>{},
        npcRules: <String, List<NpcRule>>{},
        error: error,
      );

  final Map<String, SpeakerDef> speakers;
  final Map<String, List<DialogueLine>> nodes;
  final Map<String, List<NpcRule>> npcRules;

  /// Có nội dung nếu đọc file lỗi (game vẫn chạy, chỉ không có hội thoại).
  final String? error;

  static Future<DialogueDb> load(String path) async {
    try {
      final text = await rootBundle.loadString(path);
      final j = jsonDecode(text) as Map<String, dynamic>;

      final speakers = <String, SpeakerDef>{};
      final rawSpeakers = j['speakers'];
      if (rawSpeakers is Map) {
        for (final e in rawSpeakers.entries) {
          final v = e.value;
          if (v is Map) {
            final id = e.key.toString();
            speakers[id] = SpeakerDef(
              id: id,
              name: (v['name'] as String?) ?? '',
              folder: v['folder'] as String?,
              beepEvery: (v['beep'] as num?)?.toInt() ?? 3,
            );
          }
        }
      }

      final nodes = <String, List<DialogueLine>>{};
      final rawNodes = j['nodes'];
      if (rawNodes is Map) {
        for (final e in rawNodes.entries) {
          final v = e.value;
          if (v is List) {
            final lines = <DialogueLine>[];
            for (final l in v) {
              if (l is Map) lines.add(DialogueLine.fromJson(Map<String, dynamic>.from(l)));
            }
            nodes[e.key.toString()] = lines;
          }
        }
      }

      final npcRules = <String, List<NpcRule>>{};
      final rawNpcs = j['npcs'];
      if (rawNpcs is Map) {
        for (final e in rawNpcs.entries) {
          final v = e.value;
          if (v is List) {
            final rules = <NpcRule>[];
            for (final r in v) {
              if (r is Map) {
                final when = r['when'];
                final node = r['node'];
                if (node is String) {
                  rules.add(NpcRule(when is Map ? Map<String, dynamic>.from(when) : <String, dynamic>{}, node));
                }
              }
            }
            npcRules[e.key.toString()] = rules;
          }
        }
      }
      return DialogueDb(speakers: speakers, nodes: nodes, npcRules: npcRules);
    } catch (e) {
      return DialogueDb.empty('Không đọc được hội thoại: $e');
    }
  }

  /// Chọn đoạn thoại hiện tại của NPC [npcId] theo cờ và nhiệm vụ trong [session].
  String? pickNode(String npcId, GameState session) {
    final rules = npcRules[npcId];
    if (rules == null) return null;
    for (final r in rules) {
      if (_matches(r.when, session) && nodes.containsKey(r.node)) return r.node;
    }
    return null;
  }

  bool _matches(Map<String, dynamic> when, GameState s) {
    final flags = when['flags'];
    if (flags is List) {
      for (final f in flags) {
        if (!s.hasFlag(f.toString())) return false;
      }
    }
    final notFlags = when['notFlags'];
    if (notFlags is List) {
      for (final f in notFlags) {
        if (s.hasFlag(f.toString())) return false;
      }
    }
    final quest = when['quest'];
    if (quest is Map) {
      for (final e in quest.entries) {
        if (s.quests.stateOf(e.key.toString()).name != e.value.toString()) return false;
      }
    }
    return true;
  }
}

/// Chạy một đoạn thoại: giữ câu đang nói, chuyển câu, nhận lựa chọn, báo khi xong.
/// Giao diện (DialogueOverlay) lắng nghe đối tượng này; chữ chạy từng ký tự do giao diện lo.
class DialogueRunner extends ChangeNotifier {
  DialogueRunner(this.session);

  final GameState session;
  DialogueDb db = DialogueDb.empty();

  List<DialogueLine> _lines = const <DialogueLine>[];
  int _index = 0;
  int _serial = 0;
  Completer<void>? _done;

  /// Đang có đoạn thoại hiển thị.
  bool get active => _lines.isNotEmpty;

  DialogueLine? get line => active ? _lines[_index] : null;

  /// Tăng mỗi khi hiện câu mới, để giao diện chạy lại chữ từ đầu.
  int get serial => _serial;

  SpeakerDef? speakerOf(DialogueLine l) => db.speakers[l.who];

  /// Bắt đầu đoạn thoại [nodeId]. Future hoàn thành khi đoạn thoại kết thúc (kể cả khi bị hủy).
  Future<void> start(String nodeId) {
    final lines = db.nodes[nodeId];
    if (lines == null || lines.isEmpty) return Future<void>.value();
    if (active) return _done?.future ?? Future<void>.value();
    _done = Completer<void>();
    _lines = lines;
    _index = 0;
    _showLine();
    return _done!.future;
  }

  /// Hiện nhanh vài câu không nằm trong JSON (ví dụ bảng ghi chép của dân cũ). [who] là mã người nói
  /// trong mục speakers của dialogues.json. Future hoàn thành khi nói xong.
  Future<void> say(String who, List<String> texts) {
    if (texts.isEmpty) return Future<void>.value();
    if (active) return _done?.future ?? Future<void>.value();
    _done = Completer<void>();
    _lines = <DialogueLine>[for (final t in texts) DialogueLine(who: who, face: 'normal', text: t)];
    _index = 0;
    _showLine();
    return _done!.future;
  }

  void _showLine() {
    _serial++;
    final l = _lines[_index];
    session.runActions(l.actions);
    notifyListeners();
  }

  /// Sang câu kế (gọi khi chữ đã chạy hết và câu không có lựa chọn).
  void advance() {
    final l = line;
    if (l == null || l.choices.isNotEmpty) return;
    if (_index + 1 < _lines.length) {
      _index++;
      _showLine();
    } else {
      _finish();
    }
  }

  /// Chọn đáp án thứ [i] của câu đang hiện.
  void choose(int i) {
    final l = line;
    if (l == null || i < 0 || i >= l.choices.length) return;
    final c = l.choices[i];
    session.runActions(c.actions);
    final next = c.next;
    if (next != null) {
      final nl = db.nodes[next];
      if (nl != null && nl.isNotEmpty) {
        _lines = nl;
        _index = 0;
        _showLine();
        return;
      }
    }
    _finish();
  }

  /// Đóng ngay đoạn thoại (dùng khi bỏ qua cảnh phim).
  void cancel() {
    if (active) _finish();
  }

  void _finish() {
    _lines = const <DialogueLine>[];
    _index = 0;
    final d = _done;
    _done = null;
    notifyListeners();
    if (d != null && !d.isCompleted) d.complete();
  }
}
