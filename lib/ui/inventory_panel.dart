import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../game/inventory.dart';
import '../game/items.dart';
import 'atlas_icon.dart';
import 'item_actions.dart';

const TextStyle _white = TextStyle(color: Colors.white, fontSize: 13);
const TextStyle _dim = TextStyle(color: Colors.white54, fontSize: 12);

/// Menu Túi đồ: lưới 24 ô, chạm một ô để xem chi tiết (spec mục 6.1).
class InventoryPanel extends StatefulWidget {
  const InventoryPanel({super.key, required this.session});

  final GameState session;

  @override
  State<InventoryPanel> createState() => _InventoryPanelState();
}

class _InventoryPanelState extends State<InventoryPanel> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final inv = widget.session.inventory;
    return AnimatedBuilder(
      animation: inv,
      builder: (context, _) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 6, child: LayoutBuilder(builder: (context, c) => _grid(inv, c))),
          const SizedBox(width: 12),
          Expanded(flex: 4, child: _details(inv)),
        ],
      ),
    );
  }

  Widget _grid(Inventory inv, BoxConstraints c) {
    const cols = 6;
    const rows = 4;
    const gap = 6.0;
    final fit = math.min(
      (c.maxWidth - gap * (cols - 1)) / cols,
      (c.maxHeight - gap * (rows - 1)) / rows,
    );
    final size = fit.clamp(24.0, 64.0).toDouble();
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var r = 0; r < rows; r++)
            Padding(
              padding: EdgeInsets.only(bottom: r == rows - 1 ? 0 : gap),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var col = 0; col < cols; col++)
                    Padding(
                      padding: EdgeInsets.only(right: col == cols - 1 ? 0 : gap),
                      child: _slot(inv, r * cols + col, size),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _slot(Inventory inv, int i, double size) {
    final stack = inv.slots[i];
    final def = stack == null ? null : itemDefs[stack.id];
    return GestureDetector(
      onTap: () => setState(() => _selected = i),
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/ui/slot_frame.png',
              fit: BoxFit.fill,
              filterQuality: FilterQuality.medium,
              errorBuilder: (context, error, stack) => Container(color: const Color(0x33FFFFFF)),
            ),
            if (def != null)
              Padding(
                padding: EdgeInsets.all(size * 0.14),
                child: AtlasIcon(def.icon, size: size * 0.72),
              ),
            if (stack != null && stack.count > 1)
              Positioned(
                right: 3,
                bottom: 1,
                child: Text(
                  '${stack.count}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    shadows: [Shadow(color: Colors.black, blurRadius: 2)],
                  ),
                ),
              ),
            if (i == _selected)
              Image.asset(
                'assets/ui/slot_selected.png',
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                errorBuilder: (context, error, stack) => const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _details(Inventory inv) {
    final stack = inv.slots[_selected];
    final def = stack == null ? null : itemDefs[stack.id];
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0x22FFFFFF),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0x44FFFFFF)),
      ),
      child: (stack == null || def == null)
          ? const Center(
              child: Text(
                'Ô trống.\nNhặt vật phẩm trên đường để bỏ vào túi.',
                textAlign: TextAlign.center,
                style: _dim,
              ),
            )
          : SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AtlasIcon(def.icon, size: 40),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          def.name,
                          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(def.desc, style: _white),
                  const SizedBox(height: 8),
                  Text('Số lượng: ${stack.count}', style: _dim),
                                  ItemActions(itemId: stack.id),
                ],
              ),
            ),
    );
  }
}
