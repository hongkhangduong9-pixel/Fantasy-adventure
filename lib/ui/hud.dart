import 'dart:async';

import 'package:flutter/material.dart';

import '../game/fantasy_game.dart';
import '../game/game_state.dart';
import '../game/joystick_controller.dart';
import 'character_panel.dart';
import 'combat_buttons.dart';
import 'cutscene_fx.dart';
import 'dialogue_overlay.dart';
import 'inventory_panel.dart';
import 'map_panel.dart';
import 'panel_frame.dart';
import 'play_panels.dart';
import 'press_button.dart';
import 'quest_panel.dart';
import 'quick_bar.dart';
import 'settings_panel.dart';
import 'skills_panel.dart';
import 'status_bars.dart';
import 'virtual_joystick.dart';

/// Lớp giao diện nằm đè lên game (làm bằng widget Flutter để làm menu, hội thoại, túi đồ cho dễ).
/// Chỗ trống không chặn thao tác chạm xuống game bên dưới. Khi mở menu, joystick và nút
/// được gỡ ra (nhả hết thao tác đang giữ) và game tạm dừng. Khi đang nói chuyện hoặc xem cảnh phim,
/// joystick và nút cũng được gỡ ra nhưng game vẫn chạy (camera, NPC, hiệu ứng).
class Hud extends StatelessWidget {
  const Hud({
    super.key,
    required this.game,
    required this.session,
    required this.joystick,
  });

  final FantasyGame game;
  final GameState session;
  final JoystickController joystick;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[session.menu, session.cutsceneActive, session.dialogue]),
      builder: (context, _) {
        final menu = session.menu.value;
        final cutscene = session.cutsceneActive.value;
        final talking = session.dialogue.active;
        final playing = menu == GameMenu.none && !cutscene && !talking;
        return Stack(
          children: [
            if (!cutscene)
              Positioned(key: const ValueKey('bars'), left: 12, top: 8, child: StatusBars(session: session)),
            if (playing)
              Positioned(key: const ValueKey('quest'), left: 12, top: 84, child: QuestTracker(session: session)),
            if (playing) Positioned(key: const ValueKey('top'), right: 12, top: 8, child: _topButtons()),
            if (playing)
              Positioned(
                key: const ValueKey('stick'),
                left: 24,
                bottom: 16,
                child: VirtualJoystick(controller: joystick),
              ),
            if (playing)
              Positioned(
                key: const ValueKey('actions'),
                right: 20,
                bottom: 14,
                child: _ActionButtons(game: game, session: session, joystick: joystick),
              ),
            // thanh nhanh 4 ô cho đồ ăn, thuốc, dụng cụ
            if (playing)
              Positioned(
                key: const ValueKey('quickbar'),
                bottom: 8,
                left: 0,
                right: 0,
                child: Center(child: QuickBar(session: session)),
              ),
            Positioned(
              key: const ValueKey('info'),
              top: 8,
              left: 0,
              right: 0,
              child: Center(child: _InfoBar(game: game, session: session)),
            ),
            if (talking)
              Positioned.fill(
                key: const ValueKey('dialogue'),
                child: DialogueOverlay(session: session),
              ),
            // nút Bỏ qua nằm trên lớp hội thoại để bấm được ngay cả khi hộp thoại đang mở
            if (cutscene)
              Positioned(key: const ValueKey('skip'), top: 8, right: 12, child: CutsceneSkipButton(game: game)),
            if (menu != GameMenu.none)
              Positioned.fill(
                key: const ValueKey('panel'),
                child: _PanelHost(game: game, session: session, menu: menu),
              ),
          ],
        );
      },
    );
  }

  /// Nút nhỏ ở góc trên: Map, Túi đồ, Nhiệm vụ, Nhân vật, Kỹ năng, Cài đặt (spec mục 3).
  Widget _topButtons() {
    Widget btn(String asset, GameMenu menu) => Padding(
          padding: const EdgeInsets.only(left: 5),
          child: PressButton(asset: asset, size: 40, onDown: () => session.menu.value = menu),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        btn('assets/ui/btn_map.png', GameMenu.map),
        btn('assets/ui/btn_inventory.png', GameMenu.inventory),
        btn('assets/ui/btn_quest.png', GameMenu.quests),
        btn('assets/ui/btn_character.png', GameMenu.character),
        btn('assets/ui/btn_skills.png', GameMenu.skills),
        btn('assets/ui/btn_settings.png', GameMenu.settings),
      ],
    );
  }
}

/// Nút Tương tác/Chém (bên phải, to nhất), ba nút kỹ năng xếp vòng cung phía trên bên trái nó,
/// và nút Chạy nhanh (giữ để chạy).
class _ActionButtons extends StatelessWidget {
  const _ActionButtons({required this.game, required this.session, required this.joystick});

