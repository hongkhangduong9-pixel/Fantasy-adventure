import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'game/elyndra_game.dart';

const ink = Color(0xff10191d);
const panel = Color(0xee18272a);
const brass = Color(0xffd5aa5b);
const cream = Color(0xfff2e6c9);
const mint = Color(0xff77c7a0);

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
    title: 'Elyndra: Mạch Cổ', debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(useMaterial3: true).copyWith(
      scaffoldBackgroundColor: ink, colorScheme: const ColorScheme.dark(primary: brass, secondary: mint, surface: panel),
      textTheme: ThemeData.dark().textTheme.apply(fontFamily: 'monospace', bodyColor: cream, displayColor: cream),
    ),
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
  @override Widget build(BuildContext context) => Scaffold(body: GameWidget<ElyndraGame>(game: game, overlayBuilderMap: {
    'hud': (_, g) => GameHud(game: g), 'dialogue': (_, g) => DialoguePanel(game: g), 'menu': (_, g) => GamePanel(game: g),
  }, initialActiveOverlays: const ['hud']));
}

class GameHud extends StatelessWidget {
  const GameHud({super.key, required this.game}); final ElyndraGame game;
  @override Widget build(BuildContext context) => AnimatedBuilder(animation: game, builder: (_, __) => Stack(children: [
    Positioned(left: 12, top: 10, child: _frame(Row(mainAxisSize: MainAxisSize.min, children: [
      _pixelHero(), const SizedBox(width: 9), SizedBox(width: 155, child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text('KẺ LỮ HÀNH  ·  CẤP ${game.level}', style: const TextStyle(fontSize: 10, color: brass, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4), _meter(game.hp / 100, const Color(0xffd65f55), 'HP ${game.hp.toInt()}'),
        const SizedBox(height: 3), _meter(game.stamina / 100, mint, 'THỂ LỰC ${game.stamina.toInt()}'),
      ])),
    ]))),
    Positioned(left: 12, top: 87, child: _frame(Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('✦  ${game.areaName.toUpperCase()}', style: const TextStyle(color: cream, fontSize: 10, fontWeight: FontWeight.bold)),
      const SizedBox(height: 3), SizedBox(width: 190, child: Text(game.quest, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: brass, fontSize: 9))),
    ]))),
    Positioned(right: 10, top: 10, child: Row(children: [
      _topButton('BẢN ĐỒ', Icons.explore_outlined, () => game.openPanel('map')),
      const SizedBox(width: 5), _topButton('TÚI ĐỒ', Icons.inventory_2_outlined, () => game.openPanel('bag')),
      const SizedBox(width: 5), _topButton('NHẬT KÝ', Icons.menu_book_outlined, () => game.openPanel('journal')),
      const SizedBox(width: 5), _topButton('Ⅱ', Icons.pause, () => game.togglePause()),
    ])),
    if (game.bossActive) Positioned(top: 83, left: 0, right: 0, child: Center(child: _frame(SizedBox(width: 230, child: Column(mainAxisSize: MainAxisSize.min, children: [Text('☠  ${game.bossName.toUpperCase()}', style: const TextStyle(color: Color(0xffffa486), fontWeight: FontWeight.bold, fontSize: 10)), const SizedBox(height: 5), _meter(game.bossHp / 180, const Color(0xffc64c60), 'MẠCH SỐNG')]))))),
    if (game.toast.isNotEmpty) Positioned(top: 52, left: 0, right: 0, child: Center(child: _frame(Text(game.toast, style: const TextStyle(fontSize: 11, color: brass, fontWeight: FontWeight.bold))))),
    Positioned(left: 13, bottom: 12, child: SizedBox(width: 116, height: 116, child: GestureDetector(onPanStart: game.joyStart, onPanUpdate: game.joyMove, onPanEnd: (_) => game.joyEnd(), child: CustomPaint(painter: JoystickPainter(game.joyX, game.joyY))))),
    Positioned(right: 12, bottom: 12, child: Column(mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [_action('BÌNH ${game.potions}', Icons.local_drink, game.usePotion), _action('NÉ', Icons.bolt, game.dodge), _action('ĐÁNH', Icons.gps_fixed, game.attack), _action('NÓI', Icons.chat_bubble_outline, game.interact)]),
      Row(mainAxisSize: MainAxisSize.min, children: [_action('PHÓNG', Icons.flash_on, () => game.cast('phong')), _action('HÚT', Icons.waves, () => game.cast('hut')), _action('GỌI SÉT', Icons.thunderstorm, () => game.cast('goi_set'))]),
    ])),
  ]));
}

