import 'package:flutter/material.dart';

import '../combat/skills.dart';
import '../game/fantasy_game.dart';
import '../game/game_state.dart';
import 'press_button.dart';

/// Nút kỹ năng trên màn hình. Chỉ hiện khi ô [slot] đã gắn kỹ năng (học được mới có nút).
/// Có lớp tối chạy xuống theo hồi chiêu, mờ đi khi không đủ thể lực, số nhỏ là thể lực tiêu hao.
class SkillButton extends StatelessWidget {
  const SkillButton({
    super.key,
    required this.game,
    required this.session,
    required this.slot,
    required this.size,
  });

  final FantasyGame game;
  final GameState session;
  final int slot;
  final double size;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: session.skills,
      builder: (context, _) {
        final id = session.skills.slots[slot];
        if (id == null) return SizedBox(width: size, height: size);
        final def = skillDefs[id]!;
        final cost = session.skills.costOf(id);
        return ValueListenableBuilder<double>(
          valueListenable: session.stamina,
          builder: (context, stamina, _) => Opacity(
            opacity: stamina < cost ? 0.55 : 1,
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PressButton(asset: def.icon, size: size, onDown: () => game.useSkill(slot)),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ValueListenableBuilder<double>(
                        valueListenable: session.skills.cooldown[id]!,
                        builder: (context, frac, _) => frac <= 0
                            ? const SizedBox.shrink()
                            : FractionallySizedBox(
                                alignment: Alignment.bottomCenter,
                                heightFactor: frac.clamp(0.02, 1.0).toDouble(),
                                child: Container(color: const Color(0xAA000000)),
                              ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 3,
                    bottom: 1,
                    child: IgnorePointer(
                      child: Text(
                        '${cost.round()}',
                        style: const TextStyle(
                          color: Color(0xFFF4D03F),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          shadows: [Shadow(color: Colors.black, blurRadius: 2)],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
