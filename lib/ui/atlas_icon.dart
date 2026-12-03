import 'package:flutter/material.dart';

import '../world/world_atlas.dart';

/// Vẽ một hình trong atlas thế giới (biểu tượng vật phẩm) bên trong giao diện Flutter.
class AtlasIcon extends StatelessWidget {
  const AtlasIcon(this.name, {super.key, this.size = 40});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _AtlasPainter(name)),
    );
  }
}

class _AtlasPainter extends CustomPainter {
  _AtlasPainter(this.name);

  final String name;

  @override
  void paint(Canvas canvas, Size size) {
    final image = WorldAtlas.image;
    final src = WorldAtlas.rect(name);
    final dst = Offset.zero & size;
    if (image == null || src == null) {
      canvas.drawRect(dst, Paint()..color = const Color(0x55FFFFFF)); // thiếu hình: ô mờ
      return;
    }
    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(covariant _AtlasPainter oldDelegate) => oldDelegate.name != name;
}
