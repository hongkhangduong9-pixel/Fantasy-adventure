import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';

import '../config.dart';
import '../game/game_state.dart';
import '../game/gameplay.dart';
import '../game/items.dart';
import '../puzzles/key_lock.dart';
import 'map_data.dart';
import 'map_objects.dart';
import 'world_atlas.dart';

const double _tile = GameConfig.tile;

/// Trụ điện mở bảng câu đố.
class TerminalObject extends MapObject with Interactable {
  TerminalObject(super.data, this.puzzleId);

  final String puzzleId;
  double _t = 0;

  bool get _solved => Gameplay.state.solved.contains(puzzleId);

  @override
  Vector2 get interactPoint => Vector2(data.footX, data.footY + 2);

  @override
  String get interactLabel => _solved ? 'Trụ đã kích hoạt' : 'Xem trụ điện';

  @override
  void interact(GameState session) {
    if (_solved) {
      session.showToast('Trụ đã kích hoạt. Tìm rương gần đây.');
      return;
    }
    Gameplay.openPuzzle(puzzleId);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
  }

  @override
  void render(ui.Canvas canvas) {
    super.render(canvas);
    if (!_solved) return;
    final c = ui.Offset(size.x * 0.5, size.y * 0.3);
    canvas.drawCircle(
      c,
      15 + math.sin(_t * 4) * 2,
      ui.Paint()
        ..color = const ui.Color(0x667EF3FF)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 6),
    );
  }
}

/// Rương / thùng: mở thẳng, hoặc bị khóa bằng câu đố, chìa khóa hay mật khẩu (trường "needs" trong dữ liệu map).
class ChestObject extends MapObject with Interactable {
  ChestObject(super.data, this.spec)
      : id = spec['id'] as String,
        needs = (spec['needs'] as String?) ?? '';

  final Map<String, dynamic> spec;
  final String id;
  final String needs;

  bool get _open => Gameplay.state.opened.contains(id);

  String get _name => (spec['name'] as String?) ?? 'Rương';

  @override
  Vector2 get interactPoint => Vector2(data.footX, data.footY - 6);

  @override
  bool get canInteract => !_open;

  @override
  String get interactLabel => 'Mở $_name';

  List<MapEntry<String, int>> get _loot => [
        for (final e in (spec['loot'] as List<dynamic>? ?? const <dynamic>[]))
          MapEntry((e as List<dynamic>)[0] as String, e[1] as int),
      ];

  @override
  void interact(GameState session) {
    for (final e in _loot) {
      if (!session.inventory.canFit(e.key, e.value)) {
        session.showToast('Túi đồ đã đầy');
        return;
      }
    }
    if (needs.startsWith('puzzle:')) {
      if (!Gameplay.state.solved.contains(needs.substring(7))) {
        session.showToast('Bị khóa bằng cơ quan. Giải câu đố gần đây trước.');
        return;
      }
    } else if (needs.startsWith('code:')) {
      final pid = needs.substring(5);
      if (!Gameplay.state.solved.contains(pid)) {
        Gameplay.openPuzzle(pid);
        return;
      }
    } else if (needs == 'key') {
      if (!const KeyLockPuzzle().tryOpen()) return;
    }
    Gameplay.state.opened.add(id);
    final parts = <String>[];
    for (final e in _loot) {
      session.inventory.add(e.key, e.value);
      parts.add('${itemDefs[e.key]?.name ?? e.key} x${e.value}');
    }
    session.showToast('Nhận ${parts.join(', ')}');
    Gameplay.state.changed();
  }

  @override
  void render(ui.Canvas canvas) {
    if (!_open) {
      super.render(canvas);
      return;
    }
    canvas.saveLayer(ui.Rect.fromLTWH(0, 0, size.x, size.y), ui.Paint()..color = const ui.Color(0x88FFFFFF));
    super.render(canvas);
    canvas.restore();
  }
}

/// Bảng ghi chép của dân cũ: đọc để lấy manh mối cho mật khẩu.
class NoteObject extends MapObject with Interactable {
  NoteObject(super.data, this.spec);

  final Map<String, dynamic> spec;

  @override
  Vector2 get interactPoint => Vector2(data.footX, data.footY - 6);

  @override
  String get interactLabel => 'Đọc ghi chép';

  @override
  void interact(GameState session) {
    final title = (spec['title'] as String?) ?? 'Ghi chép';
    final text = (spec['text'] as String?) ?? '...';
    Gameplay.say('note', ['$title\n$text']);
  }
}

