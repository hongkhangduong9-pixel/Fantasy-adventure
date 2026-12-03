import 'package:flutter/material.dart';

import '../config.dart';
import '../game/game_state.dart';
import '../game/items.dart';

const TextStyle _white = TextStyle(color: Colors.white, fontSize: 13);
const TextStyle _dim = TextStyle(color: Colors.white54, fontSize: 12);
const TextStyle _head = TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold);

/// Menu Nhân vật: cấp, EXP, chỉ số và cấp thế giới (spec mục 6.2).
class CharacterPanel extends StatelessWidget {
  const CharacterPanel({super.key, required this.session});

  final GameState session;

  /// Vũ khí mạnh nhất đang có trong túi: (tên, sát thương).
  (String, double) _weapon() {
    for (final e in CombatConfig.weaponDamage.entries) {
      if (session.inventory.countOf(e.key) > 0) {
        return (itemDefs[e.key]?.name ?? e.key, e.value);
      }
    }
    return ('Tay không', CombatConfig.unarmedDamage);
  }

  @override
  Widget build(BuildContext context) {
    final p = session.progress;
    return AnimatedBuilder(
      animation: Listenable.merge([p, session.inventory]),
      builder: (context, _) {
        final (weaponName, weaponDmg) = _weapon();
        final next = p.expToNext;
        final frac = next <= 0 ? 1.0 : (p.exp / next).clamp(0.0, 1.0).toDouble();
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 5,
              child: _card(
                ListView(
                  children: [
                    Text('Toàn - Cấp ${p.level}${p.maxed ? ' (tối đa)' : ''}', style: _head),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: frac,
                        minHeight: 10,
                        backgroundColor: const Color(0x33FFFFFF),
                        valueColor: const AlwaysStoppedAnimation(Color(0xFF36D7FF)),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(p.maxed ? 'EXP: đã đạt cấp tối đa' : 'EXP: ${p.exp} / $next', style: _dim),
                    const SizedBox(height: 10),
                    _row('Máu tối đa', '${p.maxHp.round()}'),
                    _row('Thể lực tối đa', '${p.maxStamina.round()}'),
                    _row('Sức mạnh', '+${p.strength.round()} sát thương'),
                    _row('Vũ khí', '$weaponName (${weaponDmg.round()})'),
                    _row('Sát thương chém', '${(weaponDmg + p.strength).round()}'),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 5,
              child: _card(
                ListView(
                  children: [
                    const Text('Cấp thế giới', style: _head),
                    const SizedBox(height: 6),
                    Text(
                      'Đang áp dụng: ${p.worldLevel}  (theo cấp nhân vật: ${p.naturalWorldLevel})',
                      style: _white,
                    ),
                    const SizedBox(height: 8),
                    _row('Máu quái', '×${p.mobHpMult}'),
                    _row('Sát thương quái', '×${p.mobDamageMult}'),
                    _row('EXP và đồ rơi', '×${p.rewardMult}'),
                    const SizedBox(height: 8),
                    const Text(
                      'Cấp 1-3: thế giới 1. Cấp 4-6: thế giới 2. Cấp 7-9: thế giới 3. Cấp 10: thế giới 4.\n'
                      'Muốn quái yếu đi thì hạ cấp thế giới trong Cài đặt (EXP và đồ rơi giảm theo).',
                      style: _dim,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _card(Widget child) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0x22FFFFFF),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0x44FFFFFF)),
        ),
        child: child,
      );

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(child: Text(label, style: _dim)),
            Text(value, style: _white),
          ],
        ),
      );
}
