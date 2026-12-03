import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;

import '../config.dart';

/// Một loại nền (cỏ, nước, núi...) khai báo trong legend của file map.
class GroundType {
  const GroundType({
    required this.tile,
    required this.variants,
    required this.frames,
    required this.blocked,
    required this.color,
  });

  /// Tên tile trong atlas: `tile_<biến thể>`, hoặc `tile_<khung>` nếu có animation (nước).
  final String tile;
  final int variants;
  final int frames;
  final bool blocked;

  /// Màu thay thế khi thiếu ảnh, cũng dùng để vẽ bản đồ nhỏ.
  final ui.Color color;
}

/// Một vật thể đặt trên map. (x, y) là ô trên-trái của phần chân, w x h là số ô phần chân.
class MapObjectData {
  const MapObjectData({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.item,
    this.count = 1,
  });

  /// Số thứ tự trong danh sách, dùng làm mã cố định để nhớ "đã nhặt".
  final int id;
  final String type;
  final int x;
  final int y;
  final int w;
  final int h;

  /// Mã vật phẩm nếu đây là vật phẩm nhặt tay.
  final String? item;
  final int count;

  /// Chân vật thể (giữa đáy phần chân), tọa độ thế giới.
  double get footX => (x + w / 2) * GameConfig.tile;
  double get footY => (y + h) * GameConfig.tile;
}

class TeleporterData {
  const TeleporterData({required this.id, required this.name, required this.x, required this.y});

  final String id;
  final String name;
  final int x;
  final int y;

  /// Chân cột đá.
  double get footX => (x + 0.5) * GameConfig.tile;
  double get footY => (y + 1) * GameConfig.tile;

  /// Chỗ Toàn xuất hiện khi dịch chuyển tới: ngay phía trước (dưới) cột.
  double get arriveX => footX;
  double get arriveY => (y + 2) * GameConfig.tile;
}

class ZoneData {
  const ZoneData({
    required this.id,
    required this.name,
    required this.labelX,
    required this.labelY,
    this.x0 = 0,
    this.y0 = 0,
    this.x1 = 0,
    this.y1 = 0,
  });

  final String id;
  final String name;

  /// Hình chữ nhật của khu, tính theo ô: [x0, x1) x [y0, y1). Các khu có thể chồng nhau;
  /// khu nào đứng trước trong danh sách thì được ưu tiên (xem [MapData.zoneAt]).
  final int x0;
  final int y0;
  final int x1;
  final int y1;

  bool containsTile(int tx, int ty) => tx >= x0 && tx < x1 && ty >= y0 && ty < y1;

  /// Ô đặt nhãn tên khu trên bản đồ.
  final int labelX;
  final int labelY;
}

/// Dữ liệu map đọc từ JSON: nền, vật thể, va chạm (spec mục 8).
class MapData {
  MapData._({
    required this.name,
    required this.width,
    required this.height,
    required this.spawnX,
    required this.spawnY,
    required this.types,
    required this.groundIds,
    required this.collision,
    required this.objects,
    required this.teleporters,
    required this.zones,
    this.error,
  }) {
    chunksX = (width + GameConfig.chunkTiles - 1) ~/ GameConfig.chunkTiles;
    chunksY = (height + GameConfig.chunkTiles - 1) ~/ GameConfig.chunkTiles;
    for (final o in objects) {
      final cx = o.x ~/ GameConfig.chunkTiles;
      final cy = o.y ~/ GameConfig.chunkTiles;
      _byChunk.putIfAbsent(cy * chunksX + cx, () => <MapObjectData>[]).add(o);
    }
  }

  final String name;
  final int width;
  final int height;
  final int spawnX;
  final int spawnY;

  /// Các loại nền; [groundIds] chứa chỉ số vào danh sách này cho từng ô.
  final List<GroundType> types;
  final Uint16List groundIds;

  /// 1 = ô bị chặn (nước, núi, thân cây, tường nhà...).
  final Uint8List collision;
  final List<MapObjectData> objects;
  final List<TeleporterData> teleporters;
  final List<ZoneData> zones;

  /// Có nội dung nếu không đọc được file map và game đang dùng sân thử thay thế.
  final String? error;

  late final int chunksX;
  late final int chunksY;
  final Map<int, List<MapObjectData>> _byChunk = {};
  ui.Image? _minimap;

  double get worldWidth => width * GameConfig.tile;
  double get worldHeight => height * GameConfig.tile;

  /// Vật thể thuộc chunk (cx, cy).
  List<MapObjectData> objectsInChunk(int cx, int cy) =>
      _byChunk[cy * chunksX + cx] ?? const <MapObjectData>[];

  TeleporterData? teleporterAt(int x, int y) {
    for (final t in teleporters) {
      if (t.x == x && t.y == y) return t;
    }
    return null;
  }

  /// Điểm dịch chuyển của vật thể [o] (cổng đá rộng nhiều ô: ô giữa của chân cổng nằm trong [o.x, o.x + o.w)).
  TeleporterData? teleporterOf(MapObjectData o) {
    if (!o.type.startsWith('portal')) return null;
    for (final t in teleporters) {
      if (t.y == o.y && t.x >= o.x && t.x < o.x + o.w) return t;
    }
    return null;
  }

