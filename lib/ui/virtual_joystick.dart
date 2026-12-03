import 'package:flutter/material.dart';

import '../config.dart';
import '../game/joystick_controller.dart';

/// Joystick ảo bên trái màn hình (spec mục 3).
///
/// Dùng [Listener] (sự kiện chạm thô) nên không bị cử chỉ "phải trượt tối thiểu" làm trễ,
/// và nhiều ngón chạm cùng lúc vẫn chạy: một ngón gạt, ngón kia bấm nút.
class VirtualJoystick extends StatefulWidget {
  const VirtualJoystick({super.key, required this.controller});

  final JoystickController controller;

  @override
  State<VirtualJoystick> createState() => _VirtualJoystickState();
}

class _VirtualJoystickState extends State<VirtualJoystick> {
  static const double _size = GameConfig.joystickSize;
  static const double _baseSize = _size * 0.86;
  static const double _knobSize = _size * 0.40;

  /// Núm gạt đi được tối đa bao xa tính từ tâm.
  static const double _radius = (_size - _knobSize) / 2;

  /// Chỉ nhận một ngón cho joystick, các ngón khác bỏ qua.
  int? _pointer;
  Offset _offset = Offset.zero;

  void _drag(Offset local) {
    var d = local - const Offset(_size / 2, _size / 2);
    final dist = d.distance;
    if (dist > _radius) d = d * (_radius / dist);
    widget.controller
      ..dx = d.dx / _radius
      ..dy = d.dy / _radius;
    setState(() => _offset = d);
  }

  void _release() {
    widget.controller.resetStick();
    setState(() {
      _pointer = null;
      _offset = Offset.zero;
    });
  }

  @override
  void dispose() {
    widget.controller.resetStick();
    super.dispose();
  }

  /// Ảnh PNG; thiếu ảnh thì vẽ hình tròn thay thế (không crash).
  Widget _art(String path, double size, {required bool base}) {
    return Image.asset(
      path,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (context, error, stack) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: base ? const Color(0x66FFFFFF) : const Color(0xCC39D0FF),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (_pointer != null) return;
        _pointer = e.pointer;
        _drag(e.localPosition);
      },
      onPointerMove: (e) {
        if (e.pointer == _pointer) _drag(e.localPosition);
      },
      onPointerUp: (e) {
        if (e.pointer == _pointer) _release();
      },
      onPointerCancel: (e) {
        if (e.pointer == _pointer) _release();
      },
      child: SizedBox(
        width: _size,
        height: _size,
        child: Opacity(
          opacity: 0.9,
          child: Stack(
            alignment: Alignment.center,
            children: [
              _art('assets/ui/joystick_base.png', _baseSize, base: true),
              Transform.translate(
                offset: _offset,
                child: _art('assets/ui/joystick_knob.png', _knobSize, base: false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
