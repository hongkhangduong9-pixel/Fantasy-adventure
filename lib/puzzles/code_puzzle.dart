import 'package:flutter/material.dart';

import '../game/gameplay.dart';
import '../ui/ui_kit.dart';
import 'puzzle.dart';

/// Câu đố MẬT KHẨU: nhập số khóa, manh mối nằm trong các ghi chép của dân cũ rải rác trên map.
class CodePuzzle extends Puzzle {
  const CodePuzzle({required String id, required String title, required this.code, required this.clue})
      : super(id, title);

  /// Dãy số đúng (ví dụ '3768').
  final String code;

  /// Gợi ý ngắn hiện bên cạnh bàn phím.
  final String clue;

  @override
  Widget buildPanel(BuildContext context, PuzzleContext ctx) => _CodePanel(puzzle: this, ctx: ctx);
}

class _CodePanel extends StatefulWidget {
  const _CodePanel({required this.puzzle, required this.ctx});

  final CodePuzzle puzzle;
  final PuzzleContext ctx;

  @override
  State<_CodePanel> createState() => _CodePanelState();
}

class _CodePanelState extends State<_CodePanel> {
  String _typed = '';
  String _msg = '';
  bool _bad = false;

  void _press(String d) {
    if (_typed.length >= widget.puzzle.code.length) return;
    setState(() {
      _typed += d;
      _msg = '';
    });
  }

  void _back() => setState(() {
        if (_typed.isNotEmpty) _typed = _typed.substring(0, _typed.length - 1);
      });

  void _enter() {
    if (_typed == widget.puzzle.code) {
      setState(() {
        _bad = false;
        _msg = 'Khóa kêu lách cách và bật mở!';
      });
      widget.ctx.onSolved();
    } else {
      setState(() {
        _bad = true;
        _msg = 'Sai mã. Đọc lại các ghi chép của dân cũ.';
        _typed = '';
      });
    }
  }

  Widget _key(String label, VoidCallback onTap) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 56,
        height: 38,
        margin: const EdgeInsets.all(3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF1B3D42),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: uiBorder),
        ),
        child: Text(label, style: uiBold),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final len = widget.puzzle.code.length;
    return SingleChildScrollView(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < len; i++)
                    Container(
                      width: 40,
                      height: 44,
                      margin: const EdgeInsets.all(3),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0x33000000),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: uiGood),
                      ),
                      child: Text(i < _typed.length ? _typed[i] : '-', style: const TextStyle(color: Colors.white, fontSize: 22)),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              for (final row in const [
                ['1', '2', '3'],
                ['4', '5', '6'],
                ['7', '8', '9'],
              ])
                Row(mainAxisSize: MainAxisSize.min, children: [for (final d in row) _key(d, () => _press(d))]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                _key('Xóa', _back),
                _key('0', () => _press('0')),
                _key('Mở', _enter),
              ]),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.puzzle.clue, style: uiDim),
                if (_msg.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(_msg, style: TextStyle(color: _bad ? uiBad : uiGood, fontSize: 13)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
