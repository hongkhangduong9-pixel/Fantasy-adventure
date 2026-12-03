import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';

import '../art/sprite_loader.dart';
import '../config.dart';
import '../game/game_state.dart';
import 'map_objects.dart';

/// Thông tin một NPC. [id] trùng với tên thư mục ảnh (assets/sprites/<id>/) và mã người nói trong
/// hội thoại. (tileX, tileY) là ô NPC đứng; chân NPC nằm ở giữa cạnh dưới của ô đó.
class NpcDef {
  const NpcDef({required this.id, required this.name, required this.tileX, required this.tileY});

  final String id;
  final String name;
  final int tileX;
  final int tileY;

  double get footX => (tileX + 0.5) * GameConfig.tile;
  double get footY => (tileY + 1) * GameConfig.tile;
}

/// 5 người dân Làng Tĩnh Điện (spec mục 5.3), đứng quanh quảng trường và lò rèn.
/// Mỗi người chiếm đúng một ô trên lưới va chạm nên Toàn không đi xuyên qua được.
const List<NpcDef> npcDefs = [
  NpcDef(id: 'von', name: 'Lão Vôn', tileX: 79, tileY: 64),
  NpcDef(id: 'om', name: 'Bà Ôm', tileX: 74, tileY: 65),
  NpcDef(id: 'ampe', name: 'Ampe', tileX: 68, tileY: 76),
  NpcDef(id: 'tu', name: 'Bé Tụ', tileX: 83, tileY: 68),
  NpcDef(id: 'fara', name: 'Chú Fara', tileX: 77, tileY: 74),
];

/// NPC đứng yên trên map, thở nhẹ bằng vài khung hình đứng yên. Bấm Tương tác để nói chuyện.
/// Thứ tự vẽ theo y của chân (y-sort) như mọi vật thể khác.
class NpcObject extends PositionComponent with Interactable {
  NpcObject({required this.def, required this.frames, required this.onTalk})
      : super(
          position: Vector2(def.footX, def.footY),
          anchor: Anchor.bottomCenter,
          priority: def.footY.round(),
        ) {
    if (frames.isNotEmpty) {
      size = Vector2(
        frames.first.width * GameConfig.npcUnitsPerPixel,
        frames.first.height * GameConfig.npcUnitsPerPixel,
      );
    } else {
      size = Vector2(GameConfig.charWidth, GameConfig.charHeight);
    }
  }

  /// Nạp ảnh đứng yên của NPC. Thiếu ảnh thì vẽ khối màu thay thế, không crash.
  static Future<NpcObject> create(NpcDef def, void Function(NpcDef) onTalk) async {
    final frames = await SpriteLoader.frames(def.id, '${def.id}_idle_down');
    return NpcObject(def: def, frames: frames, onTalk: onTalk);
  }

  final NpcDef def;
  final List<ui.Image> frames;
  final void Function(NpcDef) onTalk;

  double _t = 0;
  int _frame = 0;

  final ui.Paint _paint = ui.Paint()
    ..filterQuality = GameConfig.pngFilter
    ..isAntiAlias = false;
  final ui.Paint _fallback = ui.Paint()..color = const ui.Color(0xFFB5651D);

  @override
  Vector2 get interactPoint => Vector2(def.footX, def.footY - 8);

  @override
  String get interactLabel => 'Nói chuyện với ${def.name}';

  @override
  void interact(GameState session) => onTalk(def);

  @override
  void update(double dt) {
    super.update(dt);
    if (frames.length > 1) {
      _t += dt;
      _frame = (_t / GameConfig.npcIdleStep).floor() % frames.length;
    }
  }

  @override
  void render(ui.Canvas canvas) {
    if (frames.isEmpty) {
      canvas.drawRect(ui.Rect.fromLTWH(2, 4, size.x - 4, size.y - 4), _fallback);
      return;
    }
    final img = frames[_frame];
    canvas.drawImageRect(
      img,
      ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      ui.Rect.fromLTWH(0, 0, size.x, size.y),
      _paint,
    );
  }
}
