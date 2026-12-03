import 'package:flutter/material.dart';

import '../game/items.dart';
import '../ui/atlas_icon.dart';
import '../game/gameplay.dart';
import '../ui/ui_kit.dart';
import 'puzzle.dart';

/// Câu đố CỘT THU LÔI DẪN SÉT (Đầm Lầy Sấm, cần phép Gọi sét).
/// Đặt các Thanh kim loại thành chuỗi liền nhau từ chỗ đám mây giông tới bàn thờ. Không đặt lên nước
/// (sét lan xuống nước) hay cây khô (cháy). Gọi sét: sét đánh vào cột cạnh đám mây rồi chạy dọc chuỗi cột.
class LightningRodPuzzle extends Puzzle {
  const LightningRodPuzzle({required String id, required String title}) : super(id, title);

  @override
  Widget buildPanel(BuildContext context, PuzzleContext ctx) => _RodPanel(ctx: ctx);
}

const int _cols = 4;
const int _rows = 3;

/// 'S' đám mây giông, 'A' bàn thờ, 'W' nước, 'T' cây khô. Ô khác là đất trống.
const Map<String, String> _terrain = {
  '0,1': 'S',
  '3,1': 'A',
  '1,1': 'W',
  '1,0': 'T',
};

class _RodPanel extends StatefulWidget {
  const _RodPanel({required this.ctx});

  final PuzzleContext ctx;

  @override
  State<_RodPanel> createState() => _RodPanelState();
}

class _RodPanelState extends State<_RodPanel> {
  final Set<String> _rods = <String>{};
  String _msg = '';
  bool _bad = false;

  String _k(int x, int y) => '$x,$y';

  bool _adjacentTo(int x, int y, String kind) {
    for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      if (_terrain[_k(x + d.$1, y + d.$2)] == kind) return true;
    }
    return false;
  }

  void _tap(int x, int y, int owned) {
    final key = _k(x, y);
    if (_terrain.containsKey(key)) {
      final t = _terrain[key];
      setState(() {
        _bad = true;
        _msg = switch (t) {
          'W' => 'Không đặt cột lên nước: sét sẽ lan xuống nước.',
          'T' => 'Cây khô gặp sét sẽ cháy. Đừng đặt cột ở đây.',
          _ => 'Chỗ này không đặt cột được.',
        };
      });
      return;
    }
    setState(() {
      _msg = '';
      if (_rods.contains(key)) {
        _rods.remove(key);
      } else if (_rods.length < owned) {
        _rods.add(key);
      } else {
        _bad = true;
        _msg = 'Hết Thanh kim loại. Tìm thêm quanh đầm lầy hoặc phế tích Rừng Khô.';
      }
    });
  }

  void _call() {
    if (!Gameplay.useSkill('goi_set')) return;
    // các cột có sét đánh vào: cột cạnh đám mây, rồi lan sang cột kề nhau
    final reached = <String>{};
    final queue = <String>[];
    for (final r in _rods) {
      final p = r.split(',');
      if (_adjacentTo(int.parse(p[0]), int.parse(p[1]), 'S')) {
        reached.add(r);
        queue.add(r);
      }
    }
    if (reached.isEmpty) {
      setState(() {
        _bad = true;
        _msg = 'Sét không có chỗ đánh xuống. Đặt một cột ngay cạnh đám mây giông.';
      });
      return;
    }
    while (queue.isNotEmpty) {
      final cur = queue.removeLast().split(',');
      final cx = int.parse(cur[0]);
      final cy = int.parse(cur[1]);
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final nk = _k(cx + d.$1, cy + d.$2);
        if (_rods.contains(nk) && reached.add(nk)) queue.add(nk);
      }
    }
    final hitAltar = reached.any((r) {
      final p = r.split(',');
      return _adjacentTo(int.parse(p[0]), int.parse(p[1]), 'A');
    });
    if (!hitAltar) {
      setState(() {
        _bad = true;
        _msg = 'Sét đánh xuống nhưng dừng giữa chừng. Các cột phải nối liền nhau tới bàn thờ.';
      });
      return;
    }
    setState(() {
      _bad = false;
      _msg = 'Sét chạy dọc các cột và đánh trúng bàn thờ!';
    });
    widget.ctx.onSolved();
  }

  @override
  Widget build(BuildContext context) {
    final inv = widget.ctx.session.inventory;
    return AnimatedBuilder(
      animation: inv,
      builder: (context, _) {
        final owned = inv.countOf('metal_rod');
        return SingleChildScrollView(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  for (var y = 0; y < _rows; y++)
                    Row(children: [for (var x = 0; x < _cols; x++) _cell(x, y, owned)]),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Nối đám mây giông với bàn thờ bằng một chuỗi cột thu lôi liền nhau. '
                      'Chạm ô trống để đặt hoặc nhấc cột.',
                      style: uiDim,
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                      const AtlasIcon('item_thanh_kim_loai', size: 28),
                      const SizedBox(width: 6),
                      Text('Đã đặt ${_rods.length} / có $owned', style: uiWhite),
                    ]),
                    const SizedBox(height: 10),
                    UiBtn(label: 'Gọi sét', accent: true, onTap: _call),
                    if (_msg.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(_msg, style: TextStyle(color: _bad ? uiBad : uiGood, fontSize: 13)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _cell(int x, int y, int owned) {
    final t = _terrain[_k(x, y)];
    final hasRod = _rods.contains(_k(x, y));
    Color bg = const Color(0x33FFFFFF);
    String label = '';
    switch (t) {
      case 'S':
        bg = const Color(0x886644CC);
        label = 'Mây\ngiông';
      case 'A':
        bg = const Color(0x88CCAA33);
        label = 'Bàn\nthờ';
      case 'W':
        bg = const Color(0x882277CC);
        label = 'Nước';
      case 'T':
        bg = const Color(0x88774422);
        label = 'Cây\nkhô';
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _tap(x, y, owned),
      child: Container(
        width: 62,
        height: 62,
        margin: const EdgeInsets.all(2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: hasRod ? const Color(0xFFFFE36A) : uiBorder, width: hasRod ? 2 : 1),
        ),
        child: hasRod
            ? AtlasIcon(itemDefs['metal_rod']?.icon ?? 'item_thanh_kim_loai', size: 40)
            : Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 11)),
      ),
    );
  }
}
