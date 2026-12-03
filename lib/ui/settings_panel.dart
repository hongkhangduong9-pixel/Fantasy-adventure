import 'package:flutter/material.dart';

import '../game/game_state.dart';

const TextStyle _dim = TextStyle(color: Colors.white54, fontSize: 12);

/// Menu Cài đặt. Có công tắc kiểm tra, tiếng bíp hội thoại và hạ cấp thế giới; âm thanh, độ khó, lưu game để các giai đoạn sau.
class SettingsPanel extends StatelessWidget {
  const SettingsPanel({super.key, required this.session});

  final GameState session;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        _switch('Hiện FPS', 'Số khung hình mỗi giây, để kiểm tra độ mượt.', session.showFps),
        _switch(
          'Hiện ô va chạm',
          'Tô đỏ các ô bị chặn và vẽ khung chân Toàn, để kiểm tra đường đi.',
          session.showCollision,
        ),
        _switch(
          'Tiếng bíp hội thoại',
          'Phát tiếng bíp khi chữ trong hộp thoại chạy ra.',
          session.dialogueBeep,
        ),
        _worldLevel(),
        const SizedBox(height: 6),
        const Text('Âm thanh, độ khó và lưu game sẽ có ở các giai đoạn sau.', style: _dim),
      ],
    );
  }

  /// Hạ cấp thế giới để quái yếu đi (EXP và đồ rơi giảm theo). Không tăng cao hơn cấp theo nhân vật.
  Widget _worldLevel() {
    final p = session.progress;
    return AnimatedBuilder(
      animation: p,
      builder: (context, _) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
        decoration: BoxDecoration(
          color: const Color(0x22FFFFFF),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0x44FFFFFF)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Cấp thế giới: ${p.worldLevel} (tối đa ${p.naturalWorldLevel})',
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                  const Text('Hạ xuống thì quái yếu đi, EXP và đồ rơi cũng giảm.', style: _dim),
                ],
              ),
            ),
            IconButton(
              onPressed: p.worldLevel > 1 ? () => p.setWorldLevelDown(p.worldLevelDown + 1) : null,
              icon: const Icon(Icons.remove_circle_outline, color: Colors.white),
            ),
            IconButton(
              onPressed: p.worldLevelDown > 0 ? () => p.setWorldLevelDown(p.worldLevelDown - 1) : null,
              icon: const Icon(Icons.add_circle_outline, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _switch(String title, String sub, ValueNotifier<bool> value) {
    return ValueListenableBuilder<bool>(
      valueListenable: value,
      builder: (context, on, _) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
        decoration: BoxDecoration(
          color: const Color(0x22FFFFFF),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0x44FFFFFF)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                  Text(sub, style: _dim),
                ],
              ),
            ),
            Switch(value: on, onChanged: (v) => value.value = v),
          ],
        ),
      ),
    );
  }
}
