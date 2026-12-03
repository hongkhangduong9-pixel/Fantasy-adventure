import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';

import '../config.dart';
import '../crafting/recipes.dart';
import '../game/game_state.dart';
import '../game/gameplay.dart';
import 'map_data.dart';
import 'map_objects.dart';
import 'world_atlas.dart';

const double _tile = GameConfig.tile;

/// Đổi hình của vật thể khi chạy và chỉnh lại kích thước theo hình mới.
void _setSprite(MapObject o, String name) {
  if (o.spriteName == name) return;
  o.spriteName = name;
  final r = WorldAtlas.rect(name);
  if (r != null) o.size = Vector2(r.width / WorldAtlas.ppu, r.height / WorldAtlas.ppu);
}

/// Các ô chân của vật thể [d].
Iterable<(int, int)> _footCells(MapObjectData d) sync* {
  for (var dy = 0; dy < d.h; dy++) {
    for (var dx = 0; dx < d.w; dx++) {
      yield (d.x + dx, d.y + dy);
    }
  }
}

/// Cây chặt được bằng Rìu: 3 cú, ra Gỗ x2-3, đôi khi Nhựa cây hoặc Quả điện. Mọc lại sau 5 phút chơi.
class ChoppableTree extends MapObject with Interactable {
  ChoppableTree(super.data);

  int _hits = 0;
  double _cool = 0;
  double _shake = 0;
  bool _down = false;

  @override
  Vector2 get interactPoint => Vector2(data.footX, data.footY - _tile / 2);

  @override
  bool get canInteract => !_down;

  @override
  bool get yieldsToCombat => true;

  @override
  String get interactLabel => 'Chặt cây ($_hits/${CraftConfig.chopHits})';

  @override
  void interact(GameState session) {
    if (_cool > 0) return;
    if (session.inventory.countOf('axe') <= 0) {
      session.showToast('Cần Rìu để chặt cây. Chế Rìu ở Bàn thủ công trong làng.');
      return;
    }
    if (!session.inventory.canFit('wood', 3)) {
      session.showToast('Túi đồ đã đầy');
      return;
    }
    if (!Gameplay.spendStamina(CraftConfig.chopStamina)) return;
    _cool = CraftConfig.hitCooldown;
    _shake = 0.25;
    _hits++;
    if (_hits < CraftConfig.chopHits) return;
    _hits = 0;
    Gameplay.state.chopped[data.id] = Gameplay.session.playTime;
    final wood = 2 + Gameplay.rng.nextInt(2);
    final parts = <String>['Gỗ x$wood'];
    session.inventory.add('wood', wood);
    if (Gameplay.rng.nextDouble() < 0.25 && session.inventory.canFit('sap', 1)) {
      session.inventory.add('sap', 1);
      parts.add('Nhựa cây');
    }
    if (Gameplay.rng.nextDouble() < 0.15 && session.inventory.canFit('fruit', 1)) {
      session.inventory.add('fruit', 1);
      parts.add('Quả điện');
    }
    session.showToast('Nhận ${parts.join(', ')}');
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_cool > 0) _cool -= dt;
    if (_shake > 0) _shake -= dt;
    final t = Gameplay.state.chopped[data.id];
    var down = t != null;
    if (t != null && Gameplay.session.playTime - t >= CraftConfig.regrowSeconds) {
      Gameplay.state.chopped.remove(data.id);
      down = false;
      _hits = 0;
    }
    if (down != _down) {
      _down = down;
      _setSprite(this, down ? 'prop_tree_stump' : data.type);
    }
  }

  @override
  void render(ui.Canvas canvas) {
    if (_shake > 0) {
      canvas.save();
      canvas.translate(math.sin(_shake * 70) * 1.4, 0);
      super.render(canvas);
      canvas.restore();
    } else {
      super.render(canvas);
    }
  }
}

/// Đá và quặng đồng đào được bằng Cuốc: đá 3 cú, quặng 4 cú. Đào xong chỉ còn đống sỏi (đi qua được),
/// mọc lại sau 5 phút chơi khi Toàn không đứng ở đó.
class MineableRock extends MapObject with Interactable {
  MineableRock(super.data);

  int _hits = 0;
  double _cool = 0;
  double _shake = 0;
  bool _down = false;

  bool get _isOre => data.type == 'ore_copper_glow';

  @override
  Vector2 get interactPoint => Vector2(data.footX, data.footY - _tile / 2);

  @override
  bool get canInteract => !_down;

