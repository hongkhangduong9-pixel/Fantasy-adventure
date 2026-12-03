import 'package:flutter/material.dart';

import '../game/gameplay.dart';
import '../ui/ui_kit.dart';
import '../ui/atlas_icon.dart';
import 'puzzle.dart';

// ---- mạch nối tiếp / song song: cây các nút
abstract class _N {}

class _Sw extends _N {
  _Sw(this.id);
  final String id;
}

class _Gap extends _N {
  _Gap(this.id);
  final String id;
}

class _Ser extends _N {
  _Ser(this.kids);
  final List<_N> kids;
}

class _Par extends _N {
  _Par(this.kids);
  final List<_N> kids;
}

/// Câu đố NỐI MẠCH KÍN, công tắc NỐI TIẾP / SONG SONG (Mỏ Đá, cần phép Đẩy).
/// 3 màn. Công tắc phải BẬT, chỗ hở phải nối Dây dẫn đồng. Nối tiếp thì mọi nhánh phải thông;
/// song song thì chỉ cần một nhánh thông. Thông mạch thì đèn sáng khi Đẩy dòng điện.
class CircuitPuzzle extends Puzzle {
  const CircuitPuzzle({required String id, required String title}) : super(id, title);

  @override
  Widget buildPanel(BuildContext context, PuzzleContext ctx) => _CircuitPanel(ctx: ctx, id: id);
}

const int _stageCount = 3;

_N _stageTree(int i) {
  switch (i) {
    case 0: // nối tiếp: tất cả phải thông
      return _Ser([_Sw('a'), _Gap('g1'), _Sw('b')]);
    case 1: // công tắc tổng rồi hai nhánh song song
      return _Ser([
        _Sw('c'),
        _Par([
          _Sw('d'),
          _Ser([_Sw('e'), _Gap('g2')]),
        ]),
      ]);
    default: // song song giữa hai chuỗi, rồi công tắc cuối
      return _Ser([
        _Par([
          _Ser([_Sw('f'), _Sw('g')]),
          _Ser([_Sw('h'), _Gap('g3')]),
        ]),
        _Sw('i'),
      ]);
  }
}

String _stageHint(int i) => switch (i) {
      0 => 'Màn 1 - Nối tiếp: dòng điện đi qua từng bộ phận một. Chỉ cần một chỗ hở là cả mạch tắt.',
      1 => 'Màn 2 - Song song: hai đường chạy cạnh nhau, chỉ cần MỘT đường thông là đèn sáng (nhưng công tắc tổng phải bật).',
      _ => 'Màn 3 - Kết hợp: tìm đường thông ngắn nhất. Dây dẫn đồng có hạn!',
    };

class _CircuitPanel extends StatefulWidget {
  const _CircuitPanel({required this.ctx, required this.id});

  final PuzzleContext ctx;
  final String id;

  @override
  State<_CircuitPanel> createState() => _CircuitPanelState();
}

class _CircuitPanelState extends State<_CircuitPanel> {
  late int _stage = (Gameplay.state.puzzleStage['circuit_stage_${widget.id}'] ?? 0).clamp(0, _stageCount - 1).toInt();
  final Map<String, bool> _on = <String, bool>{};
  final Map<String, bool> _filled = <String, bool>{};
  String _msg = '';
  bool _bad = false;
  bool _lit = false;

  @override
  void dispose() {
    // Đóng bảng giữa chừng thì trả lại dây dẫn đã nối ở màn đang làm dở.
    final n = _filled.values.where((v) => v).length;
    if (n > 0) Gameplay.session.inventory.add('copper_wire', n);
    super.dispose();
  }

  bool _conducts(_N n) {
    if (n is _Sw) return _on[n.id] ?? false;
    if (n is _Gap) return _filled[n.id] ?? false;
    if (n is _Ser) return n.kids.every(_conducts);
    if (n is _Par) return n.kids.any(_conducts);
    return false;
  }

