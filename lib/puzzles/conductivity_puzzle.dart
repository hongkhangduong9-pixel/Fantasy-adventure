import 'package:flutter/material.dart';

import '../game/items.dart';
import '../config.dart';
import '../game/gameplay.dart';
import '../ui/ui_kit.dart';
import 'puzzle.dart';

/// Một vị trí cần lắp vật liệu: [needConductor] true = phải dẫn điện, false = phải cách điện.
class ConductivitySlot {
  const ConductivitySlot(this.name, this.needConductor);

  final String name;
  final bool needConductor;
}

/// Câu đố DẪN ĐIỆN / CÁCH ĐIỆN (Rừng Khô, cần phép Hút): lắp vật liệu đúng chỗ, rồi Hút điện.
/// Chỗ cần truyền điện thì lắp kim loại, chỗ Toàn chạm vào thì lắp vật cách điện, lắp sai thì bị giật.
class ConductivityPuzzle extends Puzzle {
  const ConductivityPuzzle({required String id, required String title, required this.story, required this.slots})
      : super(id, title);

  final String story;
  final List<ConductivitySlot> slots;

  @override
  Widget buildPanel(BuildContext context, PuzzleContext ctx) => _ConductivityPanel(puzzle: this, ctx: ctx);
}

class _ConductivityPanel extends StatefulWidget {
  const _ConductivityPanel({required this.puzzle, required this.ctx});

  final ConductivityPuzzle puzzle;
  final PuzzleContext ctx;

  @override
  State<_ConductivityPanel> createState() => _ConductivityPanelState();
}

class _ConductivityPanelState extends State<_ConductivityPanel> {
  late final List<String?> _chosen = List<String?>.filled(widget.puzzle.slots.length, null);
  int _sel = 0;
  String _msg = '';
  bool _bad = false;

  int _used(String id) => _chosen.where((e) => e == id).length;

  String _name(String id) => itemDefs[id]?.name ?? id;

  void _pick(String id, int owned) {
    if (owned - _used(id) <= 0) return;
    setState(() {
      _chosen[_sel] = id;
      final next = _chosen.indexOf(null);
      if (next >= 0) _sel = next;
      _msg = '';
    });
  }

  void _tapSlot(int i) {
    setState(() {
      if (_sel == i && _chosen[i] != null) {
        _chosen[i] = null;
      } else {
        _sel = i;
      }
    });
  }

  void _test() {
    if (_chosen.any((e) => e == null)) {
      setState(() {
        _msg = 'Còn ô trống. Lắp đủ các ô rồi hãy Hút điện.';
        _bad = true;
      });
      return;
    }
    if (!Gameplay.useSkill('hut')) return;
    final slots = widget.puzzle.slots;
    for (var i = 0; i < slots.length; i++) {
      final id = _chosen[i]!;
      final conducts = ItemMaterial.conductors.contains(id);
      if (conducts != slots[i].needConductor) {
        Gameplay.hurt(CraftConfig.shockDamage);
        setState(() {
          _bad = true;
          _msg = slots[i].needConductor
              ? '"${slots[i].name}" làm bằng ${_name(id)} không dẫn điện, điện không chạy qua được.'
              : 'Giật điện! "${slots[i].name}" làm bằng ${_name(id)} dẫn điện, điện truyền sang người.';
        });
        return;
      }
    }
    setState(() {
      _bad = false;
      _msg = 'Điện chạy thông suốt, Toàn không bị giật!';
    });
    widget.ctx.onSolved();
  }

  @override
  Widget build(BuildContext context) {
    final inv = widget.ctx.session.inventory;
    return AnimatedBuilder(
      animation: inv,
      builder: (context, _) {
        final mats = <String>[];
        for (final s in inv.slots) {
          if (s != null && ItemMaterial.isMaterial(s.id) && !mats.contains(s.id)) mats.add(s.id);
        }
        return SingleChildScrollView(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: _left()),
              const SizedBox(width: 10),
              Expanded(flex: 4, child: _right(inv.countOf, mats)),
            ],
          ),
        );
      },
    );
  }

  Widget _left() {
    final slots = widget.puzzle.slots;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.puzzle.story, style: uiDim),
        const SizedBox(height: 8),
        for (var i = 0; i < slots.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                UiSlot(
                  icon: _chosen[i] == null ? null : itemDefs[_chosen[i]!]?.icon,
                  selected: i == _sel,
                  onTap: () => _tapSlot(i),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${i + 1}. ${slots[i].name}${_chosen[i] == null ? '' : ': ${_name(_chosen[i]!)}'}',
                    style: i == _sel ? uiBold : uiWhite,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _right(int Function(String) owned, List<String> mats) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Vật liệu trong túi (chạm ô bên trái rồi chọn):', style: uiDim),
        const SizedBox(height: 6),
        if (mats.isEmpty)
          const Text('Chưa có vật liệu nào. Nhặt Thanh kim loại, Thanh gỗ quanh phế tích.', style: uiWhite)
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final id in mats)
                UiSlot(
                  icon: itemDefs[id]?.icon,
                  count: owned(id) - _used(id),
                  dim: owned(id) - _used(id) <= 0,
                  onTap: () => _pick(id, owned(id)),
                ),
            ],
          ),
        const SizedBox(height: 10),
        UiBtn(label: 'Hút điện', accent: true, onTap: _test),
        if (_msg.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(_msg, style: TextStyle(color: _bad ? uiBad : uiGood, fontSize: 13)),
        ],
      ],
    );
  }
}
