import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/fantasy_game.dart';
import '../game/game_state.dart';

/// Lớp đen của cảnh phim, nằm DƯỚI giao diện nên hộp thoại vẫn hiện trên nền đen.
class BlackoutLayer extends StatelessWidget {
  const BlackoutLayer({super.key, required this.session});

  final GameState session;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ValueListenableBuilder<double>(
        valueListenable: session.blackout,
        builder: (context, v, _) => v <= 0
            ? const SizedBox.expand()
            : ColoredBox(color: Color.fromRGBO(0, 0, 0, v), child: const SizedBox.expand()),
      ),
    );
  }
}

/// Hiệu ứng tia sét: đường sét zigzag và chớp trắng, vẽ bằng code, phủ lên trên cùng (không chặn chạm).
class FxLayer extends StatelessWidget {
  const FxLayer({super.key, required this.session});

  final GameState session;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ValueListenableBuilder<int>(
            valueListenable: session.bolt,
            builder: (context, seed, _) =>
                seed == 0 ? const SizedBox.shrink() : CustomPaint(painter: _BoltPainter(seed)),
          ),
          ValueListenableBuilder<double>(
            valueListenable: session.flash,
            builder: (context, v, _) =>
                v <= 0 ? const SizedBox.shrink() : ColoredBox(color: Color.fromRGBO(255, 255, 255, v)),
          ),
        ],
      ),
    );
  }
}

class _BoltPainter extends CustomPainter {
  _BoltPainter(this.seed);

  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(seed);
    var x = size.width * (0.3 + r.nextDouble() * 0.4);
    var y = 0.0;
    final path = Path()..moveTo(x, y);
    final endY = size.height * 0.85;
    final step = size.height / 9;
    while (y < endY) {
      y += step * (0.6 + r.nextDouble() * 0.7);
      x += (r.nextDouble() - 0.5) * size.width * 0.12;
      path.lineTo(x, y);
    }
    final glow = Paint()
      ..color = const Color(0x8839D0FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    final core = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, glow);
    canvas.drawPath(path, core);
  }

  @override
  bool shouldRepaint(covariant _BoltPainter oldDelegate) => oldDelegate.seed != seed;
}

/// Nút Bỏ qua cảnh phim (góc trên phải khi đang chiếu).
class CutsceneSkipButton extends StatelessWidget {
  const CutsceneSkipButton({super.key, required this.game});

  final FantasyGame game;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => game.skipCutscene(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xCC0B0E1A),
          border: Border.all(color: const Color(0xFF468182)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Text('Bỏ qua ›', style: TextStyle(color: Colors.white, fontSize: 13)),
      ),
    );
  }
}