class GamePanel extends StatelessWidget {
  const GamePanel({super.key, required this.game}); final ElyndraGame game;
  @override Widget build(BuildContext context) => AnimatedBuilder(animation: game, builder: (_, __) {
    final title = switch (game.panel) { 'map' => 'BẢN ĐỒ THUNG LŨNG', 'bag' => 'TÚI HÀNH TRANG', 'journal' => 'NHẬT KÝ HÀNH TRÌNH', _ => 'TẠM DỪNG' };
    return Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 600, maxHeight: 370), child: _frame(Padding(padding: const EdgeInsets.all(8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [const Icon(Icons.settings_input_component, color: brass), const SizedBox(width: 9), Expanded(child: Text(title, style: const TextStyle(color: brass, letterSpacing: 1.4, fontWeight: FontWeight.w900))), IconButton(onPressed: game.closePanel, icon: const Icon(Icons.close, color: cream))]),
      const Divider(color: Color(0xff53635b), height: 8),
      Expanded(child: switch (game.panel) { 'map' => _map(), 'bag' => _bag(), 'journal' => _journal(), _ => _pause() }),
    ])))));
  });
  Widget _map() => Row(children: [Expanded(flex: 3, child: CustomPaint(painter: RoutePainter(game.area, game.questIndex, game.won), child: const SizedBox.expand())), const SizedBox(width: 14), Expanded(flex: 2, child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [Text('VỊ TRÍ HIỆN TẠI', style: const TextStyle(color: mint, fontSize: 10)), const SizedBox(height: 5), Text(game.areaName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)), const SizedBox(height: 12), Text('Các vùng được nối bởi đường Mạch Cổ. Dấu sáng cho biết nơi cần đến tiếp theo.', style: const TextStyle(fontSize: 10, height: 1.4)), const SizedBox(height: 10), Text('CỔNG ĐÃ KÍCH HOẠT  ${game.solved}/6', style: const TextStyle(color: brass, fontSize: 9))]))]);
  Widget _bag() => Column(children: [Expanded(child: GridView.count(crossAxisCount: 4, childAspectRatio: 1.75, children: [
    _item('GỖ TẦN BÌ', 'Nguyên liệu', game.wood, Icons.forest, const Color(0xffad8050)),
    _item('ĐÁ MẠCH', 'Khoáng vật', game.stone, Icons.diamond, const Color(0xff8bb1b2)),
    _item('THẢO DƯỢC', 'Dùng để hồi phục', game.herbs, Icons.local_florist, mint),
    _item('BÌNH MẠCH', 'Hồi 45 HP', game.potions, Icons.science, const Color(0xffd57ca4)),
    _item('KIẾM ĐỒNG', 'Vũ khí · +32 sát thương', 1, Icons.hardware, brass),
    _item('LÕI CỔ', 'Mảnh ghép nhiệm vụ', game.solved, Icons.settings, const Color(0xff83cbd1)),
  ])), Padding(padding: const EdgeInsets.only(top: 5), child: Row(children: [const Expanded(child: Text('CÔNG THỨC: 2 THẢO DƯỢC + 1 ĐÁ → 1 BÌNH MẠCH', style: TextStyle(fontSize: 9, color: mint))), _goldButton('CHẾ TẠO', game.craftPotion)]))]);
  Widget _item(String title, String sub, int count, IconData icon, Color color) => Padding(padding: const EdgeInsets.all(4), child: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: const Color(0xff203034), border: Border.all(color: const Color(0xff53635b))), child: Row(children: [Icon(icon, color: color, size: 24), const SizedBox(width: 7), Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(color: cream, fontWeight: FontWeight.bold, fontSize: 9)), Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xffa5b1a4), fontSize: 8))])), Text('×$count', style: const TextStyle(color: brass, fontWeight: FontWeight.bold, fontSize: 10))])));
  Widget _journal() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const Text('CHƯƠNG I  ·  TIẾNG VỌNG TRONG MẠCH', style: TextStyle(color: cream, fontWeight: FontWeight.bold, fontSize: 12)),
    const SizedBox(height: 8), Text(game.quest, style: const TextStyle(color: brass, fontSize: 11)), const SizedBox(height: 10),
    Expanded(child: ListView(children: List.generate(6, (i) {
      const objectives = ['Tìm Nym bên dòng suối khởi nguyên', 'Đưa Nym đến làng Aster', 'Khám phá di tích trong rừng lá đỏ', 'Khởi động lại máy cổ ở mỏ thạch anh', 'Tìm nguồn năng lượng dưới hồ sương lam', 'Đánh bại Kẻ Hút Mạch tại tàn tích'];
      final complete = i < game.questIndex || (game.won && i == 5);
      final current = i == game.questIndex && !game.won;
      return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [
        Icon(complete ? Icons.check_box : current ? Icons.radio_button_checked : Icons.check_box_outline_blank, color: current || complete ? mint : const Color(0xff68766d), size: 18),
        const SizedBox(width: 8), Expanded(child: Text(objectives[i], style: TextStyle(fontSize: 10, color: current || complete ? cream : const Color(0xff849087)))),
      ]));
    }))),
    if (game.won) const Text('CHƯƠNG 1 HOÀN THÀNH', style: TextStyle(color: brass, fontWeight: FontWeight.bold)),
  ]);
  Widget _pause() => Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Text('MẠCH CỔ ĐANG CHỜ…', style: TextStyle(color: cream)), const SizedBox(height: 14), _goldButton('TIẾP TỤC HÀNH TRÌNH', game.closePanel)]));
}

