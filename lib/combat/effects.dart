import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../game/game_state.dart';
import '../game/items.dart';
import '../world/world_atlas.dart';
import '../config.dart';

/// Hiệu ứng làm bằng code (spec mục 7): tia sét zigzag, hạt electron, vòng điện, số sát thương, vật rơi.
/// Tất cả là Component nằm trong world, tự xóa khi hết thời gian.

const int _effectPriority = 900000;

/// Số sát thương bay lên rồi mờ dần.
class DamageText extends PositionComponent {
  DamageText(Vector2 at, String text, {ui.Color color = const ui.Color(0xFFFFFFFF)})
      : _painter = TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              color: color,
              fontSize: 7,
              fontWeight: ui.FontWeight.bold,
              shadows: const [ui.Shadow(color: ui.Color(0xFF000000), blurRadius: 1.5)],
            ),
          ),
          textDirection: ui.TextDirection.ltr,
        ),
        super(position: at.clone(), priority: _effectPriority + 5) {
    _painter.layout();
  }

  final TextPainter _painter;
  double _t = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    position.y -= 16 * dt;
    if (_t >= 0.8) removeFromParent();
  }

  @override
  void render(ui.Canvas canvas) {
    final a = (1 - (_t / 0.8)).clamp(0.0, 1.0).toDouble();
    canvas.saveLayer(null, ui.Paint()..color = ui.Color.fromRGBO(255, 255, 255, a));
    _painter.paint(canvas, ui.Offset(-_painter.width / 2, -_painter.height));
    canvas.restore();
  }
}

/// Tia sét zigzag từ trời đánh xuống [at] (Gọi sét), kèm vòng sáng dưới đất.
class LightningStrike extends PositionComponent {
  LightningStrike(Vector2 at, {this.radius = 34})
      : super(position: at.clone(), priority: _effectPriority + 3) {
    final rnd = math.Random();
    const segs = 9;
    const top = -150.0;
    var x = (rnd.nextDouble() - 0.5) * 24;
    for (var i = 0; i <= segs; i++) {
      final y = top + (0 - top) * i / segs;
      _pts.add(ui.Offset(i == segs ? 0.0 : x, y));
      x += (rnd.nextDouble() - 0.5) * 30;
    }
  }

  final double radius;
  final List<ui.Offset> _pts = <ui.Offset>[];
  double _t = 0;
  static const double _life = 0.4;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (_t >= _life) removeFromParent();
  }

  @override
  void render(ui.Canvas canvas) {
    final k = 1 - _t / _life;
    final flicker = (_t * 40).floor().isEven ? 1.0 : 0.6;
    final path = ui.Path()..moveTo(_pts.first.dx, _pts.first.dy);
    for (final p in _pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    final glow = ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 7 * k + 2
      ..strokeJoin = ui.StrokeJoin.round
      ..color = ui.Color.fromRGBO(54, 215, 255, 0.45 * k * flicker);
    final core = ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 2.4 * k + 0.6
      ..strokeJoin = ui.StrokeJoin.round
      ..color = ui.Color.fromRGBO(255, 255, 255, flicker);
    canvas.drawPath(path, glow);
    canvas.drawPath(path, core);
    final ring = ui.Rect.fromCenter(center: ui.Offset.zero, width: radius * 2 * (1.2 - k * 0.4), height: radius * 1.1 * (1.2 - k * 0.4));
    canvas.drawOval(ring, ui.Paint()..color = ui.Color.fromRGBO(126, 243, 255, 0.35 * k));
    canvas.drawOval(
      ring,
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = ui.Color.fromRGBO(255, 227, 106, k),
    );
  }
}

/// Vòng báo hiệu dưới chân mục tiêu trước khi sét đánh (cho người chơi thấy trước).
class TelegraphRing extends PositionComponent {
  TelegraphRing(Vector2 at, this.radius, this.life, {ui.Color color = const ui.Color(0xFF7EF3FF)})
      : _color = color,
        super(position: at.clone(), priority: _effectPriority - 20);