  final FantasyGame game;
  final GameState session;
  final JoystickController joystick;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 280,
      height: 200,
      child: Stack(
        children: [
          // chữ gợi ý hiện phía trên nút khi có vật để tương tác
          Positioned(
            right: 0,
            top: 0,
            child: ValueListenableBuilder<String?>(
              valueListenable: session.interactLabel,
              builder: (context, label, _) => label == null
                  ? const SizedBox.shrink()
                  : Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xCC0B0E1A),
                        border: Border.all(color: const Color(0xFF468182)),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
                    ),
            ),
          ),
          // ba nút kỹ năng
          Positioned(right: 96, bottom: 2, child: SkillButton(game: game, session: session, slot: 0, size: 56)),
          Positioned(right: 80, bottom: 64, child: SkillButton(game: game, session: session, slot: 1, size: 56)),
          Positioned(right: 14, bottom: 96, child: SkillButton(game: game, session: session, slot: 2, size: 56)),
          // nút chính: có vật gần đó thì là Tương tác, không thì là Chém
          Positioned(
            right: 0,
            bottom: 0,
            child: ValueListenableBuilder<String?>(
              valueListenable: session.interactLabel,
              builder: (context, label, _) => PressButton(
                asset: label == null ? 'assets/ui/btn_slash.png' : 'assets/ui/btn_interact.png',
                size: 84,
                onDown: game.interact,
              ),
            ),
          ),
          Positioned(
            left: 24,
            bottom: 8,
            child: ValueListenableBuilder<bool>(
              valueListenable: session.exhausted,
              builder: (context, tired, _) => PressButton(
                asset: 'assets/ui/btn_sprint.png',
                size: 60,
                opacity: tired ? 0.45 : 1,
                onDown: () => joystick.sprint = true,
                onUp: () => joystick.sprint = false,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Thông báo ngắn, FPS (nếu bật) và dòng báo lỗi map (nếu có) ở giữa trên màn hình.
class _InfoBar extends StatefulWidget {
  const _InfoBar({required this.game, required this.session});

  final FantasyGame game;
  final GameState session;

  @override
  State<_InfoBar> createState() => _InfoBarState();
}

class _InfoBarState extends State<_InfoBar> {
  String? _toast;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    widget.session.toast.addListener(_onToast);
  }

  void _onToast() {
    final text = widget.session.toast.value;
    _timer?.cancel();
    setState(() => _toast = text);
    if (text != null) {
      _timer = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _toast = null);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.session.toast.removeListener(_onToast);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final toast = _toast;
    final error = widget.game.mapError;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (toast != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xDD0B0E1A),
              border: Border.all(color: const Color(0xFF7EF3FF)),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(toast, style: const TextStyle(color: Colors.white, fontSize: 14)),
          ),
        ValueListenableBuilder<bool>(
          valueListenable: widget.session.showFps,
          builder: (context, on, _) => !on
              ? const SizedBox.shrink()
              : ValueListenableBuilder<int>(
                  valueListenable: widget.session.fps,
                  builder: (context, fps, _) => Text(
                    'FPS: $fps',
                    style: const TextStyle(
                      color: Color(0xFF7EF3FF),
                      fontSize: 12,
                      shadows: [Shadow(color: Colors.black, blurRadius: 3)],
                    ),
                  ),
                ),
        ),
        if (error != null)
          Text(
            error,
            style: const TextStyle(
              color: Color(0xFFFF6B6B),
              fontSize: 11,
              shadows: [Shadow(color: Colors.black, blurRadius: 3)],
            ),
          ),
      ],
    );
  }
}

/// Nền tối phủ màn hình và bảng menu đang mở.
class _PanelHost extends StatelessWidget {
  const _PanelHost({required this.game, required this.session, required this.menu});

  final FantasyGame game;
  final GameState session;
  final GameMenu menu;

  void _close() => session.menu.value = GameMenu.none;

  @override
  Widget build(BuildContext context) {
    final Widget panel = switch (menu) {
      GameMenu.map => PanelFrame(
          title: 'Bản đồ Vùng Điện Áp',
          onClose: _close,
          child: MapPanel(game: game, session: session),
        ),
      GameMenu.inventory => PanelFrame(
          title: 'Túi đồ',
          onClose: _close,
          child: InventoryPanel(session: session),
        ),
      GameMenu.quests => PanelFrame(
          title: 'Nhiệm vụ',
          onClose: _close,
          child: QuestPanel(session: session),
        ),
      GameMenu.settings => PanelFrame(
          title: 'Cài đặt',
          onClose: _close,
          child: SettingsPanel(session: session),
        ),
      GameMenu.character => PanelFrame(
          title: 'Nhân vật',
          onClose: _close,
          child: CharacterPanel(session: session),
        ),
      GameMenu.skills => PanelFrame(
          title: 'Kỹ năng',
          onClose: _close,
          child: SkillsPanel(session: session),
        ),
      // bàn chế tạo và trụ câu đố tự dựng khung của mình
      GameMenu.craft || GameMenu.puzzle => PlayPanels.build(menu, session),
      GameMenu.none => const SizedBox.shrink(),
    };
    return Container(
      color: const Color(0xB3000000),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780, maxHeight: 360),
        child: panel,
      ),
    );
  }
}
