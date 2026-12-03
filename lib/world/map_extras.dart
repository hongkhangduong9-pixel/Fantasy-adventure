import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../config.dart';

/// Dữ liệu đặt thêm lên map (bàn chế tạo, trụ câu đố, rương, ghi chép, khối đẩy), đọc từ khóa "extras"
/// trong assets/maps/voltage.json (do tools/map_extras.py sinh ra). Mỗi mục được khớp với vật thể
/// trên map theo khóa "x,y,tên_hình".
class MapExtras {
  MapExtras(this.byKey, this.chests, this.plates, this.blocks);

  factory MapExtras.empty() => MapExtras(
        <String, Map<String, dynamic>>{},
        <String, Map<String, dynamic>>{},
        <String, Map<String, dynamic>>{},
        <String, Map<String, dynamic>>{},
      );

  /// "x,y,t" -> mục dữ liệu, có thêm khóa 'kind' (station, lamp, terminal, chest, note, block, plate).
  final Map<String, Map<String, dynamic>> byKey;

  /// Tra theo mã.
  final Map<String, Map<String, dynamic>> chests;
  final Map<String, Map<String, dynamic>> plates;
  final Map<String, Map<String, dynamic>> blocks;

  static String keyOf(int x, int y, String t) => '$x,$y,$t';

  Map<String, dynamic>? lookup(int x, int y, String t) => byKey[keyOf(x, y, t)];

  /// Đọc dữ liệu từ file map. Lỗi hoặc thiếu thì trả về bản rỗng để game vẫn chạy.
  static Future<MapExtras> load() async {
    try {
      final text = await rootBundle.loadString(GameConfig.mapPath);
      final root = jsonDecode(text) as Map<String, dynamic>;
      final extras = (root['extras'] as Map<String, dynamic>?) ?? <String, dynamic>{};
      final byKey = <String, Map<String, dynamic>>{};
      final chests = <String, Map<String, dynamic>>{};
      final plates = <String, Map<String, dynamic>>{};
      final blocks = <String, Map<String, dynamic>>{};

      void add(String listKey, String kind, void Function(Map<String, dynamic>)? extra) {
        final list = (extras[listKey] as List<dynamic>?) ?? const <dynamic>[];
        for (final raw in list) {
          final e = Map<String, dynamic>.from(raw as Map);
          e['kind'] = kind;
          byKey[keyOf(e['x'] as int, e['y'] as int, e['t'] as String)] = e;
          extra?.call(e);
        }
      }

      add('stations', 'station', null);
      add('lamps', 'lamp', null);
      add('terminals', 'terminal', null);
      add('chests', 'chest', (e) => chests[e['id'] as String] = e);
      add('notes', 'note', null);
      add('blocks', 'block', (e) => blocks[e['id'] as String] = e);
      add('plates', 'plate', (e) => plates[e['id'] as String] = e);
      return MapExtras(byKey, chests, plates, blocks);
    } catch (_) {
      return MapExtras.empty(); // thiếu dữ liệu: game vẫn chạy, chỉ không có chế tạo và câu đố
    }
  }
}
