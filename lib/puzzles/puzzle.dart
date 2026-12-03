import 'package:flutter/widgets.dart';

import '../game/game_state.dart';

/// Thứ mà bảng câu đố nhận từ game.
class PuzzleContext {
  PuzzleContext({required this.session, required this.onSolved, required this.close});

  final GameState session;

  /// Báo câu đố đã giải xong (bảng gọi đúng một lần).
  final VoidCallback onSolved;

  /// Đóng bảng.
  final VoidCallback close;
}

/// Khuôn chung của câu đố dạng module (spec mục 6): mỗi loại là một class kế thừa Puzzle,
/// tự vẽ bảng của mình. Thêm câu đố mới = viết class mới + đăng ký trong puzzle_registry.dart.
abstract class Puzzle {
  const Puzzle(this.id, this.title);

  /// Mã câu đố, trùng với mã trong dữ liệu map (voltage.json, khóa extras).
  final String id;

  /// Tiêu đề hiện trên khung bảng.
  final String title;

  Widget buildPanel(BuildContext context, PuzzleContext ctx);
}
