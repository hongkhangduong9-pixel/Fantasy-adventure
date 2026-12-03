import 'package:flutter/material.dart';

import 'atlas_icon.dart';

/// Bộ phụ kiện giao diện nhỏ dùng chung cho bảng chế tạo, câu đố, thanh nhanh (cùng màu với PanelFrame).
const Color uiBorder = Color(0xFF468182);
const Color uiFill = Color(0x22FFFFFF);
const Color uiGood = Color(0xFF7EF3FF);
const Color uiBad = Color(0xFFFF6B6B);

const TextStyle uiWhite = TextStyle(color: Colors.white, fontSize: 13);
const TextStyle uiDim = TextStyle(color: Colors.white60, fontSize: 12);
const TextStyle uiBold = TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold);

/// Nút bấm đơn giản.
class UiBtn extends StatelessWidget {
  const UiBtn({super.key, required this.label, required this.onTap, this.enabled = true, this.accent = false});

  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: accent ? const Color(0xFF2B7A80) : const Color(0xFF1B3D42),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: accent ? uiGood : uiBorder),
          ),
          child: Text(label, style: uiBold, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

/// Khung mờ đựng nội dung.
class UiBox extends StatelessWidget {
  const UiBox({super.key, required this.child, this.padding = const EdgeInsets.all(10)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: uiFill,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0x44FFFFFF)),
      ),
      child: child,
    );
  }
}

/// Một ô vật phẩm (khung ô + biểu tượng + số lượng).
class UiSlot extends StatelessWidget {
  const UiSlot({super.key, this.icon, this.count, this.selected = false, this.onTap, this.size = 46, this.dim = false});

  final String? icon;
  final int? count;
  final bool selected;
  final VoidCallback? onTap;
  final double size;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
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
            if (icon != null)
              Padding(
                padding: EdgeInsets.all(size * 0.14),
                child: Opacity(opacity: dim ? 0.35 : 1, child: AtlasIcon(icon!, size: size * 0.72)),
              ),
            if (count != null && count! > 1)
              Positioned(
                right: 3,
                bottom: 1,
                child: Text(
                  '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    shadows: [Shadow(color: Colors.black, blurRadius: 2)],
                  ),
                ),
              ),
            if (selected)
              Image.asset(
                'assets/ui/slot_selected.png',
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                errorBuilder: (context, error, stack) => Container(
                  decoration: BoxDecoration(border: Border.all(color: uiGood, width: 2)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
