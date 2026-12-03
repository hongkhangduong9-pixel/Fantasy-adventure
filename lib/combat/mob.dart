import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../art/character_art.dart';
import '../config.dart';
import '../game/game_state.dart';
import '../game/player.dart';
import '../world/map_data.dart';
import 'combat_events.dart';
import 'effects.dart';
import 'mob_defs.dart';

enum MobState { wander, chase, windup, recover, dying }

/// Một con quái (xác thú bị Lôi Ngư điều khiển). Trí tuệ đơn giản:
/// đi lang thang quanh chỗ xuất hiện, thấy Toàn thì đuổi, vào tầm thì báo hiệu đòn rồi lao tới.
/// Máu lưu theo tỉ lệ để đổi cấp thế giới là quái ngoài map đổi theo ngay (spec 6.2).
class Mob extends PositionComponent {
  Mob({
    required this.def,
    required this.art,
    required this.map,
    required this.session,
    required this.player,
    required this.zone,
    required this.home,
    required this.onDied,
  }) : super(
          position: home.clone(),
          size: Vector2(def.height * 1.3, def.height),
          anchor: Anchor.bottomCenter,
        ) {
    priority = position.y.round();
  }

  final MobDef def;
  final CharacterArt art;
  final MapData map;
  final GameState session;
  final Player player;

  /// Khu nơi quái xuất hiện (`start`, `dry`, `quarry`, `swamp`).
  final String zone;

  /// Chỗ xuất hiện, quái chỉ đi quanh đây.
  final Vector2 home;

  /// Báo cho bộ sinh quái khi quái bị hạ để hẹn giờ hồi sinh.
  final void Function(Mob mob) onDied;

  static final math.Random _rnd = math.Random();

  MobState state = MobState.wander;
  double hpFrac = 1;

  double _stateT = 0;
  double _stun = 0;
  double _flash = 0;
  double _charged = 0;
  double _animT = 0;
  double _hoverT = 0;
  double _deadT = 0;
  double _wanderT = 0;
  bool _facingLeft = false;
  bool _moving = false;
  bool _active = true;
  final Vector2 _knock = Vector2.zero();
  final Vector2 _wanderDir = Vector2.zero();

  static final TextPainter _bang = TextPainter(
    text: const TextSpan(
      text: '!',
      style: TextStyle(color: ui.Color(0xFFFF4040), fontSize: 10, fontWeight: ui.FontWeight.bold),
    ),
    textDirection: ui.TextDirection.ltr,
  )..layout();

  bool get alive => state != MobState.dying;

  /// Đang mang điện dương do Hút (Gọi sét đánh mạnh hơn).
  bool get charged => _charged > 0;

  double get maxHp => def.hp * session.progress.mobHpMult;

  /// Điểm giữa thân (tọa độ thế giới) để tính trúng đòn.
  Vector2 get center => Vector2(position.x, position.y - def.height * 0.45 - (def.flying ? 8 : 0));

  // ---------------------------------------------------------------- nhận đòn

  /// Mang điện dương trong [seconds] giây.
  void applyCharge(double seconds) {
    if (!alive) return;
    _charged = math.max(_charged, seconds);
  }

  /// Giữ quái đứng yên [seconds] giây (Gọi sét "hút electron dưới chân" nên mục tiêu khựng lại).
  void freeze(double seconds) {
    if (!alive) return;
    if (seconds > _stun) _stun = seconds;
    if (state == MobState.windup) state = MobState.chase;
  }

  /// Kéo quái về phía [towards] một đoạn (Hút).
  void pull(Vector2 towards, double force) {
    if (!alive) return;
    final d = towards - position;
    final len = d.length;
    if (len < 1) return;
    _knock.setValues(d.x / len * force * 6, d.y / len * force * 6);
  }

