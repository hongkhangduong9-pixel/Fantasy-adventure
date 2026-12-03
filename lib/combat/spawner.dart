import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';

import '../art/character_art.dart';
import '../config.dart';
import '../game/game_state.dart';
import '../game/player.dart';
import '../world/map_data.dart';
import 'mob.dart';
import 'mob_defs.dart';

/// Một chỗ xuất hiện quái: loại, vị trí, khu.
class _Plan {
  _Plan(this.mobId, this.pos, this.zone);

  final String mobId;
  final Vector2 pos;
  final String zone;
}

class _Respawn {
  _Respawn(this.plan, this.timer);

  final _Plan plan;
  double timer;
}

/// Đặt quái lên map theo bảng [spawnTable] và cho hồi sinh sau khi bị hạ.
/// Vị trí chọn ngẫu nhiên (hạt giống cố định nên mỗi lần chơi giống nhau) trên ô đi được,
/// cách xa chỗ xuất phát, cột dịch chuyển và không ở trong làng (khu an toàn).
class MobSpawner extends Component {
  MobSpawner({
    required this.map,
    required this.session,
    required this.player,
    required this.arts,
  });

  final MapData map;
  final GameState session;
  final Player player;

  /// Bộ ảnh của từng loại quái, khóa theo mã loại.
  final Map<String, CharacterArt> arts;

  final List<Mob> mobs = <Mob>[];
  final List<_Respawn> _respawns = <_Respawn>[];
  final List<_Plan> _initial = <_Plan>[];

  /// Quái đang sống (bản sao, an toàn để duyệt trong lúc có quái bị hạ).
  List<Mob> get alive => mobs.where((m) => m.alive).toList();

  /// Quái sống đầu tiên có thân nằm trong bán kính [r] quanh điểm [p], null nếu không có.
  Mob? mobNear(Vector2 p, double r) {
    for (final m in mobs) {
      if (!m.alive) continue;
      final c = m.center;
      final dx = c.x - p.x;
      final dy = c.y - p.y;
      final rr = r + m.def.hitRadius;
      if (dx * dx + dy * dy <= rr * rr) return m;
    }
    return null;
  }

  @override
  Future<void> onLoad() async {
    final rnd = math.Random(20261202);
    final plans = <_Plan>[];
    spawnTable.forEach((zone, table) {
      table.forEach((mobId, count) {
        for (var i = 0; i < count; i++) {
          final pos = _pickSpot(zone, mobId, rnd, plans);
          if (pos != null) plans.add(_Plan(mobId, pos, zone));
        }
      });
    });
    // Mới tạo quái ở lần update đầu tiên, khi MobSpawner đã gắn vào world và có [parent].
    _initial.addAll(plans);
  }

  /// Chọn một ô hợp lệ trong [zone]; null nếu thử nhiều lần vẫn không có chỗ.
  Vector2? _pickSpot(String zone, String mobId, math.Random rnd, List<_Plan> taken) {
    // hình chữ nhật để bốc thăm: khu 'start' trải khắp map, các khu khác theo rect của khu
    var x0 = 0, y0 = 0, x1 = map.width, y1 = map.height;
    for (final z in map.zones) {
      if (z.id == zone) {
        x0 = z.x0;
        y0 = z.y0;
        x1 = z.x1;
        y1 = z.y1;
      }
    }
    if (x1 <= x0 || y1 <= y0) return null;
    const t = GameConfig.tile;
    for (var attempt = 0; attempt < 400; attempt++) {
      final tx = x0 + rnd.nextInt(x1 - x0);
      final ty = y0 + rnd.nextInt(y1 - y0);
      if (map.zoneAt(tx, ty) != zone) continue;
      if (!_openArea(tx, ty)) continue;
      if ((tx - map.spawnX).abs() < CombatConfig.spawnSafeTiles && (ty - map.spawnY).abs() < CombatConfig.spawnSafeTiles) {
        continue;
      }
      var nearTele = false;
      for (final tp in map.teleporters) {
        if ((tx - tp.x).abs() < CombatConfig.teleporterSafeTiles && (ty - tp.y).abs() < CombatConfig.teleporterSafeTiles) {
          nearTele = true;
          break;
        }
      }
      if (nearTele) continue;
      var crowded = false;
      for (final p in taken) {
        final dx = p.pos.x / t - tx;
        final dy = p.pos.y / t - ty;
        if (dx * dx + dy * dy < 36) {
          crowded = true;
          break;
        }
      }
      if (crowded) continue;
      return Vector2((tx + 0.5) * t, (ty + 1) * t);
    }
    return null;
  }

  /// Ô (tx, ty) và 8 ô quanh nó đều đi được (không chặn quái ngay lúc xuất hiện).
  bool _openArea(int tx, int ty) {
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (map.isBlockedTile(tx + dx, ty + dy)) return false;
      }
    }
    return true;
  }

  void _spawn(_Plan plan) {
    final def = mobDefs[plan.mobId];
    final art = arts[plan.mobId];
    final host = parent;
    if (def == null || art == null || host == null) return;
    final mob = Mob(
      def: def,
      art: art,
      map: map,
      session: session,
      player: player,
      zone: plan.zone,
      home: plan.pos,
      onDied: (m) => _onDied(m, plan),
    );
    mobs.add(mob);
    host.add(mob);
  }

  void _onDied(Mob m, _Plan plan) {
    mobs.remove(m);
    _respawns.add(_Respawn(plan, CombatConfig.mobRespawnTime));
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_initial.isNotEmpty) {
      for (final p in _initial) {
        _spawn(p);
      }
      _initial.clear();
    }
    if (_respawns.isEmpty) return;
    for (final r in List<_Respawn>.of(_respawns)) {
      r.timer -= dt;
      if (r.timer > 0) continue;
      final dx = player.position.x - r.plan.pos.x;
      final dy = player.position.y - r.plan.pos.y;
      if (dx * dx + dy * dy < CombatConfig.mobRespawnClear * CombatConfig.mobRespawnClear) {
        r.timer = 5; // Toàn còn ở gần: thử lại sau, không để quái hiện ra trước mặt
        continue;
      }
      _respawns.remove(r);
      _spawn(r.plan);
    }
  }
}
