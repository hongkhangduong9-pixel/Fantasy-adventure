import 'package:flutter/material.dart';

import '../combat/skills.dart';
import '../game/game_state.dart';

const TextStyle _white = TextStyle(color: Colors.white, fontSize: 13);
const TextStyle _dim = TextStyle(color: Colors.white54, fontSize: 12);

/// Menu Kỹ năng: xem kỹ năng đã học, bậc thành thạo, gắn vào ba nút trên màn hình (spec mục 6.2).
class SkillsPanel extends StatelessWidget {
  const SkillsPanel({super.key, required this.session});

  final GameState session;

  @override
  Widget build(BuildContext context) {
    final book = session.skills;
    return AnimatedBuilder(
      animation: book,
      builder: (context, _) => ListView(
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Học phép bằng cách chiến đấu: nhặt Tàn dư năng lực từ xác thú ở từng khu, đạt cấp yêu cầu. '
              'Chạm số 1, 2, 3 để gắn kỹ năng vào nút tương ứng. Dùng trúng nhiều lần để lên bậc thành thạo '
              '(mạnh hơn, tốn ít thể lực hơn).',
              style: _dim,
            ),
          ),
          for (final id in SkillId.values) _skillRow(book, id),
        ],
      ),
    );
  }

  Widget _skillRow(SkillBook book, SkillId id) {
    final def = skillDefs[id]!;
    final open = book.isUnlocked(id);
    final next = book.nextTierAt(id);
    return Opacity(
      opacity: open ? 1 : 0.6,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0x22FFFFFF),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: open ? const Color(0xFF7EF3FF) : const Color(0x44FFFFFF)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Image.asset(
              def.icon,
              width: 48,
              height: 48,
              filterQuality: FilterQuality.medium,
              errorBuilder: (context, error, stack) => const SizedBox(width: 48, height: 48),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    open ? '${def.name}  (bậc ${book.mastery(id)})' : '${def.name}  (chưa học)',
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(def.desc, style: _white),
                  const SizedBox(height: 2),
                  if (open)
                    Text(
                      'Thể lực ${book.costOf(id).round()}  -  Hồi chiêu ${def.cooldown}s  -  '
                      'Dùng trúng ${book.uses[id]}${next == null ? ' (bậc tối đa)' : ' / $next để lên bậc'}',
                      style: _dim,
                    )
                  else
                    Text('Điều kiện: ${def.unlockHint}', style: const TextStyle(color: Color(0xFFF4D03F), fontSize: 12)),
                ],
              ),
            ),
            if (open) ...[
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < book.slots.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: _slotChip(book, i, id),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _slotChip(SkillBook book, int slot, SkillId id) {
    final on = book.slots[slot] == id;
    return GestureDetector(
      onTap: () => book.equip(slot, on ? null : id),
      child: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? const Color(0xFF36D7FF) : const Color(0x33FFFFFF),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: on ? Colors.white : const Color(0x66FFFFFF)),
        ),
        child: Text(
          '${slot + 1}',
          style: TextStyle(
            color: on ? const Color(0xFF0B0E1A) : Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}