  final double radius;
  final double life;
  final ui.Color _color;
  double _t = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (_t >= life) removeFromParent();
  }

  @override
  void render(ui.Canvas canvas) {
    final k = (_t / life).clamp(0.0, 1.0).toDouble();
    final rect = ui.Rect.fromCenter(center: ui.Offset.zero, width: radius * 2, height: radius * 1.1);
    canvas.drawOval(rect, ui.Paint()..color = _color.withValues(alpha: 0.12 + 0.2 * k));
    canvas.drawOval(
      rect.deflate(radius * (1 - k) * 0.5),
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = _color.withValues(alpha: 0.9),
    );
  }
}

/// Vòng điện nở ra (Phóng điện, va chạm).
class ShockRing extends PositionComponent {
  ShockRing(Vector2 at, this.maxRadius, {this.life = 0.4})
      : super(position: at.clone(), priority: _effectPriority + 1);

  final double maxRadius;
  final double life;
  double _t = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (_t >= life) removeFromParent();
  }

  @override
  void render(ui.Canvas canvas) {
    final k = (_t / life).clamp(0.0, 1.0).toDouble();
    final r = maxRadius * (0.25 + 0.75 * k);
    final rect = ui.Rect.fromCenter(center: ui.Offset.zero, width: r * 2, height: r * 1.15);
    final fade = 1 - k;
    canvas.drawOval(
      rect,
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 4 * fade + 1
        ..color = ui.Color.fromRGBO(54, 215, 255, 0.5 * fade),
    );
    canvas.drawOval(
      rect,
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = ui.Color.fromRGBO(255, 255, 255, fade),
    );
    final rnd = math.Random((_t * 60).floor());
    final arc = ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = ui.Color.fromRGBO(255, 227, 106, fade);
    for (var i = 0; i < 6; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      canvas.drawLine(
        ui.Offset(math.cos(a) * r, math.sin(a) * r * 0.575),
        ui.Offset(math.cos(a + 0.18) * (r + 5), math.sin(a + 0.18) * (r + 5) * 0.575),
        arc,
      );
    }
  }
}

/// Tia điện zigzag nằm ngang từ [from] theo hướng [dir] dài [length] (Đẩy).
class ZapBeam extends PositionComponent {
  ZapBeam(Vector2 from, Vector2 dir, this.length)
      : _dir = dir.clone(),
        super(position: from.clone(), priority: _effectPriority + 2);

  final Vector2 _dir;
  final double length;
  double _t = 0;
  static const double _life = 0.28;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (_t >= _life) removeFromParent();
  }

  @override
  void render(ui.Canvas canvas) {
    final k = 1 - _t / _life;
    final rnd = math.Random((_t * 50).floor() + 3);
    final nx = -_dir.y;
    final ny = _dir.x;
    for (var pass = 0; pass < 2; pass++) {
      final path = ui.Path()..moveTo(0, 0);
      const segs = 7;
      for (var i = 1; i <= segs; i++) {
        final d = length * i / segs;
        final off = i == segs ? 0.0 : (rnd.nextDouble() - 0.5) * 12 * k;
        path.lineTo(_dir.x * d + nx * off, _dir.y * d + ny * off);
      }
      canvas.drawPath(
        path,
        ui.Paint()
          ..style = ui.PaintingStyle.stroke
          ..strokeJoin = ui.StrokeJoin.round
          ..strokeWidth = pass == 0 ? 5 * k + 1 : 1.6
          ..color = pass == 0 ? ui.Color.fromRGBO(54, 215, 255, 0.5 * k) : ui.Color.fromRGBO(255, 255, 255, 0.9 * k + 0.1),
      );
    }
  }
}

/// Đám hạt electron: bay vào tâm (Hút) hoặc tỏa ra (va chạm).
class SparkBurst extends PositionComponent {
  SparkBurst(Vector2 at, {required this.inward, this.count = 16, this.radius = 50, this.life = 0.5})
      : super(position: at.clone(), priority: _effectPriority + 4) {
    final rnd = math.Random();
    for (var i = 0; i < count; i++) {
      _angle.add(rnd.nextDouble() * math.pi * 2);
      _dist.add(radius * (0.5 + rnd.nextDouble() * 0.6));
      _delay.add(rnd.nextDouble() * life * 0.4);
    }
  }

