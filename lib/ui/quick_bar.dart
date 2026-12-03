import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../game/items.dart';
import '../game/gameplay.dart';
import 'ui_kit.dart';

/// Thanh nhanh 4 ô (spec mục 6.1) cho thức ăn, thuốc và dụng cụ. Gắn vật phẩm vào thanh từ bảng Túi đồ.
/// Chạm một ô để dùng ngay (đồ ăn, thuốc) hoặc xem mô tả (dụng cụ).
class QuickBar extends StatelessWidget {
  const QuickBar({super.key, required this.session});

  final GameState session;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([session.inventory, Gameplay.state]),
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 4; i++) _slot(i),
          ],
        );
      },
    );
  }

  Widget _slot(int i) {
    final id = Gameplay.state.quick[i];
    final owned = id == null ? 0 : session.inventory.countOf(id);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: UiSlot(
        icon: id == null ? null : itemDefs[id]?.icon,
        count: id == null ? null : owned,
        dim: id != null && owned <= 0,
        size: 44,
        onTap: id == null ? null : () => Gameplay.useQuick(i),
      ),
    );
  }
}
