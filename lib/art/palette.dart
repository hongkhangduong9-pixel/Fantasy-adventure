import 'dart:ui' show Color;

/// Bảng màu giới hạn (spec mục 7): viền tối, tông điện xanh và vàng.
/// Giai đoạn 1 chỉ dùng cho sân thử và hình khối thay thế khi thiếu ảnh.
class Palette {
  Palette._();

  static const Color outline = Color(0xFF0B0E1A);
  static const Color grass = Color(0xFF3F7A47);
  static const Color grassDark = Color(0xFF356B3E);
  static const Color gridLine = Color(0x33FFFFFF);
  static const Color mapBorder = Color(0xFFE6C34A);
  static const Color electricBlue = Color(0xFF39D0FF);
  static const Color electricYellow = Color(0xFFFFD84A);
  static const Color hoodBlue = Color(0xFF2D56A8);
  static const Color pants = Color(0xFF232838);
  static const Color skin = Color(0xFFE0A980);
  static const Color hair = Color(0xFF2A2230);
}
