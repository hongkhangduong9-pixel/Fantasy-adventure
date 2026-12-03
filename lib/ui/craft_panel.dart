import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../game/items.dart';
import '../crafting/recipes.dart';
import '../game/gameplay.dart';
import 'ui_kit.dart';

/// Bảng chế tạo của một nơi (bàn thủ công, lò rèn, bếp lửa): danh sách công thức bên trái, chi tiết bên phải.
/// Ở lửa trại có thêm nút Ngồi nghỉ để hồi đầy máu và thể lực.
class CraftPanel extends StatefulWidget {
  const CraftPanel({super.key, required this.session, required this.station});

  final GameState session;
  final CraftStation station;

  @override
  State<CraftPanel> createState() => _CraftPanelState();
}

class _CraftPanelState extends State<CraftPanel> {
  int _sel = 0;

  List<Recipe> get _list => [for (final r in craftRecipes) if (r.station == widget.station) r];

  String _name(String id) => itemDefs[id]?.name ?? id;

  String _lockHint(Recipe r) => switch (r.group) {
        'ampe' => 'Học từ Ampe: giúp ông ấy trước',
        'om' => 'Học từ Bà Ôm: giúp bà ấy trước',
        'fara' => 'Học từ Chú Fara: giúp chú ấy trước',
        _ => 'Chưa biết công thức',
      };

  @override
  Widget build(BuildContext context) {
    final inv = widget.session.inventory;
    return AnimatedBuilder(
      animation: Listenable.merge([inv, Gameplay.state]),
      builder: (context, _) {
        final list = _list;
        if (_sel >= list.length) _sel = 0;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 4, child: _recipeList(list)),
            const SizedBox(width: 10),
            Expanded(flex: 5, child: _detail(list)),
          ],
        );
      },
    );
  }

  Widget _recipeList(List<Recipe> list) {
    return ListView(
      children: [
        if (widget.station == CraftStation.stove) ...[
          UiBtn(label: 'Ngồi nghỉ (hồi đầy máu và thể lực)', onTap: Gameplay.rest),
          const SizedBox(height: 8),
        ],
        for (var i = 0; i < list.length; i++) _row(i, list[i]),
      ],
    );
  }

  Widget _row(int i, Recipe r) {
    final learned = Gameplay.isLearned(r);
    final can = learned && Gameplay.hasAll(r.inputs);
    final def = itemDefs[r.out];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _sel = i),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: i == _sel ? const Color(0x3326A6AE) : uiFill,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: i == _sel ? uiGood : const Color(0x44FFFFFF)),
        ),
        child: Row(
          children: [
            UiSlot(icon: def?.icon, size: 40, dim: !learned),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                learned ? _name(r.out) : '${_name(r.out)} (khóa)',
                style: TextStyle(color: can ? uiGood : Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detail(List<Recipe> list) {
    if (list.isEmpty) return const SizedBox.shrink();
    final r = list[_sel];
    final def = itemDefs[r.out];
    final learned = Gameplay.isLearned(r);
    final can = learned && Gameplay.hasAll(r.inputs);
    return UiBox(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${_name(r.out)}${r.outCount > 1 ? ' x${r.outCount}' : ''}', style: uiBold),
            const SizedBox(height: 4),
            Text(def?.desc ?? '', style: uiDim),
            const SizedBox(height: 8),
            const Text('Nguyên liệu:', style: uiDim),
            const SizedBox(height: 4),
            for (final e in r.inputs.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    UiSlot(icon: itemDefs[e.key]?.icon, size: 30),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_name(e.key), style: uiWhite)),
                    Text(
                      '${Gameplay.count(e.key)}/${e.value}',
                      style: TextStyle(
                        color: Gameplay.count(e.key) >= e.value ? uiGood : uiBad,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            if (!learned) Text(_lockHint(r), style: const TextStyle(color: uiBad, fontSize: 12)),
            if (!learned) const SizedBox(height: 6),
            UiBtn(
              label: 'Chế tạo',
              accent: true,
              enabled: can,
              onTap: () {
                Gameplay.craft(r);
              },
            ),
          ],
        ),
      ),
    );
  }
}