  final bool inward;
  final int count;
  final double radius;
  final double life;
  final List<double> _angle = <double>[];
  final List<double> _dist = <double>[];
  final List<double> _delay = <double>[];
  double _t = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (_t >= life * 1.4) removeFromParent();
  }

  @override
  void render(ui.Canvas canvas) {
    final yellow = ui.Paint()..color = const ui.Color(0xFFFFE36A);
    final cyan = ui.Paint()..color = const ui.Color(0xFF7EF3FF);
    for (var i = 0; i < count; i++) {
      final k = ((_t - _delay[i]) / life).clamp(0.0, 1.0).toDouble();
      if (k <= 0 || k >= 1) continue;
      final d = inward ? _dist[i] * (1 - k) : _dist[i] * k;
      final x = math.cos(_angle[i]) * d;
      final y = math.sin(_angle[i]) * d * 0.7;
      canvas.drawCircle(ui.Offset(x, y), 1.1 + (1 - k) * 0.6, i.isEven ? yellow : cyan);
    }
  }
}

/// Vật rơi từ quái: nằm trên đất, Toàn đi lại gần là tự nhặt vào túi (Tàn dư năng lực dạy phép).
class DropItem extends PositionComponent {
  DropItem({
    required Vector2 at,
    required this.itemId,
    required this.count,
    required this.session,
    required this.getPlayerFoot,
    this.zone,
  }) : super(position: at.clone(), anchor: Anchor.bottomCenter, priority: at.y.round());

  final String itemId;
  final int count;
  final GameState session;

  /// Chân Toàn hiện tại (tọa độ thế giới), null nếu chưa có.
  final Vector2? Function() getPlayerFoot;

  /// Khu nơi quái rơi vật này (để biết Tàn dư năng lực nhặt ở khu nào).
  final String? zone;

  double _t = 0;
  bool _taken = false;
  double _fullToastCd = 0;

  static final ui.Paint _paint = ui.Paint()
    ..filterQuality = ui.FilterQuality.none
    ..isAntiAlias = false;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (_fullToastCd > 0) _fullToastCd -= dt;
    if (_taken) return;
    if (_t > CombatConfig.dropLife) {
      removeFromParent();
      return;
    }
    final foot = getPlayerFoot();
    if (foot == null || session.hp.value <= 0 || _t < 0.35) return;
    final dx = foot.x - position.x;
    final dy = foot.y - position.y;
    if (dx * dx + dy * dy > CombatConfig.pickupRadius * CombatConfig.pickupRadius) return;
    final left = session.inventory.add(itemId, count);
    if (left == count) {
      if (_fullToastCd <= 0) {
        session.showToast('Túi đồ đã đầy');
        _fullToastCd = 3;
      }
      return;
    }
    _taken = true;
    final name = itemDefs[itemId]?.name ?? itemId;
    session.showToast('Nhặt được $name${count > 1 ? ' x$count' : ''}');
    if (itemId == 'remnant' && zone != null) session.skills.recordRemnant(zone!);
    removeFromParent();
  }

  @override
  void render(ui.Canvas canvas) {
    final image = WorldAtlas.image;
    final src = WorldAtlas.rect(itemDefs[itemId]?.icon ?? '');
    const w = 12.0;
    final bob = -3 - math.sin(_t * 4) * 1.5;
    canvas.drawOval(
      ui.Rect.fromCenter(center: const ui.Offset(0, 0), width: 8, height: 3),
      ui.Paint()..color = const ui.Color(0x55000000),
    );
    if (image == null || src == null) {
      canvas.drawCircle(ui.Offset(0, bob - 4), 3, ui.Paint()..color = const ui.Color(0xFFFFE36A));
      return;
    }
    final h = w * src.height / src.width;
    canvas.drawImageRect(image, src, ui.Rect.fromLTWH(-w / 2, bob - h, w, h), _paint);
    if (itemId == 'remnant') {
      canvas.drawCircle(
        ui.Offset(0, bob - h / 2),
        8 + math.sin(_t * 6),
        ui.Paint()
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = const ui.Color(0x887EF3FF),
      );
    }
  }
}
