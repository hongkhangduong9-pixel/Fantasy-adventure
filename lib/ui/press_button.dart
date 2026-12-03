import 'package:flutter/material.dart';

/// Nút ảnh phản ứng ngay khi chạm xuống (dùng sự kiện chạm thô nên nhiều ngón cùng lúc vẫn chạy).
/// [onDown] gọi khi chạm xuống, [onUp] gọi khi nhả ra (dùng cho nút giữ như chạy nhanh).
class PressButton extends StatefulWidget {
  const PressButton({
    super.key,
    required this.asset,
    required this.size,
    this.onDown,
    this.onUp,
    this.opacity = 1,
  });

  final String asset;
  final double size;
  final VoidCallback? onDown;
  final VoidCallback? onUp;
  final double opacity;

  @override
  State<PressButton> createState() => _PressButtonState();
}

class _PressButtonState extends State<PressButton> {
  bool _down = false;

  void _set(bool value) {
    if (_down == value) return;
    setState(() => _down = value);
  }

  @override
  void dispose() {
    if (_down) widget.onUp?.call(); // bị gỡ khi đang giữ: coi như nhả
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) {
        _set(true);
        widget.onDown?.call();
      },
      onPointerUp: (_) {
        _set(false);
        widget.onUp?.call();
      },
      onPointerCancel: (_) {
        _set(false);
        widget.onUp?.call();
      },
      child: Opacity(
        opacity: widget.opacity,
        child: AnimatedScale(
          scale: _down ? 0.92 : 1,
          duration: const Duration(milliseconds: 60),
          child: Image.asset(
            widget.asset,
            width: widget.size,
            height: widget.size,
            filterQuality: FilterQuality.medium,
            errorBuilder: (context, error, stack) => Container(
              width: widget.size,
              height: widget.size,
              color: const Color(0x88336666),
            ),
          ),
        ),
      ),
    );
  }
}
