import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../config.dart';
import '../game/fantasy_game.dart';
import '../game/game_state.dart';
import '../world/map_data.dart';

const TextStyle _white = TextStyle(color: Colors.white, fontSize: 13);
const TextStyle _dim = TextStyle(color: Colors.white54, fontSize: 11);

/// Menu Bản đồ: xem Vùng Điện Áp và dịch chuyển tới các điểm đã kích hoạt (spec mục 6.2).
class MapPanel extends StatefulWidget {
  const MapPanel({super.key, required this.game, required this.session});

  final FantasyGame game;
  final GameState session;

  @override
  State<MapPanel> createState() => _MapPanelState();
}

class _MapPanelState extends State<MapPanel> {
  String? _selected;
  ui.Image? _mini;

  @override
  void initState() {
    super.initState();
    widget.game.mapData?.minimap().then((img) {
      if (mounted) setState(() => _mini = img);
    });
  }

  @override
  Widget build(BuildContext context) {
    final map = widget.game.mapData;
    if (map == null) {
      return const Center(child: Text('Chưa có bản đồ', style: _white));
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 6,
          child: Center(
            child: AspectRatio(aspectRatio: map.width / map.height, child: _buildMap(map)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(flex: 4, child: _buildList(map)),
      ],
    );
  }

  Widget _buildMap(MapData map) {
    final foot = widget.game.playerFoot;
    final px = foot == null ? -1.0 : foot.x / GameConfig.tile;
    final py = foot == null ? -1.0 : foot.y / GameConfig.tile;
    return LayoutBuilder(
      builder: (context, c) {
        final sx = c.maxWidth / map.width;
        final sy = c.maxHeight / map.height;
        return GestureDetector(
          onTapDown: (d) => _tapMap(map, d.localPosition.dx / sx, d.localPosition.dy / sy),
          child: CustomPaint(
            size: Size(c.maxWidth, c.maxHeight),
            painter: _MapPainter(
              map: map,
              mini: _mini,
              unlocked: widget.session.unlocked.value,
              selected: _selected,
              playerX: px,
              playerY: py,
            ),
          ),
        );
      },
    );
  }

  /// Chạm gần một điểm dịch chuyển (trong 6 ô) thì chọn điểm đó.
  void _tapMap(MapData map, double tx, double ty) {
    String? best;
    var bestD = 36.0;
    for (final t in map.teleporters) {
      final dx = t.x + 0.5 - tx;
      final dy = t.y + 0.5 - ty;
      final d = dx * dx + dy * dy;
      if (d <= bestD) {
        bestD = d;
        best = t.id;
      }
    }
    if (best != null) setState(() => _selected = best);
  }

  /// Toàn đang đứng gần điểm dịch chuyển này (trong 6 ô) thì không cần dịch chuyển tới đó.
  bool _isHere(TeleporterData t, double? fx, double? fy) {
    if (fx == null || fy == null) return false;
    final dx = fx - t.footX;
    final dy = fy - t.footY;
    const r = 6 * GameConfig.tile;
    return dx * dx + dy * dy < r * r;
  }

  Widget _buildList(MapData map) {
    final unlocked = widget.session.unlocked.value;
    final foot = widget.game.playerFoot;
    final fx = foot?.x;
    final fy = foot?.y;
    final sel = _selected == null ? null : map.teleporterById(_selected!);

    String label;
    var canGo = false;
    if (sel == null) {
      label = 'Chọn điểm đến';
    } else if (!unlocked.contains(sel.id)) {
      label = 'Chưa kích hoạt';
    } else if (_isHere(sel, fx, fy)) {
      label = 'Đang ở đây';
    } else {
      label = 'Dịch chuyển';
      canGo = true;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            children: [
              for (final t in map.teleporters)
                _tile(t, unlocked.contains(t.id), t.id == _selected, _isHere(t, fx, fy)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _goButton(sel, label, canGo),
      ],
    );
  }

  Widget _tile(TeleporterData t, bool open, bool selected, bool here) {
    return GestureDetector(
      onTap: () => setState(() => _selected = t.id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? const Color(0x33F4D03F) : const Color(0x22FFFFFF),
          border: Border.all(color: selected ? const Color(0xFFF4D03F) : const Color(0x44FFFFFF)),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Row(
          children: [
            Icon(
              open ? Icons.bolt : Icons.lock_outline,
              size: 18,
              color: open ? const Color(0xFF7EF3FF) : Colors.white54,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.name, style: _white, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(here ? 'Đang ở đây' : (open ? 'Đã kích hoạt' : 'Chưa kích hoạt'), style: _dim),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _goButton(TeleporterData? sel, String label, bool canGo) {
    return Opacity(
      opacity: canGo ? 1 : 0.45,
      child: GestureDetector(
        onTap: (canGo && sel != null) ? () => widget.game.teleportTo(sel.id) : null,
        child: Container(
          height: 46,
          decoration: BoxDecoration(
            color: const Color(0xFF1B3C40),
            border: Border.all(color: const Color(0xFF468182), width: 2),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/ui/btn_teleporter.png',
                width: 34,
                height: 34,
                filterQuality: FilterQuality.medium,
                errorBuilder: (context, error, stack) => const SizedBox(width: 34, height: 34),
              ),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vẽ bản đồ nhỏ, tên các khu, điểm dịch chuyển và vị trí Toàn.
class _MapPainter extends CustomPainter {
  _MapPainter({
    required this.map,
    required this.mini,
    required this.unlocked,
    required this.selected,
    required this.playerX,
    required this.playerY,
  });

  final MapData map;
  final ui.Image? mini;
  final Set<String> unlocked;
  final String? selected;
  final double playerX;
  final double playerY;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / map.width;
    final sy = size.height / map.height;
    final area = Offset.zero & size;

    final img = mini;
    if (img != null) {
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, map.width.toDouble(), map.height.toDouble()),
        area,
        Paint()
          ..filterQuality = FilterQuality.none
          ..isAntiAlias = false,
      );
    } else {
      canvas.drawRect(area, Paint()..color = const Color(0xFF1B2A2E));
    }
    canvas.drawRect(
      area,
      Paint()
        ..color = const Color(0xFF468182)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    for (final z in map.zones) {
      final tp = TextPainter(
        text: TextSpan(
          text: z.name,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            shadows: [Shadow(color: Colors.black, blurRadius: 3), Shadow(color: Colors.black, blurRadius: 3)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(z.labelX * sx - tp.width / 2, z.labelY * sy - tp.height / 2));
    }

    for (final t in map.teleporters) {
      final c = Offset((t.x + 0.5) * sx, (t.y + 0.5) * sy);
      final open = unlocked.contains(t.id);
      canvas.drawCircle(c, 7, Paint()..color = Colors.black87);
      canvas.drawCircle(c, 5.5, Paint()..color = open ? const Color(0xFF7EF3FF) : const Color(0xFF8A8F99));
      if (t.id == selected) {
        canvas.drawCircle(
          c,
          10,
          Paint()
            ..color = const Color(0xFFF4D03F)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );
      }
    }

    if (playerX >= 0) {
      final p = Offset(playerX * sx, playerY * sy);
      canvas.drawCircle(p, 5, Paint()..color = Colors.white);
      canvas.drawCircle(p, 3.5, Paint()..color = const Color(0xFFE84855));
    }
  }

  @override
  bool shouldRepaint(covariant _MapPainter old) =>
      old.selected != selected || old.mini != mini || old.unlocked != unlocked;
}