class DialoguePanel extends StatelessWidget {
  const DialoguePanel({super.key, required this.game}); final ElyndraGame game;
  @override Widget build(BuildContext context) => Align(alignment: Alignment.bottomCenter, child: GestureDetector(onTap: game.advanceDialogue, child: Container(margin: const EdgeInsets.fromLTRB(22, 0, 22, 140), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: panel, border: Border.all(color: brass, width: 2)), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Container(width: 46, height: 46, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xff35443b), border: Border.all(color: brass)), child: Text(game.speaker.isEmpty ? '✦' : game.speaker.characters.first.toUpperCase(), style: const TextStyle(color: brass, fontSize: 22, fontWeight: FontWeight.bold))), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [Text(game.speaker.toUpperCase(), style: const TextStyle(color: brass, fontWeight: FontWeight.bold, fontSize: 11)), const SizedBox(height: 5), Text(game.dialogue, style: const TextStyle(fontSize: 12, height: 1.35)), const SizedBox(height: 5), const Align(alignment: Alignment.centerRight, child: Text('CHẠM ĐỂ TIẾP TỤC ▸', style: TextStyle(color: mint, fontSize: 9))) ]))]))));
}

Widget _frame(Widget child) => Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: panel, border: Border.all(color: brass, width: 1.5), boxShadow: const [BoxShadow(color: Color(0x99000000), offset: Offset(3, 3), blurRadius: 0)]), child: child);
Widget _meter(double value, Color color, String label) => Row(children: [Expanded(child: ClipRRect(borderRadius: BorderRadius.zero, child: LinearProgressIndicator(value: value.clamp(0, 1), minHeight: 7, backgroundColor: const Color(0xff0d1718), color: color))), const SizedBox(width: 5), Text(label, style: const TextStyle(fontSize: 8, color: cream))]);
Widget _pixelHero() => Container(width: 35, height: 43, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xff263e3b), border: Border.all(color: brass)), child: const Text('♙', style: TextStyle(fontSize: 24, color: cream)));
Widget _topButton(String label, IconData icon, VoidCallback callback) => GestureDetector(onTap: callback, child: _frame(Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 14, color: brass), const SizedBox(width: 4), Text(label, style: const TextStyle(fontSize: 8, fontWeight: FontWeight.bold))])));
Widget _action(String label, IconData icon, VoidCallback callback) => Padding(padding: const EdgeInsets.all(3), child: GestureDetector(onTap: callback, child: Container(width: 62, height: 48, decoration: BoxDecoration(color: const Color(0xee17272a), border: Border.all(color: brass, width: 1.5), boxShadow: const [BoxShadow(color: Color(0xaa000000), offset: Offset(2, 2))]), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, size: 17, color: mint), Text(label, style: const TextStyle(fontSize: 8, color: cream, fontWeight: FontWeight.bold))]))));
Widget _goldButton(String text, VoidCallback onTap) => TextButton(onPressed: onTap, style: TextButton.styleFrom(foregroundColor: ink, backgroundColor: brass, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero)), child: Text(text, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 10)));

