import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';

import '../config.dart';
import '../game/game_state.dart';
import '../game/items.dart';
import '../util.dart';
import 'map_data.dart';
import 'map_objects.dart';
import 'object_factory.dart';
import 'world_atlas.dart';

/// Lớp nền của map. Vẽ các ô nền đang nhìn thấy và tạo/xóa vật thể theo chunk
/// (chỉ chunk gần màn hình mới có vật thể, spec mục 8).
class GameMap extends Component {
  GameMap({required this.data, required this.session, required this.viewRect})
      : super(priority: -100000);

  final MapData data;
  final GameState session;

  /// Vùng đang nhìn thấy (tọa độ thế giới), do game cung cấp.
  final ui.Rect Function() viewRect;

  /// Vật thể đang có mặt, theo chunk.
  final Map<int, List<Component>> _active = {};

  /// Vùng cắt trong atlas của từng loại nền: chỉ số = biến thể * số khung + khung.
  final List<List<ui.Rect?>> _src = [];

  double _time = 0;

  static final ui.Paint _tilePaint = ui.Paint()
    ..filterQuality = ui.FilterQuality.none
    ..isAntiAlias = false;
  static final ui.Paint _fill = ui.Paint()..isAntiAlias = false;
  static final ui.Paint _blockedPaint = ui.Paint()..color = const ui.Color(0x66FF2020);

  @override
  Future<void> onLoad() async {
    for (final t in data.types) {
      final list = <ui.Rect?>[];
      for (var v = 0; v < t.variants; v++) {
        for (var f = 0; f < t.frames; f++) {
          list.add(WorldAtlas.rect(t.frames > 1 ? '${t.tile}_$f' : '${t.tile}_$v'));
        }
      }
      _src.add(list);
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    _streamChunks();
  }

  /// Tạo vật thể cho chunk mới vào tầm nhìn, xóa vật thể của chunk đã ra xa.
  void _streamChunks() {
    final v = viewRect();
    if (v.isEmpty) return;
    const cs = GameConfig.chunkTiles * GameConfig.tile;
    const m = GameConfig.chunkMargin;
    final cx0 = clampInt(((v.left - m) / cs).floor(), 0, data.chunksX - 1);
    final cx1 = clampInt(((v.right + m) / cs).floor(), 0, data.chunksX - 1);
    final cy0 = clampInt(((v.top - m) / cs).floor(), 0, data.chunksY - 1);
    final cy1 = clampInt(((v.bottom + m) / cs).floor(), 0, data.chunksY - 1);

    for (var cy = cy0; cy <= cy1; cy++) {
      for (var cx = cx0; cx <= cx1; cx++) {
        final key = cy * data.chunksX + cx;
        if (!_active.containsKey(key)) _activate(key, cx, cy);
      }
    }
    for (final key in _active.keys.toList()) {
      final cx = key % data.chunksX;
      final cy = key ~/ data.chunksX;
      if (cx < cx0 || cx > cx1 || cy < cy0 || cy > cy1) _deactivate(key);
    }
  }

  void _activate(int key, int cx, int cy) {
    final list = <Component>[];
    for (final o in data.objectsInChunk(cx, cy)) {
      if (session.removedObjects.contains(o.id)) continue;
      final c = _make(o);
      list.add(c);
      parent?.add(c); // cùng cha (world) với Toàn để y-sort chung
    }
    _active[key] = list;
  }

  void _deactivate(int key) {
    final list = _active.remove(key);
    if (list == null) return;
    for (final c in list) {
      c.removeFromParent();
    }
  }

  Component _make(MapObjectData o) {
    // cây, đá, trạm chế tạo, trụ câu đố, rương, ghi chép, khối đẩy (xem object_factory.dart)
    final special = ObjectFactory.make(o);
    if (special != null) return special;
    final itemId = o.item;
    if (itemId != null) {
      final def = itemDefs[itemId];
      if (def != null) return PickupObject(o, def);
    }
    final tele = data.teleporterOf(o);
    if (tele != null) return TeleporterObject(o, tele, session);
    return MapObject(o);
  }

  /// Vật có thể tương tác gần [pos] nhất trong bán kính [radius], null nếu không có.
  Interactable? nearestInteractable(Vector2 pos, double radius) {
    Interactable? best;
    var bestD = radius * radius;
    for (final list in _active.values) {
      for (final c in list) {
        if (c is Interactable && c.canInteract) {
          final p = c.interactPoint;
          final dx = p.x - pos.x;
          final dy = p.y - pos.y;
          final d = dx * dx + dy * dy;
          if (d <= bestD) {
            bestD = d;
            best = c;
          }
        }
      }
    }
    return best;
  }

  @override
  void render(ui.Canvas canvas) {
    final v = viewRect();
    if (v.isEmpty) return;
    const t = GameConfig.tile;
    final x0 = clampInt((v.left / t).floor(), 0, data.width);
    final x1 = clampInt((v.right / t).ceil(), 0, data.width);
    final y0 = clampInt((v.top / t).floor(), 0, data.height);
    final y1 = clampInt((v.bottom / t).ceil(), 0, data.height);
    final image = WorldAtlas.image;
    final waterFrame = (_time * 2).floor();

    for (var y = y0; y < y1; y++) {
      for (var x = x0; x < x1; x++) {
        final id = data.groundIds[y * data.width + x];
        final type = data.types[id];
        final dst = ui.Rect.fromLTWH(x * t, y * t, t + 0.4, t + 0.4); // phủ chồng nhẹ để không hở khe
        ui.Rect? src;
        if (image != null) {
          final variant = type.variants <= 1 ? 0 : _hash(x, y) % type.variants;
          final frame = type.frames <= 1 ? 0 : waterFrame % type.frames;
          src = _src[id][variant * type.frames + frame];
        }
        if (image != null && src != null) {
          canvas.drawImageRect(image, src, dst, _tilePaint);
        } else {
          _fill.color = type.color; // thiếu hình: tô màu phẳng
          canvas.drawRect(dst, _fill);
        }
        if (session.showCollision.value && data.collision[y * data.width + x] == 1) {
          canvas.drawRect(dst, _blockedPaint);
        }
      }
    }
  }

  /// Băm ô (x, y) thành số cố định để chọn biến thể nền, nhìn tự nhiên mà không đổi mỗi khung.
  static int _hash(int x, int y) => ((x * 73856093) ^ (y * 19349663)) & 0x7fffffff;
}
