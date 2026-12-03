import 'package:flame/extensions.dart';

import '../config.dart';
import 'fantasy_game.dart';

/// Ném ra khi người chơi bấm Bỏ qua để kịch bản dừng ngay.
class CutsceneSkipped implements Exception {
  const CutsceneSkipped();
}

/// Chạy một cảnh phim: khóa điều khiển, chạy [body], rồi dọn dẹp dù xem hết hay bị bỏ qua.
/// [doneFlag] là cờ cốt truyện bật khi cảnh kết thúc (xem hết hay bỏ qua đều tính là đã xem).
///
/// Kịch bản chỉ dùng các lệnh của FantasyGame: cutWait, cutSay, cutBlackout, cutFlash,
/// cutCameraFocus, cutWalkPlayerTo, cutFace. Hội thoại nằm trong assets/data/dialogues.json.
Future<void> playCutscene(
  FantasyGame game,
  Future<void> Function() body, {
  String? doneFlag,
}) async {
  if (game.cutsceneRunning) return;
  game.cutBegin();
  try {
    await body();
  } on CutsceneSkipped {
    // người chơi bấm Bỏ qua: không làm gì, phần dọn dẹp nằm ở finally
  } finally {
    if (doneFlag != null) game.session.setFlag(doneFlag);
    game.cutEnd();
  }
}

/// Cảnh mở đầu (spec mục 5.1): Toàn đang thi, sét đánh, tỉnh dậy giữa rừng. Khoảng nửa phút.
Future<void> playIntro(FantasyGame game) {
  return playCutscene(game, () async {
    game.session.blackout.value = 1; // bắt đầu bằng màn hình đen, chữ hiện trên nền đen
    await game.cutWait(0.8);
    await game.cutSay('intro_exam');
    await game.cutWait(0.4);
    await game.cutFlash(times: 3); // tia sét
    await game.cutSay('intro_bolt');
    await game.cutWait(1.0);
    await game.cutBlackout(0, GameConfig.introFadeIn); // tỉnh dậy: sáng dần
    await game.cutWait(0.6);
    await game.cutSay('intro_wake');
    game.session.showToast('Cần gạt bên trái để đi, nút Tương tác bên phải để nhặt đồ.');
  }, doneFlag: 'intro_done');
}

/// Cảnh vào làng: camera lướt qua quảng trường tới Lão Vôn, Toàn đi lại gần rồi hai người nói chuyện.
Future<void> playVillageEntry(FantasyGame game) {
  return playCutscene(game, () async {
    final von = game.npcFoot('von');
    await game.cutWait(0.3);
    if (von != null) {
      game.cutCameraFocus(Vector2(von.x, von.y - GameConfig.charHeight / 2));
      await game.cutWait(1.4);
      game.cutCameraFocus(null); // camera về lại Toàn, đi theo khi Toàn bước tới
      await game.cutWalkPlayerTo(Vector2(von.x, von.y + 30));
      game.cutFace(von);
    }
    await game.cutSay('village_enter');
    await game.cutWait(0.3);
  }, doneFlag: 'village_entered');
}