  void _tapGap(String id) {
    final inv = widget.ctx.session.inventory;
    setState(() {
      _lit = false;
      if (_filled[id] ?? false) {
        _filled[id] = false;
        inv.add('copper_wire', 1);
        return;
      }
      if (inv.countOf('copper_wire') <= 0) {
        _msg = 'Cần Dây dẫn đồng để nối chỗ hở (chế ở Lò rèn Ampe từ Quặng đồng).';
        _bad = true;
        return;
      }
      inv.remove('copper_wire', 1);
      _filled[id] = true;
      _msg = '';
    });
  }

  void _push() {
    if (!Gameplay.useSkill('day')) return;
    final ok = _conducts(_stageTree(_stage));
    setState(() {
      _lit = ok;
      _bad = !ok;
      _msg = ok ? 'Đèn sáng! Mạch kín rồi.' : 'Mạch còn hở hoặc công tắc đang tắt: đèn không sáng.';
    });
    if (!ok) return;
    if (_stage >= _stageCount - 1) {
      Gameplay.state.puzzleStage['circuit_stage_${widget.id}'] = _stageCount;
      widget.ctx.onSolved();
      return;
    }
    // sang màn tiếp theo (dây đã nối được giữ nguyên là đã dùng)
    Future<void>.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      setState(() {
        _stage++;
        Gameplay.state.puzzleStage['circuit_stage_${widget.id}'] = _stage;
        _on.clear();
        _filled.clear();
        _lit = false;
        _msg = 'Qua màn! Tiếp tục.';
        _bad = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final inv = widget.ctx.session.inventory;
    return AnimatedBuilder(
      animation: inv,
      builder: (context, _) => SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Màn ${_stage + 1}/$_stageCount', style: uiBold),
            const SizedBox(height: 2),
            Text(_stageHint(_stage), style: uiDim),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _end('PIN', false),
                  _wire(),
                  _node(_stageTree(_stage)),
                  _wire(),
                  _end('ĐÈN', _lit),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                UiBtn(label: 'Đẩy dòng điện', accent: true, onTap: _push),
                const SizedBox(width: 12),
                const AtlasIcon('item_day_dan_dong', size: 28),
                const SizedBox(width: 4),
                Text('x${inv.countOf('copper_wire')}', style: uiWhite),
              ],
            ),
            if (_msg.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(_msg, style: TextStyle(color: _bad ? uiBad : uiGood, fontSize: 13)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _wire() => Container(width: 14, height: 3, color: uiBorder);

  Widget _end(String label, bool lit) {
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: lit ? const Color(0xFFFFE36A) : const Color(0x33FFFFFF),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: lit ? Colors.white : uiBorder, width: 2),
        boxShadow: lit ? const [BoxShadow(color: Color(0xAAFFE36A), blurRadius: 12)] : null,
      ),
      child: Text(label, style: TextStyle(color: lit ? Colors.black : Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }

  Widget _node(_N n) {
    if (n is _Sw) {
      final on = _on[n.id] ?? false;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() {
          _on[n.id] = !on;
          _lit = false;
        }),
        child: Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? const Color(0x4400FF88) : const Color(0x44FF4444),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: on ? const Color(0xFF55FFAA) : uiBad, width: 2),
          ),
          child: Text(on ? 'BẬT' : 'TẮT', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
        ),
      );
    }
    if (n is _Gap) {
      final filled = _filled[n.id] ?? false;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _tapGap(n.id),
        child: Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0x22FFAA33),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFFFAA33), width: 2),
          ),
          child: filled
              ? const AtlasIcon('item_day_dan_dong', size: 32)
              : const Text('HỞ', style: TextStyle(color: Color(0xFFFFAA33), fontSize: 12, fontWeight: FontWeight.bold)),
        ),
      );
    }
    if (n is _Ser) {
      final kids = <Widget>[];
      for (var i = 0; i < n.kids.length; i++) {
        if (i > 0) kids.add(_wire());
        kids.add(_node(n.kids[i]));
      }
      return Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: kids);
    }
    if (n is _Par) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: const BoxDecoration(
          border: Border(
            left: BorderSide(color: uiBorder, width: 3),
            right: BorderSide(color: uiBorder, width: 3),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final k in n.kids)
              Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: _node(k)),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }
}
