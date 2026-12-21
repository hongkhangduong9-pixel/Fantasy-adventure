import 'package:flame/game.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'game/elyndra_game.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const ElyndraApp());
}

class ElyndraApp extends StatelessWidget {
  const ElyndraApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Elyndra', debugShowCheckedModeBanner: false,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff459c81), brightness: Brightness.dark), useMaterial3: true),
    home: const GameScreen(),
  );
}

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});
  @override State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final ElyndraGame game;
  @override void initState() { super.initState(); game = ElyndraGame(); }
  @override Widget build(BuildContext context) => Scaffold(
    body: GameWidget<ElyndraGame>(game: game, overlayBuilderMap: {
      'hud': (_, g) => GameHud(game: g),
      'dialogue': (_, g) => DialoguePanel(game: g),
      'menu': (_, g) => PausePanel(game: g),
    }, initialActiveOverlays: const ['hud']),
  );
}

class GameHud extends StatelessWidget {
  const GameHud({super.key, required this.game}); final ElyndraGame game;
  @override Widget build(BuildContext context) => AnimatedBuilder(animation: game, builder: (_, __) => Stack(children: [
    Positioned(left: 16, top: 14, child: _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [Text('THUNG LŨNG ASTER  •  ${game.areaName}', style: const TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 5), SizedBox(width: 190, child: LinearProgressIndicator(value: game.hp / 100, color: Colors.redAccent)), Text('♥ ${game.hp.toInt()}   ⚡ ${game.stamina.toInt()}   Cấp ${game.level}')]))),
    Positioned(right: 15, top: 12, child: _panel(Row(mainAxisSize: MainAxisSize.min, children: [Text('Nhiệm vụ: ${game.quest}', style: const TextStyle(fontSize: 12)), IconButton(onPressed: game.toggleMap, icon: const Icon(Icons.map)), IconButton(onPressed: game.togglePause, icon: const Icon(Icons.menu))]))),
    if (game.toast.isNotEmpty) Positioned(top: 76, left: 0, right: 0, child: Center(child: _panel(Text(game.toast)))),
    if (game.bossActive) Positioned(top: 72, left: 0, right: 0, child: Center(child: SizedBox(width: 280, child: _panel(Column(children: [Text(game.bossName), LinearProgressIndicator(value: game.bossHp / 180, color: Colors.deepPurpleAccent)]))))),
    Positioned(left: 16, bottom: 16, child: SizedBox(width: 130, height: 130, child: GestureDetector(onPanStart: game.joyStart, onPanUpdate: game.joyMove, onPanEnd: (_) => game.joyEnd(), child: CustomPaint(painter: JoystickPainter(game.joyX, game.joyY))))),
    Positioned(right: 18, bottom: 18, child: Column(mainAxisSize: MainAxisSize.min, children: [Row(mainAxisSize: MainAxisSize.min, children: [_action('⚡', () => game.cast('phong')), _action('HÚT', () => game.cast('hut')), _action('☄', () => game.cast('goi_set'))]), Row(mainAxisSize: MainAxisSize.min, children: [_action('NÉ', game.dodge), _action('⚔', game.attack), _action('TALK', game.interact)])]))
  ]));
}

class DialoguePanel extends StatelessWidget {
  const DialoguePanel({super.key, required this.game}); final ElyndraGame game;
  @override Widget build(BuildContext context) => Align(alignment: Alignment.bottomCenter, child: GestureDetector(onTap: game.advanceDialogue, child: Container(margin: const EdgeInsets.fromLTRB(22,0,22,160), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xee17251f), border: Border.all(color: const Color(0xffe6ca85), width: 2), borderRadius: BorderRadius.circular(12)), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(game.speaker, style: const TextStyle(color: Color(0xffe6ca85), fontWeight: FontWeight.bold)), const SizedBox(height: 8), Text(game.dialogue, style: const TextStyle(fontSize: 16)), const Align(alignment: Alignment.centerRight, child: Text('Chạm để tiếp tục ▸'))]))));
}

class PausePanel extends StatelessWidget {
  const PausePanel({super.key, required this.game}); final ElyndraGame game;
  @override Widget build(BuildContext context) => Center(child: _panel(Column(mainAxisSize: MainAxisSize.min, children: [Text(game.mapOpen ? 'BẢN ĐỒ ASTER' : 'TÚI ĐỒ', style: const TextStyle(fontSize: 20)), const SizedBox(height: 10), Text(game.mapOpen ? game.mapDescription : 'Gỗ ${game.wood}  •  Đá ${game.stone}  •  Thảo dược ${game.herbs}\nKiếm đồng • Bình thuốc'), const SizedBox(height: 10), FilledButton(onPressed: game.togglePause, child: const Text('Tiếp tục'))])));
}

Widget _action(String text, VoidCallback callback) => Padding(padding: const EdgeInsets.all(4), child: GestureDetector(onTap: callback, child: Container(width: 56, height: 56, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xdd18312c), shape: BoxShape.circle, border: Border.all(color: const Color(0xffd9c27b), width: 2)), child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)))));
Widget _panel(Widget child) => Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xdd17251f), border: Border.all(color: const Color(0xffd9c27b)), borderRadius: BorderRadius.circular(10)), child: child);

class JoystickPainter extends CustomPainter {
  JoystickPainter(this.x,this.y); final double x,y;
  @override void paint(Canvas c, Size s) { final center=Offset(s.width/2,s.height/2); c.drawCircle(center,58,Paint()..color=const Color(0x885b776d)); c.drawCircle(center+Offset(x*32,y*32),24,Paint()..color=const Color(0xffd8c78c)); }
  @override bool shouldRepaint(covariant JoystickPainter old) => old.x!=x||old.y!=y;
}