  TeleporterData? teleporterById(String id) {
    for (final t in teleporters) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Mã khu chứa ô (tx, ty): khu đứng trước trong danh sách được ưu tiên, không khu nào thì 'start'.
  String zoneAt(int tx, int ty) {
    for (final z in zones) {
      if (z.containsTile(tx, ty)) return z.id;
    }
    return 'start';
  }

  /// Ô bị NPC chiếm chỗ (thêm lúc chạy, không ghi vào file map). Giá trị = ty * width + tx.
  final Set<int> extraBlocked = <int>{};

  bool isBlockedTile(int tx, int ty) {
    if (tx < 0 || ty < 0 || tx >= width || ty >= height) return true;
    if (collision[ty * width + tx] == 1) return true;
    return extraBlocked.contains(ty * width + tx);
  }

  /// Chân Toàn (hình chữ nhật nhỏ ngay sau điểm đứng) có chạm ô bị chặn không.
  /// Chỉ chặn ở phần chân nên đầu và thân có thể che vào cây, nhà (spec mục 2).
  bool feetBlocked(double x, double y) {
    const t = GameConfig.tile;
    final x0 = ((x - GameConfig.feetHalfWidth) / t).floor();
    final x1 = ((x + GameConfig.feetHalfWidth) / t).floor();
    final y0 = ((y - GameConfig.feetDepth) / t).floor();
    final y1 = ((y - 0.01) / t).floor();
    for (var ty = y0; ty <= y1; ty++) {
      for (var tx = x0; tx <= x1; tx++) {
        if (isBlockedTile(tx, ty)) return true;
      }
    }
    return false;
  }

  /// Bản đồ nhỏ 1 pixel mỗi ô (tạo một lần rồi dùng lại), để vẽ trong menu Map.
  Future<ui.Image> minimap() async {
    final cached = _minimap;
    if (cached != null) return cached;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final paint = ui.Paint()..isAntiAlias = false;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        paint.color = types[groundIds[y * width + x]].color;
        canvas.drawRect(ui.Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1), paint);
      }
    }
    final image = await recorder.endRecording().toImage(width, height);
    _minimap = image;
    return image;
  }

  /// Đọc map từ JSON. Lỗi thì trả về sân thử nhỏ kèm thông báo lỗi, không crash.
  static Future<MapData> load(String path) async {
    try {
      final text = await rootBundle.loadString(path);
      return _parse(jsonDecode(text) as Map<String, dynamic>);
    } catch (e) {
      return MapData._fallback('Không đọc được map: $e');
    }
  }

  static ui.Color _hex(String s) => ui.Color(0xFF000000 | int.parse(s.substring(1), radix: 16));

  static MapData _parse(Map<String, dynamic> j) {
    final w = j['width'] as int;
    final h = j['height'] as int;

    final types = <GroundType>[];
    final charIndex = <String, int>{};
    (j['legend'] as Map<String, dynamic>).forEach((ch, v) {
      final m = v as Map<String, dynamic>;
      charIndex[ch] = types.length;
      types.add(GroundType(
        tile: m['tile'] as String,
        variants: m['variants'] as int,
        frames: m['frames'] as int,
        blocked: m['blocked'] as bool,
        color: _hex(m['color'] as String),
      ));
    });

    final groundRows = (j['ground'] as List<dynamic>).cast<String>();
    final collRows = (j['collision'] as List<dynamic>).cast<String>();
    final ground = Uint16List(w * h);
    final coll = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        ground[y * w + x] = charIndex[groundRows[y][x]] ?? 0;
        coll[y * w + x] = collRows[y].codeUnitAt(x) == 0x31 ? 1 : 0; // ký tự '1'
      }
    }

    final objs = <MapObjectData>[];
    final list = j['objects'] as List<dynamic>;
    for (var i = 0; i < list.length; i++) {
      final o = list[i] as Map<String, dynamic>;
      objs.add(MapObjectData(
        id: i,
        type: o['t'] as String,
        x: o['x'] as int,
        y: o['y'] as int,
        w: (o['w'] as int?) ?? 1,
        h: (o['h'] as int?) ?? 1,
        item: o['item'] as String?,
        count: (o['n'] as int?) ?? 1,
      ));
    }

    final teles = (j['teleporters'] as List<dynamic>).map((e) {
      final m = e as Map<String, dynamic>;
      return TeleporterData(id: m['id'] as String, name: m['name'] as String, x: m['x'] as int, y: m['y'] as int);
    }).toList();

    final zones = (j['zones'] as List<dynamic>).map((e) {
      final m = e as Map<String, dynamic>;
      final label = (m['label'] as List<dynamic>).cast<int>();
      final rect = (m['rect'] as List<dynamic>?)?.cast<int>() ?? const <int>[0, 0, 0, 0];
      return ZoneData(
        id: m['id'] as String,
        name: m['name'] as String,
        labelX: label[0],
        labelY: label[1],
        x0: rect[0],
        y0: rect[1],
        x1: rect[2],
        y1: rect[3],
      );
    }).toList();

    final spawn = (j['spawn'] as List<dynamic>).cast<int>();
    return MapData._(
      name: j['name'] as String,
      width: w,
      height: h,
      spawnX: spawn[0],
      spawnY: spawn[1],
      types: types,
      groundIds: ground,
      collision: coll,
      objects: objs,
      teleporters: teles,
      zones: zones,
    );
  }

  /// Sân cỏ 50x30 ô có tường viền, dùng khi không đọc được map.
  static MapData _fallback(String error) {
    const w = 50;
    const h = 30;
    final coll = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (x == 0 || y == 0 || x == w - 1 || y == h - 1) coll[y * w + x] = 1;
      }
    }
    return MapData._(
      name: 'Sân thử',
      width: w,
      height: h,
      spawnX: 25,
      spawnY: 15,
      types: const [
        GroundType(tile: 'grass', variants: 3, frames: 1, blocked: false, color: ui.Color(0xFF477F4B)),
      ],
      groundIds: Uint16List(w * h),
      collision: coll,
      objects: const <MapObjectData>[],
      teleporters: const <TeleporterData>[],
      zones: const <ZoneData>[],
      error: error,
    );
  }
}