/// Tấm cơ quan dưới sàn: sáng lên khi khối gỗ nằm trên nó (câu đố đẩy khối).
class PlateObject extends MapObject {
  PlateObject(super.data, this.puzzleId) {
    priority = data.footY.round() - 40; // nằm dưới chân mọi thứ cùng hàng
  }

  final String puzzleId;

  @override
  void render(ui.Canvas canvas) {
    super.render(canvas);
    final solved = Gameplay.state.solved.contains(puzzleId);
    final r = ui.Rect.fromCenter(center: ui.Offset(size.x / 2, size.y - 6), width: 14, height: 8);
    canvas.drawOval(
      r,
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = solved ? const ui.Color(0xFFFFE36A) : const ui.Color(0xAA7EF3FF),
    );
  }
}

/// Khối gỗ đẩy từng ô bằng phép Đẩy (cần đứng sát, đẩy theo hướng từ Toàn tới khối). Đẩy lên tấm cơ quan là giải xong.
/// Bị kẹt thì thử đẩy 3 lần thất bại sẽ tự về chỗ cũ.
class PushBlockObject extends MapObject with Interactable {
  PushBlockObject(super.data, this.puzzleId) {
    final saved = Gameplay.state.blockCell[puzzleId];
    _cx = saved != null ? saved[0] : data.x;
    _cy = saved != null ? saved[1] : data.y;
    _place();
  }

  final String puzzleId;
  late int _cx;
  late int _cy;
  int _fails = 0;

  // hoạt ảnh trượt
  double _slide = 0;
  int _sx = 0;
  int _sy = 0;

  static const double _slideTime = 0.18;

  bool get _solved => Gameplay.state.solved.contains(puzzleId);

  void _place() {
    position = Vector2((_cx + 0.5) * _tile, (_cy + 1) * _tile);
    priority = position.y.round();
  }

  @override
  Vector2 get interactPoint => Vector2((_cx + 0.5) * _tile, (_cy + 0.5) * _tile);

  @override
  bool get canInteract => !_solved;

  @override
  String get interactLabel => 'Đẩy khối gỗ';

  @override
  void interact(GameState session) {
    final p = Gameplay.player;
    final map = Gameplay.map;
    if (p == null || map == null || _slide > 0) return;
    final dx = (_cx + 0.5) * _tile - p.position.x;
    final dy = (_cy + 0.5) * _tile - (p.position.y - 6);
    var sx = 0;
    var sy = 0;
    if (dx.abs() > dy.abs()) {
      sx = dx > 0 ? 1 : -1;
    } else {
      sy = dy > 0 ? 1 : -1;
    }
    final nx = _cx + sx;
    final ny = _cy + sy;
    if (map.isBlockedTile(nx, ny)) {
      _fails++;
      if (_fails >= 3) {
        _reset();
        session.showToast('Khối bị kẹt, đã trở về chỗ cũ');
      } else {
        session.showToast('Phía sau khối bị chặn, không đẩy được');
      }
      return;
    }
    if (!Gameplay.useSkill('day')) return;
    _fails = 0;
    Gameplay.setSolid(_cx, _cy, false);
    Gameplay.setSolid(nx, ny, true);
    _cx = nx;
    _cy = ny;
    Gameplay.state.blockCell[puzzleId] = [nx, ny];
    _sx = sx;
    _sy = sy;
    _slide = _slideTime;
    _place();
    final plate = Gameplay.data.plates[puzzleId];
    if (plate != null && plate['x'] == nx && plate['y'] == ny) {
      Gameplay.markSolved(puzzleId, message: 'Khối khớp vào tấm cơ quan! Có gì đó vừa mở ra gần đây.');
    }
  }

  void _reset() {
    Gameplay.setSolid(_cx, _cy, false);
    _cx = data.x;
    _cy = data.y;
    Gameplay.setSolid(_cx, _cy, true);
    Gameplay.state.blockCell.remove(puzzleId);
    _fails = 0;
    _place();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_slide > 0) _slide = math.max(0, _slide - dt);
  }

  @override
  void render(ui.Canvas canvas) {
    if (_slide > 0) {
      final k = _slide / _slideTime * _tile;
      canvas.save();
      canvas.translate(-_sx * k, -_sy * k);
      super.render(canvas);
      canvas.restore();
    } else {
      super.render(canvas);
    }
  }
}