  @override
  bool get yieldsToCombat => true;

  @override
  String get interactLabel => _isOre ? 'Đào quặng ($_hits/${CraftConfig.mineHitsOre})' : 'Đào đá ($_hits/${CraftConfig.mineHitsRock})';

  @override
  void interact(GameState session) {
    if (_cool > 0) return;
    if (session.inventory.countOf('pickaxe') <= 0) {
      session.showToast('Cần Cuốc để đào. Chế Cuốc ở Bàn thủ công trong làng.');
      return;
    }
    if (!session.inventory.canFit('stone', 3) || !session.inventory.canFit('copper_ore', 3)) {
      session.showToast('Túi đồ đã đầy');
      return;
    }
    if (!Gameplay.spendStamina(CraftConfig.mineStamina)) return;
    _cool = CraftConfig.hitCooldown;
    _shake = 0.25;
    _hits++;
    if (_hits < (_isOre ? CraftConfig.mineHitsOre : CraftConfig.mineHitsRock)) return;
    _hits = 0;
    Gameplay.state.mined[data.id] = Gameplay.session.playTime;
    final parts = <String>[];
    if (_isOre) {
      final n = 2 + Gameplay.rng.nextInt(2);
      session.inventory.add('copper_ore', n);
      parts.add('Quặng đồng x$n');
      if (Gameplay.rng.nextDouble() < 0.4) {
        session.inventory.add('stone', 1);
        parts.add('Đá');
      }
    } else {
      final n = 2 + Gameplay.rng.nextInt(2);
      session.inventory.add('stone', n);
      parts.add('Đá x$n');
      if (Gameplay.rng.nextDouble() < 0.15) {
        session.inventory.add('copper_ore', 1);
        parts.add('Quặng đồng');
      }
    }
    session.showToast('Nhận ${parts.join(', ')}');
  }

  /// Toàn có đang đứng trên (hoặc sát) chân tảng đá không: lúc đó chưa cho đá mọc lại.
  bool _playerOnFoot() {
    for (final (x, y) in _footCells(data)) {
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          if (Gameplay.playerInTile(x + dx, y + dy)) return true;
        }
      }
    }
    return false;
  }

  void _setFootSolid(bool solid) {
    for (final (x, y) in _footCells(data)) {
      Gameplay.setSolid(x, y, solid);
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_cool > 0) _cool -= dt;
    if (_shake > 0) _shake -= dt;
    final t = Gameplay.state.mined[data.id];
    var down = t != null;
    if (t != null && Gameplay.session.playTime - t >= CraftConfig.regrowSeconds && !_playerOnFoot()) {
      Gameplay.state.mined.remove(data.id);
      down = false;
      _hits = 0;
    }
    if (down != _down) {
      _down = down;
      _setFootSolid(!down);
      _setSprite(this, down ? 'rock_pebbles_tiny' : data.type);
    }
  }

  @override
  void render(ui.Canvas canvas) {
    if (_shake > 0) {
      canvas.save();
      canvas.translate(math.sin(_shake * 70) * 1.4, 0);
      super.render(canvas);
      canvas.restore();
    } else {
      super.render(canvas);
    }
  }
}

/// Bàn thủ công, lò rèn, bếp lửa: chạm để mở bảng chế tạo.
class StationObject extends MapObject with Interactable {
  StationObject(super.data, this.station);

  final CraftStation station;

  @override
  Vector2 get interactPoint => Vector2(data.footX, data.footY + 4);

  @override
  String get interactLabel => switch (station) {
        CraftStation.workbench => 'Dùng bàn thủ công',
        CraftStation.forge => 'Dùng lò rèn Ampe',
        CraftStation.stove => 'Nấu ăn hoặc nghỉ ở lửa trại',
      };

  @override
  void interact(GameState session) => Gameplay.openCraft(station);
}

/// Cây đèn đường của làng: sáng lên khi xong nhiệm vụ của Bé Tụ.
class LampObject extends MapObject {
  LampObject(super.data);

  double _t = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
  }

  @override
  void render(ui.Canvas canvas) {
    super.render(canvas);
    if (!Gameplay.session.hasFlag('lamp_lit')) return;
    final c = ui.Offset(size.x * 0.75, size.y * 0.36);
    final pulse = 1 + math.sin(_t * 3) * 0.06;
    canvas.drawCircle(
      c,
      16 * pulse,
      ui.Paint()
        ..color = const ui.Color(0x55FFE36A)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 7),
    );
  }
}