class JoystickPainter extends CustomPainter {
  JoystickPainter(this.x, this.y); final double x, y;
  @override void paint(Canvas c, Size s) { final center = Offset(s.width / 2, s.height / 2); final p = Paint(); c.drawCircle(center, 51, p..color = const Color(0xaa17272a)); c.drawCircle(center, 51, p..style = PaintingStyle.stroke..strokeWidth = 2..color = brass); c.drawRect(Rect.fromCenter(center: center + Offset(x * 28, y * 28), width: 32, height: 32), p..style = PaintingStyle.fill..color = const Color(0xff729582)); c.drawRect(Rect.fromCenter(center: center + Offset(x * 28, y * 28), width: 32, height: 32), p..style = PaintingStyle.stroke..strokeWidth = 2..color = cream); }
  @override bool shouldRepaint(covariant JoystickPainter old) => old.x != x || old.y != y;
}

class RoutePainter extends CustomPainter {
  RoutePainter(this.area, this.quest, this.won); final int area, quest; final bool won;
  @override void paint(Canvas c, Size s) { final line = Paint()..color = const Color(0xff796c4b)..strokeWidth = 5; final cy = s.height / 2; c.drawLine(Offset(22, cy), Offset(s.width - 22, cy), line); const names = ['RỪNG', 'LÀNG', 'ĐỎ', 'MỎ', 'HỒ', 'TÀN']; for (var i = 0; i < 6; i++) { final x = 23 + i * (s.width - 46) / 5; final done = i < area || won; final here = i == area; c.drawRect(Rect.fromCenter(center: Offset(x, cy), width: here ? 26 : 19, height: here ? 26 : 19), Paint()..color = done ? mint : here ? brass : const Color(0xff485852)); c.drawRect(Rect.fromCenter(center: Offset(x, cy), width: here ? 26 : 19, height: here ? 26 : 19), Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = cream); final tp = TextPainter(text: TextSpan(text: names[i], style: const TextStyle(fontSize: 7, color: cream, fontWeight: FontWeight.bold)), textDirection: TextDirection.ltr)..layout(); tp.paint(c, Offset(x - tp.width / 2, cy + 19)); } }
  @override bool shouldRepaint(covariant RoutePainter old) => old.area != area || old.quest != quest || old.won != won;
}