  /// Nhận [amount] sát thương. [knockDir] là hướng đẩy lùi (không cần chuẩn hóa).
  void takeDamage(double amount, {Vector2? knockDir, double knockForce = 0, double stun = CombatConfig.mobHurtStun}) {
    if (!alive) return;
    hpFrac -= amount / maxHp;
    _flash = 0.12;
    if (stun > _stun) _stun = stun;
    if (state == MobState.windup) state = MobState.chase; // bị đánh trúng thì đòn báo hiệu bị gián đoạn
    if (knockDir != null && knockForce > 0) {
      final len = knockDir.length;
      if (len > 0.001) _knock.setValues(knockDir.x / len * knockForce, knockDir.y / len * knockForce);
    }
    parent?.add(DamageText(center + Vector2(0, -6), amount.round().toString()));
    if (hpFrac <= 0) _die();
  }

  void _die() {
    state = MobState.dying;
    _deadT = 0;
    _knock.setZero();
    _dropLoot();
    final gain = (CombatConfig.expMob * session.progress.rewardMult).round();
    parent?.add(DamageText(center + Vector2(0, -14), '+$gain EXP', color: const ui.Color(0xFF7EF3FF)));
    session.progress.addExp(CombatConfig.expMob, scaled: true);
    if (def.id == 'xac_chim') session.skills.recordBirdKill();
    session.combat.emitKill(KillInfo(mobId: def.id, zone: zone, flying: def.flying));
    onDied(this);
  }

  /// Vật rơi: theo bảng của loại quái, nhân hệ số cấp thế giới. Ở khu có Tàn dư năng lực,
  /// quái đầu tiên chắc chắn rơi (cho tới khi nhặt được), các lần sau theo xác suất.
  void _dropLoot() {
    final host = parent;
    if (host == null) return;
    final reward = session.progress.rewardMult;
    var i = 0;
    void drop(String id, int n) {
      final off = Vector2((i % 3 - 1) * 9.0, (i ~/ 3) * 5.0 + 2);
      host.add(DropItem(
        at: position + off,
        itemId: id,
        count: n,
        session: session,
        getPlayerFoot: () => player.position,
        zone: zone,
      ));
      i++;
    }

    for (final d in def.drops) {
      if (_rnd.nextDouble() < math.min(1.0, d.chance * reward)) {
        drop(d.item, d.min + _rnd.nextInt(d.max - d.min + 1));
      }
    }
    if (remnantDropZones.contains(zone)) {
      final first = !session.skills.remnantZones.contains(zone);
      if (first || _rnd.nextDouble() < math.min(1.0, remnantChance * reward)) drop('remnant', 1);
    }
  }

  // ---------------------------------------------------------------- hành vi

  @override
  void update(double dt) {
    super.update(dt);
    if (state == MobState.dying) {
      _deadT += dt;
      if (_deadT >= CombatConfig.mobDieTime + CombatConfig.mobFadeTime) removeFromParent();
      return;
    }

    final dx = player.position.x - position.x;
    final dy = player.position.y - position.y;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist > CombatConfig.mobActiveRadius) {
      _active = false;
      return;
    }
    _active = true;
    _animT += dt;
    _hoverT += dt;
    if (_flash > 0) _flash -= dt;
    if (_charged > 0) _charged -= dt;

    // đẩy lùi do bị đánh hoặc bị kéo
    if (_knock.length2 > 4) {
      _step(_knock.x * dt, _knock.y * dt);
      _knock.scale(math.exp(-9 * dt));
    } else {
      _knock.setZero();
    }
    if (_stun > 0) {
      _stun -= dt;
      _moving = false;
      _sortY();
      return;
    }

    // đang nói chuyện hoặc xem cảnh phim thì quái không tấn công (Toàn không điều khiển được)
    final targetable = session.hp.value > 0 && !session.controlsLocked && !_isVillage(player.position.x, player.position.y);
    final homeDx = home.x - position.x;
    final homeDy = home.y - position.y;
    final homeDist = math.sqrt(homeDx * homeDx + homeDy * homeDy);
    _moving = false;

