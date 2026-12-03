import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../game/quest.dart';

const TextStyle _dim = TextStyle(color: Colors.white54, fontSize: 12);

/// Menu Nhiệm vụ: nhiệm vụ đang làm ở trên (chính viền vàng), đã hoàn thành ở dưới.
class QuestPanel extends StatelessWidget {
  const QuestPanel({super.key, required this.session});

  final GameState session;

  @override
  Widget build(BuildContext context) {
    final log = session.quests;
    return AnimatedBuilder(
      animation: log,
      builder: (context, _) {
        final current = log.questsIn({QuestState.active, QuestState.ready});
        final done = log.questsIn({QuestState.done});
        if (current.isEmpty && done.isEmpty) {
          return const Center(
            child: Text(
              'Chưa có nhiệm vụ nào. Hãy vào làng, nói chuyện với mọi người.',
              style: _dim,
              textAlign: TextAlign.center,
            ),
          );
        }
        return ListView(
          children: [
            for (final q in current) _card(log, q),
            if (done.isNotEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(2, 8, 2, 4),
                child: Text('Đã hoàn thành', style: _dim),
              ),
            for (final q in done) _card(log, q),
          ],
        );
      },
    );
  }

  Widget _card(QuestLog log, QuestDef q) {
    final state = log.stateOf(q.id);
    final finished = state == QuestState.done;
    final ready = state == QuestState.ready;
    final accent = q.isMain ? const Color(0xFFE6C34A) : const Color(0xFF468182);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: const Color(0x22FFFFFF),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: q.isMain ? accent : const Color(0x44FFFFFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(3)),
                child: Text(
                  q.isMain ? 'Chính' : 'Phụ',
                  style: const TextStyle(color: Color(0xFF0B0E1A), fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  q.title,
                  style: TextStyle(
                    color: finished ? Colors.white54 : Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(q.desc, style: _dim),
          const SizedBox(height: 6),
          for (final o in q.objectives) _objective(log, o, finished),
          if (ready)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Đã xong! Quay về gặp ${q.turnIn}.',
                style: const TextStyle(color: Color(0xFF7EF3FF), fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }

  Widget _objective(QuestLog log, QuestObjective o, bool finished) {
    final ok = finished || log.objectiveDone(o);
    final count = o.need > 1 ? '  (${log.progressOf(o)}/${o.need})' : '';
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_box : Icons.check_box_outline_blank,
            size: 16,
            color: ok ? const Color(0xFF7EF3FF) : Colors.white54,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '${o.text}$count',
              style: TextStyle(color: ok ? Colors.white54 : Colors.white, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dòng nhắc nhiệm vụ ở góc trên trái, dưới thanh máu: tên nhiệm vụ và việc cần làm tiếp theo.
class QuestTracker extends StatelessWidget {
  const QuestTracker({super.key, required this.session});

  final GameState session;

  @override
  Widget build(BuildContext context) {
    final log = session.quests;
    return AnimatedBuilder(
      animation: log,
      builder: (context, _) {
        final q = log.tracked();
        if (q == null) return const SizedBox.shrink();
        String line;
        if (log.stateOf(q.id) == QuestState.ready) {
          line = 'Quay về gặp ${q.turnIn}';
        } else {
          QuestObjective? next;
          for (final o in q.objectives) {
            if (!log.objectiveDone(o)) {
              next = o;
              break;
            }
          }
          if (next == null) {
            line = '';
          } else if (next.need > 1) {
            line = '${next.text} (${log.progressOf(next)}/${next.need})';
          } else {
            line = next.text;
          }
        }
        return IgnorePointer(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xAA0B0E1A),
                border: Border.all(color: const Color(0x66468182)),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    q.title,
                    style: const TextStyle(color: Color(0xFFE6C34A), fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  if (line.isNotEmpty) Text(line, style: const TextStyle(color: Colors.white, fontSize: 11)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
