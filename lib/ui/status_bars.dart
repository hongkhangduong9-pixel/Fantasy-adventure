import 'package:flutter/material.dart';

import '../game/game_state.dart';

/// Thanh máu, thể lực và cấp độ ở góc trên trái (spec mục 3). Máu và thể lực tối đa tăng theo cấp.
class StatusBars extends StatelessWidget {
  const StatusBars({super.key, required this.session});

  final GameState session;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Bar(
          icon: 'assets/ui/icon_heart.png',
          value: session.hp,
          max: session.maxHp,
          color: const Color(0xFFE84855),
        ),
        const SizedBox(height: 4),
        // thở dốc thì thanh thể lực đổi sang màu đỏ sẫm
        ValueListenableBuilder<bool>(
          valueListenable: session.exhausted,
          builder: (context, tired, _) => _Bar(
            icon: 'assets/ui/icon_stamina.png',
            value: session.stamina,
            max: session.maxStamina,
            color: tired ? const Color(0xFFB0475A) : const Color(0xFFF4D03F),
          ),
        ),
        const SizedBox(height: 4),
        _LevelRow(session: session),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.icon, required this.value, required this.max, required this.color});

  final String icon;
  final ValueNotifier<double> value;
  final ValueNotifier<double> max;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          icon,
          width: 24,
          height: 24,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, error, stack) => const SizedBox(width: 24, height: 24),
        ),
        const SizedBox(width: 6),
        Container(
          width: 140,
          height: 15,
          decoration: BoxDecoration(
            color: const Color(0xCC0B0E1A),
            border: Border.all(color: const Color(0xFF468182), width: 1.5),
            borderRadius: BorderRadius.circular(3),
          ),
          child: ValueListenableBuilder<double>(
            valueListenable: max,
            builder: (context, m, _) => ValueListenableBuilder<double>(
              valueListenable: value,
              builder: (context, v, _) => Stack(
                fit: StackFit.expand,
                children: [
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: m <= 0 ? 0.0 : (v / m).clamp(0.0, 1.0).toDouble(),
                    child: Container(color: color),
                  ),
                  Center(
                    child: Text(
                      '${v.round()}/${m.round()}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        height: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Cấp nhân vật và thanh EXP mỏng.
class _LevelRow extends StatelessWidget {
  const _LevelRow({required this.session});

  final GameState session;

  @override
  Widget build(BuildContext context) {
    final p = session.progress;
    return AnimatedBuilder(
      animation: p,
      builder: (context, _) {
        final next = p.expToNext;
        final frac = next <= 0 ? 1.0 : (p.exp / next).clamp(0.0, 1.0).toDouble();
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 24,
              child: Text(
                'Lv${p.level}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF7EF3FF),
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  shadows: [Shadow(color: Colors.black, blurRadius: 2)],
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              width: 140,
              height: 6,
              decoration: BoxDecoration(
                color: const Color(0xCC0B0E1A),
                border: Border.all(color: const Color(0xFF468182), width: 1),
                borderRadius: BorderRadius.circular(3),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: frac,
                child: Container(color: const Color(0xFF36D7FF)),
              ),
            ),
          ],
        );
      },
    );
  }
}
