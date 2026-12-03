import 'dart:ui' as ui;

import '../config.dart';
import 'sprite_loader.dart';

/// Bộ ảnh của một nhân vật: nhiều animation, mỗi animation là một danh sách khung.
/// Tên file theo quy ước `nhanvat_hanhdong_huong_sokhung.png`, ví dụ `toan_walk_down_0.png`.
class CharacterArt {
  CharacterArt._(this._anims, this.scale);

  final Map<String, List<ui.Image>> _anims;

  /// Đơn vị thế giới trên mỗi pixel ảnh. Dùng chung một tỉ lệ cho mọi khung của
  /// nhân vật nên các khung có kích thước hơi khác nhau vẫn không bị nhấp nháy.
  final double scale;

  /// Có ảnh để vẽ không. Không có thì nơi gọi tự dùng hình khối thay thế.
  bool get hasArt => scale > 0;

  /// Danh sách khung của animation [action] (ví dụ `walk_down`), rỗng nếu thiếu ảnh.
  List<ui.Image> anim(String action) => _anims[action] ?? const <ui.Image>[];

  /// Nạp ảnh cho nhân vật. [refAction] là animation dùng để đo tỉ lệ: khung đầu của nó
  /// sẽ cao đúng [worldHeight] đơn vị thế giới.
  static Future<CharacterArt> load({
    required String folder,
    required String name,
    required List<String> actions,
    String refAction = 'idle_down',
    double worldHeight = GameConfig.charHeight,
  }) async {
    final anims = <String, List<ui.Image>>{};
    for (final action in actions) {
      final key = '${name}_$action';
      anims[action] = await SpriteLoader.frames(
        folder,
        key,
        skip: GameConfig.skipFrames[key] ?? const <int>{},
      );
    }
    final ref = anims[refAction];
    final scale = (ref != null && ref.isNotEmpty) ? worldHeight / ref.first.height : 0.0;
    return CharacterArt._(anims, scale);
  }
}
