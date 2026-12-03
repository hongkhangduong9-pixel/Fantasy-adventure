import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';

import '../config.dart';
import '../game/game_state.dart';
import '../game/items.dart';
import 'map_data.dart';
import 'world_atlas.dart';

/// Vật thể bấm được bằng nút Tương tác.
mixin Interactable on PositionComponent {
  /// Điểm đo khoảng cách tới chân Toàn (tọa độ thế giới).
  Vector2 get interactPoint;

  /// Chữ gợi ý hiện trên nút.
  String get interactLabel;

  /// Còn tương tác được không (vật phẩm nhặt rồi thì không).
  bool get canInteract => true;

  /// true cho việc chặt cây, đào đá: khi có quái ở gần thì nút chính là Chém, không phải tương tác.
  bool get yieldsToCombat => false;

  void interact(GameState session);
}

/// Vật thể đứng yên trên map (cây, nhà, đá...). Neo ở giữa đáy (chân vật thể),
/// thứ tự vẽ theo y của chân để Toàn bị che đúng chỗ (y-sort, spec mục 2).
class MapObject extends PositionComponent {
  MapObject(this.data)
      : spriteName = data.type,
        super(
          position: Vector2(data.footX, data.footY),
          anchor: Anchor.bottomCenter,
          priority: data.footY.round(),
        ) {
    _fitSize();
  }

  final MapObjectData data;

  /// Tên hình trong atlas (đổi được khi chạy, ví dụ cột dịch chuyển bật/tắt).
  String spriteName;

  static final ui.Paint _paint = ui.Paint()
    ..filterQuality = ui.FilterQuality.low
    ..isAntiAlias = false;
  static final ui.Paint _missing = ui.Paint()..color = const ui.Color(0x88FF00FF);

  void _fitSize() {
    final r = WorldAtlas.rect(spriteName);
    size = r == null
        ? Vector2(data.w * GameConfig.tile, data.h * GameConfig.tile)
        : Vector2(r.width / WorldAtlas.ppu, r.height / WorldAtlas.ppu);
  }

  @override
  void render(ui.Canvas canvas) {
    final image = WorldAtlas.image;
    final src = WorldAtlas.rect(spriteName);
    final dst = ui.Rect.fromLTWH(0, 0, size.x, size.y);
    if (image == null || src == null) {
      canvas.drawRect(dst, _missing); // thiếu hình: ô hồng để dễ thấy
      return;
    }
    canvas.drawImageRect(image, src, dst, _paint);
  }
}

/// Cột đá cổ: bấm Tương tác để kích hoạt; kích hoạt rồi thì bấm để mở map và dịch chuyển.
class TeleporterObject extends MapObject with Interactable {
  TeleporterObject(super.data, this.tele, this.session);

  final TeleporterData tele;
  final GameState session;

  double _t = 0;

  bool get active => session.unlocked.value.contains(tele.id);

  @override
  Vector2 get interactPoint => Vector2(data.footX, data.footY - 6);

  @override
  String get interactLabel => active ? 'Mở bản đồ dịch chuyển' : 'Kích hoạt điểm dịch chuyển';

  @override
  void interact(GameState session) {
    if (!active) {
      session.unlock(tele.id);
      session.showToast('Đã kích hoạt: ${tele.name}');
    } else {
      session.menu.value = GameMenu.map;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    spriteName = active ? 'teleporter_on' : 'teleporter_off';
  }

  @override
  void render(ui.Canvas canvas) {
    _renderRing(canvas); // vòng điện nằm dưới cột
    super.render(canvas);
  }

  /// Vòng điện quanh chân cột (hiệu ứng làm bằng code, spec mục 7).
  void _renderRing(ui.Canvas canvas) {
    // Cổng đá rộng ~56 đơn vị: vòng điện nằm trên bệ phát sáng giữa chân cổng.
    final cx = size.x / 2;
    final cy = size.y - 6;
    final ring = ui.Rect.fromCenter(center: ui.Offset(cx, cy), width: size.x * 0.34, height: size.x * 0.12);
    final line = ui.Paint()..style = ui.PaintingStyle.stroke;
    if (!active) {
      line
        ..strokeWidth = 1
        ..color = const ui.Color(0x55558C99);
      canvas.drawOval(ring, line);
      return;
    }
    final glow = ui.Paint()..color = const ui.Color(0x2236D7FF);
    canvas.drawOval(ring.inflate(3), glow);
    line
      ..strokeWidth = 1.2
      ..color = const ui.Color(0xCC7EF3FF);
    canvas.drawOval(ring, line);
    // các cung điện sáng chạy vòng quanh
    final arc = ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = const ui.Color(0xFFFFE36A);
    for (var i = 0; i < 4; i++) {
      final start = _t * 2.4 + i * math.pi / 2;
      canvas.drawArc(ring, start, 0.7, false, arc);
    }
    final spark = ui.Paint()..color = const ui.Color(0xFFFFFFFF);
    for (var i = 0; i < 3; i++) {
      final a = _t * 3.1 + i * 2.1;
      canvas.drawCircle(ui.Offset(cx + math.cos(a) * ring.width / 2, cy + math.sin(a) * ring.height / 2), 1.1, spark);
    }
  }
}

/// Vật phẩm nằm trên đất, bấm Tương tác để nhặt vào túi đồ.
class PickupObject extends MapObject with Interactable {
  PickupObject(super.data, this.def);

  final ItemDef def;

  double _t = 0;
  bool _picked = false;

  @override
  bool get canInteract => !_picked;

  @override
  Vector2 get interactPoint => Vector2((data.x + 0.5) * GameConfig.tile, (data.y + 0.5) * GameConfig.tile);

  @override
  String get interactLabel => 'Nhặt ${def.name}';

  @override
  void interact(GameState session) {
    final left = session.inventory.add(def.id, data.count);
    if (left == data.count) {
      session.showToast('Túi đồ đã đầy');
      return;
    }
    _picked = true;
    session.removedObjects.add(data.id);
    session.showToast('Nhặt được ${def.name}');
    removeFromParent();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
  }

  @override
  void render(ui.Canvas canvas) {
    // nhấp nhô nhẹ cho dễ thấy
    canvas.save();
    canvas.translate(0, -2 - math.sin(_t * 3) * 1.5);
    super.render(canvas);
    canvas.restore();
  }
}