    switch (state) {
      case MobState.wander:
        if (targetable && dist < def.aggro) {
          state = MobState.chase;
          break;
        }
        _wanderT -= dt;
        if (_wanderT <= 0) {
          _wanderT = 1.2 + _rnd.nextDouble() * 2.2;
          if (_rnd.nextDouble() < 0.4) {
            _wanderDir.setZero();
          } else {
            final a = _rnd.nextDouble() * math.pi * 2;
            _wanderDir.setValues(math.cos(a), math.sin(a));
          }
        }
        if (homeDist > 90) _wanderDir.setValues(homeDx / homeDist, homeDy / homeDist);
        if (_wanderDir.length2 > 0.01) {
          _moving = true;
          final ws = def.speed * 0.35 * dt;
          _step(_wanderDir.x * ws, _wanderDir.y * ws);
          if (_wanderDir.x.abs() > 0.2) _facingLeft = _wanderDir.x < 0;
        }
      case MobState.chase:
        if (!targetable || dist > def.aggro * 1.7 || homeDist > 260) {
          state = MobState.wander;
          break;
        }
        if (dx.abs() > 1) _facingLeft = dx < 0;
        if (dist <= def.attackRange) {
          state = MobState.windup;
          _stateT = def.windup;
          break;
        }
        _moving = true;
        final cs = def.speed * dt / math.max(dist, 0.001);
        _step(dx * cs, dy * cs);
      case MobState.windup:
        _stateT -= dt;
        if (dx.abs() > 1) _facingLeft = dx < 0;
        if (_stateT <= 0) _strike(dx, dy, dist);
      case MobState.recover:
        _stateT -= dt;
        if (_stateT <= 0) state = MobState.chase;
      case MobState.dying:
        break;
    }
    _sortY();
  }

  /// Ra đòn: lao về phía Toàn, trúng nếu Toàn còn trong tầm (và không đang bay hay bất tử).
  void _strike(double dx, double dy, double dist) {
    final len = math.max(dist, 0.001);
    _knock.setValues(dx / len * def.lunge, dy / len * def.lunge);
    if (dist <= def.attackRange + 10) {
      player.takeHit(def.damage * session.progress.mobDamageMult, position);
    }
    state = MobState.recover;
    _stateT = def.cooldown;
  }

  void _sortY() {
    final p = position.y.round();
    if (p != priority) priority = p;
  }

  // ---------------------------------------------------------------- di chuyển

  bool _isVillage(double x, double y) => map.zoneAt((x / GameConfig.tile).floor(), ((y - 1) / GameConfig.tile).floor()) == 'village';

  double _clampD(double v, double lo, double hi) => v < lo ? lo : (v > hi ? hi : v);

  /// Đi theo từng trục để trượt dọc tường. Quái bay không bị cây đá chặn; không ai vào làng (khu an toàn).
  void _step(double mx, double my) {
    final nx = position.x + mx;
    final ny = position.y + my;
    if (def.flying) {
      final fx = _clampD(nx, 8, map.worldWidth - 8);
      final fy = _clampD(ny, 16, map.worldHeight - 4);
      if (!_isVillage(fx, fy)) {
        position.x = fx;
        position.y = fy;
      }
      return;
    }
    if (!_blocked(nx, position.y)) position.x = nx;
    if (!_blocked(position.x, ny)) position.y = ny;
  }

  bool _blocked(double x, double y) => map.feetBlocked(x, y) || _isVillage(x, y);

  // ---------------------------------------------------------------- vẽ

  ui.Image? _frame() {
    if (!art.hasArt) return null;
    if (state == MobState.dying) {
      final f = art.anim('die');
      if (f.isEmpty) return null;
      final idx = math.min(f.length - 1, (_deadT / (CombatConfig.mobDieTime / f.length)).floor());
      return f[idx];
    }
    if (state == MobState.windup && def.attackArt) {
      final f = art.anim('attack');
      if (f.isNotEmpty) {
        final prog = 1 - _stateT / def.windup;
        return f[(prog > 0.6 && f.length > 1) ? 1 : 0];
      }
    }
    final w = art.anim('walk');
    if (w.isEmpty) return null;
    if (!_moving && !def.flying) return w.first;
    return w[(_animT / 0.14).floor() % w.length];
  }

  @override
  void render(ui.Canvas canvas) {
    if (!_active && state != MobState.dying) return;
    var alpha = 1.0;
    if (state == MobState.dying && _deadT > CombatConfig.mobDieTime) {
      alpha = 1 - (_deadT - CombatConfig.mobDieTime) / CombatConfig.mobFadeTime;
    }
    alpha = alpha.clamp(0.0, 1.0).toDouble();
    final lift = def.flying && alive ? 10 + math.sin(_hoverT * 4) * 2 : 0.0;

    // bóng dưới chân
    canvas.drawOval(
      ui.Rect.fromCenter(center: ui.Offset(size.x / 2, size.y - 1), width: size.x * 0.75, height: 4),
      ui.Paint()..color = ui.Color.fromRGBO(0, 0, 0, 0.3 * alpha),
    );

    final image = _frame();
    final windup = state == MobState.windup;
    final pulse = windup ? (math.sin(_animT * 30) * 0.5 + 0.5) : 0.0;

    if (image == null) {
      // thiếu ảnh: khối màu để vẫn thấy quái (không crash)
      canvas.drawRect(
        ui.Rect.fromLTWH(size.x * 0.2, size.y - def.height - lift, size.x * 0.6, def.height),
        ui.Paint()..color = ui.Color.fromRGBO(200, 60, 60, alpha),
      );
    } else {
      var w = image.width * art.scale;
      var h = image.height * art.scale;
      // báo hiệu đòn: hơi nén lại như chuẩn bị bật
      if (windup) {
        w *= 1.0 + 0.08 * pulse;
        h *= 1.0 - 0.1 * pulse;
      }
      final src = ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
      final dst = ui.Rect.fromLTWH((size.x - w) / 2, size.y - h - lift, w, h);
      final paint = ui.Paint()
        ..filterQuality = GameConfig.pngFilter
        ..isAntiAlias = false
        ..color = ui.Color.fromRGBO(255, 255, 255, alpha);
      if (_flash > 0) {
        paint.colorFilter = const ui.ColorFilter.mode(ui.Color(0xFFFFFFFF), ui.BlendMode.srcATop);
      } else if (windup) {
        paint.colorFilter = ui.ColorFilter.mode(ui.Color.fromRGBO(255, 80, 80, 0.25 + 0.3 * pulse), ui.BlendMode.srcATop);
      }
      if (_facingLeft) {
        canvas.save();
        canvas.translate(size.x, 0);
        canvas.scale(-1, 1);
        canvas.drawImageRect(image, src, dst, paint);
        canvas.restore();
      } else {
        canvas.drawImageRect(image, src, dst, paint);
      }
    }

    if (!alive) return;

    // mang điện dương: vòng vàng nhấp nháy quanh thân
    if (_charged > 0) {
      canvas.drawCircle(
        ui.Offset(size.x / 2, size.y - def.height * 0.5 - lift),
        def.height * 0.55 + math.sin(_animT * 8),
        ui.Paint()
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = const ui.Color(0xCCFFE36A),
      );
    }
    // dấu "!" báo sắp ra đòn
    if (windup) {
      _bang.paint(canvas, ui.Offset(size.x / 2 - _bang.width / 2, size.y - def.height - lift - _bang.height - 2));
    }
    // thanh máu chỉ hiện khi đã bị thương
    if (hpFrac < 1) {
      const bw = 18.0;
      final bx = size.x / 2 - bw / 2;
      final by = size.y - def.height - lift - (windup ? 14 : 5);
      canvas.drawRect(ui.Rect.fromLTWH(bx - 0.5, by - 0.5, bw + 1, 3), ui.Paint()..color = const ui.Color(0xCC0B0E1A));
      canvas.drawRect(
        ui.Rect.fromLTWH(bx, by, bw * hpFrac.clamp(0.0, 1.0).toDouble(), 2),
        ui.Paint()..color = const ui.Color(0xFFE84855),
      );
    }
  }
}
