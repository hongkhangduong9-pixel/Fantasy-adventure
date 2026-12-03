import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;

/// Nạp PNG từ assets/. Thiếu file hoặc file hỏng thì trả về null / danh sách rỗng,
/// tuyệt đối không ném lỗi để game không bao giờ crash vì thiếu ảnh (spec mục 11).
class SpriteLoader {
  SpriteLoader._();

  /// Ảnh đã nạp (kể cả kết quả null) để không đọc lại cùng một file.
  static final Map<String, ui.Image?> _cache = {};

  /// Nạp một file PNG theo đường dẫn asset đầy đủ.
  static Future<ui.Image?> png(String assetPath) async {
    if (_cache.containsKey(assetPath)) return _cache[assetPath];
    ui.Image? image;
    try {
      final data = await rootBundle.load(assetPath);
      final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      image = frame.image;
    } catch (_) {
      image = null; // thiếu file hoặc file hỏng: dùng hình thay thế
    }
    _cache[assetPath] = image;
    return image;
  }

  /// Nạp chuỗi khung hình `ten_0.png`, `ten_1.png`, ... trong assets/sprites/[folder]/.
  /// Dừng ở khung đầu tiên không tồn tại. [skip] là số thứ tự các khung bỏ qua.
  static Future<List<ui.Image>> frames(
    String folder,
    String name, {
    Set<int> skip = const <int>{},
    int maxFrames = 16,
  }) async {
    final out = <ui.Image>[];
    for (var i = 0; i < maxFrames; i++) {
      final image = await png('assets/sprites/$folder/${name}_$i.png');
      if (image == null) break;
      if (!skip.contains(i)) out.add(image);
    }
    return out;
  }
}
