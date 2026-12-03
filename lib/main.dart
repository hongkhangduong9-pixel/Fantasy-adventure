import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game/fantasy_game.dart';
import 'game/game_state.dart';
import 'game/joystick_controller.dart';
import 'ui/cutscene_fx.dart';
import 'ui/hud.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Chỉ chạy màn hình ngang, khóa xoay, ẩn thanh hệ thống (spec mục 2).
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const FantasyApp());
}

/// Vào game là chơi ngay, không có menu chính (spec mục 3).
class FantasyApp extends StatefulWidget {
  const FantasyApp({super.key});

  @override
  State<FantasyApp> createState() => _FantasyAppState();
}

class _FantasyAppState extends State<FantasyApp> {
  final JoystickController _joystick = JoystickController();
  final GameState _session = GameState();
  late final FantasyGame _game = FantasyGame(joystick: _joystick, session: _session);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fantasy Adventure',
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            GameWidget(game: _game),
            // Lớp đen của cảnh phim: nằm dưới giao diện để hộp thoại vẫn hiện trên nền đen.
            Positioned.fill(child: BlackoutLayer(session: _session)),
            SafeArea(child: Hud(game: _game, session: _session, joystick: _joystick)),
            // Tia sét và chớp trắng của cảnh phim, phủ lên trên cùng (không chặn chạm).
            Positioned.fill(child: FxLayer(session: _session)),
            // Lớp đen phủ toàn màn hình khi dịch chuyển (không chặn chạm).
            Positioned.fill(
              child: IgnorePointer(
                child: ValueListenableBuilder<double>(
                  valueListenable: _session.fade,
                  builder: (context, f, _) => ColoredBox(color: Color.fromRGBO(0, 0, 0, f)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
