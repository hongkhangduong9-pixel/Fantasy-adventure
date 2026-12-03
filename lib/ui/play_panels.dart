import 'package:flutter/material.dart';

import '../game/game_state.dart';
import 'panel_frame.dart';
import '../crafting/recipes.dart';
import '../game/gameplay.dart';
import '../puzzles/puzzle.dart';
import '../puzzles/puzzle_registry.dart';
import 'craft_panel.dart';

/// Dựng bảng chế tạo và bảng câu đố. HUD (_PanelHost) gọi hàm này cho GameMenu.craft và GameMenu.puzzle.
class PlayPanels {
  PlayPanels._();

  static Widget build(GameMenu menu, GameState session) {
    switch (menu) {
      case GameMenu.craft:
        return ValueListenableBuilder<CraftStation?>(
          valueListenable: Gameplay.craftStation,
          builder: (context, station, _) {
            if (station == null) return const SizedBox.shrink();
            return PanelFrame(
              title: station.label,
              onClose: Gameplay.closePanel,
              child: CraftPanel(session: session, station: station),
            );
          },
        );
      case GameMenu.puzzle:
        return ValueListenableBuilder<String?>(
          valueListenable: Gameplay.puzzleId,
          builder: (context, id, _) {
            final puzzle = id == null ? null : puzzleRegistry[id];
            if (puzzle == null) return const SizedBox.shrink();
            return PanelFrame(
              title: puzzle.title,
              onClose: Gameplay.closePanel,
              child: puzzle.buildPanel(
                context,
                PuzzleContext(
                  session: session,
                  onSolved: () => _solved(id!),
                  close: Gameplay.closePanel,
                ),
              ),
            );
          },
        );
      default:
        return const SizedBox.shrink();
    }
  }

  /// Câu đố vừa giải xong: ghi nhận, rồi đóng bảng sau một nhịp để người chơi đọc kết quả.
  static void _solved(String id) {
    Gameplay.markSolved(id);
    Future<void>.delayed(const Duration(milliseconds: 1300), () {
      if (Gameplay.puzzleId.value == id) Gameplay.closePanel();
    });
  }
}
