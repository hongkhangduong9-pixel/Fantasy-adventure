import 'package:flutter/material.dart';

import '../game/gameplay.dart';
import '../game/items.dart';
import 'ui_kit.dart';

/// Nút "Dùng" và "Thanh nhanh" hiện dưới mô tả vật phẩm trong bảng Túi đồ.
class ItemActions extends StatelessWidget {
  const ItemActions({super.key, required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context) {
    if (!(itemDefs[itemId]?.usable ?? false)) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: Gameplay.state,
      builder: (context, _) {
        final inQuick = Gameplay.state.quick.contains(itemId);
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              UiBtn(label: 'Dùng', accent: true, onTap: () => Gameplay.session.useItem(itemId)),
              UiBtn(
                label: inQuick ? 'Gỡ khỏi thanh nhanh' : 'Gắn thanh nhanh',
                onTap: () => Gameplay.toggleQuick(itemId),
              ),
            ],
          ),
        );
      },
    );
  }
}
