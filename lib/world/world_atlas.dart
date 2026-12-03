import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;

import '../art/sprite_loader.dart';
import '../config.dart';

/// Atlas hình thế giới: một ảnh lớn chứa ô nền, cây, nhà, vật phẩm...
/// Thiếu atlas thì [image] là null và nơi vẽ tự dùng hình khối thay thế (không crash).
class WorldAtlas {
  WorldAtlas._();

  static ui.Image? image;
  static final Map<String, ui.Rect> _rects = {};

  /// Số pixel ảnh trên mỗi đơn vị thế giới (ô nền 16 đơn vị = 32 pixel).
  static double ppu = 2;

  static Future<void> load() async {
    try {
      final text = await rootBundle.loadString(GameConfig.atlasJson);
      final json = jsonDecode(text) as Map<String, dynamic>;
      ppu = (json['ppu'] as num).toDouble();
      final sprites = json['sprites'] as Map<String, dynamic>;
      for (final e in sprites.entries) {
        final s = e.value as Map<String, dynamic>;
        _rects[e.key] = ui.Rect.fromLTWH(
          (s['x'] as num).toDouble(),
          (s['y'] as num).toDouble(),
          (s['w'] as num).toDouble(),
          (s['h'] as num).toDouble(),
        );
      }
      image = await SpriteLoader.png(GameConfig.atlasImage);
    } catch (_) {
      image = null;
    }
  }

  /// Vùng của hình [name] trong ảnh atlas, null nếu không có.
  static ui.Rect? rect(String name) => _rects[name];
}
