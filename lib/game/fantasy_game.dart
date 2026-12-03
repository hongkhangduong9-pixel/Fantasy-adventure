import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/extensions.dart';
import 'package:flame/game.dart';

import '../art/character_art.dart';
import '../combat/combat_system.dart';
import '../combat/mob_defs.dart';
import '../combat/spawner.dart';
import '../config.dart';
import '../world/game_map.dart';
import '../world/map_data.dart';
import '../world/map_objects.dart';
import '../world/npc.dart';
import '../world/world_atlas.dart';
import 'cutscenes.dart';
import 'dialogue.dart';
import 'game_state.dart';
import 'gameplay.dart';
import 'joystick_controller.dart';
import 'player.dart';

/// Game chính: map Vùng Điện Áp, Toàn đi bằng joystick, camera đi theo, tương tác với cột dịch chuyển,
/// vật phẩm, 5 NPC trong làng (hội thoại, nhiệm vụ, cảnh phim), chiến đấu với quái, chặt cây, đào đá,
/// chế tạo và câu đố.
class FantasyGame extends FlameGame {
  FantasyGame({required this.joystick, required this.session});

  final JoystickController joystick;
  final GameState session;

  MapData? _map;
  GameMap? _gameMap;
  Player? _player;
  MobSpawner? _spawner;
  CombatSystem? _combat;
  final List<NpcObject> _npcs = <NpcObject>[];

  /// Vật đang đứng gần nhất có thể bấm Tương tác.
  Interactable? _target;

  /// Kích thước màn hình, cập nhật mỗi khi đổi cỡ.
  Vector2 _view = Vector2.zero();

  /// Vùng thế giới đang nhìn thấy (để vẽ nền và nạp chunk).
  ui.Rect _viewRect = ui.Rect.zero;

  // Chuyển cảnh khi dịch chuyển: tối dần, đổi chỗ, sáng dần.
  double _fade = 0;
  int _fadeDir = 0;
  String? _pendingTeleport;

  // Ngất và hồi sinh.
  bool _knockedOut = false;
  bool _pendingRespawn = false;
  double _koTimer = 0;

  // Rung màn hình khi bị đánh hoặc sét đánh.
  double _shakeAmp = 0;
  double _shakeDur = 0;
  double _shakeT = 0;
  final math.Random _shakeRnd = math.Random();

  // Camera: bình thường bám Toàn; cảnh phim có thể đặt tiêu điểm khác, camera trượt tới đó.
  Vector2? _camFocus;
  bool _camSmooth = false;
  Vector2 _camPos = Vector2.zero();
  bool _camInit = false;

  // Cảnh phim đang chạy và người chơi có bấm Bỏ qua chưa.
  bool _cutsceneRunning = false;
  bool _skipCutscene = false;
  final math.Random _rng = math.Random();

  double _fpsTime = 0;
  int _fpsFrames = 0;

  /// Dữ liệu map cho menu Bản đồ.
  MapData? get mapData => _map;

  /// Chân Toàn (tọa độ thế giới).
  Vector2? get playerFoot => _player?.position;

  /// Có nội dung nếu không đọc được map hoặc dữ liệu hội thoại, nhiệm vụ (giao diện hiện chữ đỏ).
  String? get mapError => _map?.error ?? session.dialogue.db.error ?? session.quests.loadError;

  bool get cutsceneRunning => _cutsceneRunning;

  @override
  Future<void> onLoad() async {
    await WorldAtlas.load();
    final map = await MapData.load(GameConfig.mapPath);
    _map = map;

    // Ảnh PNG của Toàn trong assets/. Thiếu ảnh thì Player tự vẽ khối màu, không crash.
    final art = await CharacterArt.load(
      folder: 'toan',
      name: 'toan',
      actions: const [
        'idle_down',
        'idle_up',
        'idle_right',
        'walk_down',
        'walk_up',
        'walk_right',
        // khung chiến đấu: chém, hút, Đẩy
        'slash_right',
        'hut_down',
        'day_right',
      ],
    );

    final gameMap = GameMap(data: map, session: session, viewRect: () => _viewRect);
    _gameMap = gameMap;

    // Dữ liệu hội thoại và nhiệm vụ (JSON). Lỗi thì game vẫn chạy, chỉ không có hội thoại.
    session.dialogue.db = await DialogueDb.load(GameConfig.dialoguePath);
    await session.quests.load(GameConfig.questsPath);

    // NPC trong làng: mỗi người chiếm một ô va chạm.
    for (final def in npcDefs) {
      final npc = await NpcObject.create(def, _onNpcTalk);
      _npcs.add(npc);
      world.add(npc);
      map.extraBlocked.add(def.tileY * map.width + def.tileX);
    }

    final player = Player(joystick: joystick, art: art, map: map, session: session)
      ..position = Vector2((map.spawnX + 0.5) * GameConfig.tile, (map.spawnY + 1) * GameConfig.tile);
    _player = player;
    world.add(player);

    // Chế tạo, thu thập, câu đố: nạp dữ liệu đặt vật thể trong map rồi mới thêm GameMap,
    // để các chunk đầu tiên dựng đúng loại vật thể (cây chặt được, trụ câu đố...).
    await Gameplay.attach(mapData: map, playerRef: player, gameSession: session);
    world.add(gameMap);

    // Quái và hệ thống chiến đấu. Ảnh quái thiếu thì Mob vẽ khối màu.
    final mobArts = <String, CharacterArt>{};
    for (final def in mobDefs.values) {
      mobArts[def.id] = await CharacterArt.load(
        folder: def.folder,
        name: def.folder,
        actions: const ['walk', 'attack', 'die'],
        refAction: 'walk',
        worldHeight: def.height,
      );
    }
    final spawner = MobSpawner(map: map, session: session, player: player, arts: mobArts);
    _spawner = spawner;
    world.add(spawner);
    final combat = CombatSystem(player: player, session: session, spawner: spawner, map: map);
    _combat = combat;
    world.add(combat);
    session.combat.shake = shake;

    // Mở menu thì tạm dừng game, đóng thì chạy tiếp.
    session.menu.addListener(_onMenuChanged);
    _applyZoom();
    _followPlayer();

    // Cảnh mở đầu: chiếu mỗi lần vào game cho tới khi có lưu game (Giai đoạn 7). Có nút Bỏ qua.
    if (!session.hasFlag('intro_done')) unawaited(playIntro(this));
  }

  void _onMenuChanged() {
    if (session.menu.value == GameMenu.none) {
      resumeEngine();
    } else {
      pauseEngine();
    }
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _view = size.clone();
    _applyZoom();
  }

  @override
  void update(double dt) {
    super.update(dt);
    session.playTime += dt;
    if (_shakeT > 0) _shakeT -= dt;
    _updateDeath(dt);
    _followPlayer(dt);
    _updateInteract();
    _updateFade(dt);
    _updateFps(dt);
    _checkTriggers();
  }

  /// Luôn thấy đúng [GameConfig.viewHeightTiles] ô theo chiều dọc, bất kể cỡ màn hình.
  void _applyZoom() {
    if (_view.y <= 0) return;
    camera.viewfinder.zoom = _view.y / (GameConfig.viewHeightTiles * GameConfig.tile);
  }

  /// Rung màn hình [amplitude] đơn vị thế giới trong [seconds] giây (yếu dần).
  void shake(double amplitude, double seconds) {
    final current = (_shakeT > 0 && _shakeDur > 0) ? _shakeAmp * (_shakeT / _shakeDur) : 0.0;
    if (amplitude < current) return;
    _shakeAmp = amplitude;
    _shakeDur = seconds;
    _shakeT = seconds;
  }

  /// Camera đi theo Toàn và dừng ở rìa map (spec mục 2). Khi cảnh phim đặt tiêu điểm khác thì
  /// camera trượt mượt tới đó, rồi trượt về Toàn khi hết tiêu điểm.
  void _followPlayer([double dt = 0]) {
    final player = _player;
    final map = _map;
    if (player == null || map == null || _view.y <= 0) return;
    final zoom = camera.viewfinder.zoom;
    final halfW = _view.x / zoom / 2; // nửa bề rộng vùng nhìn thấy (đơn vị thế giới)
    final halfH = _view.y / zoom / 2;
    final focus = _camFocus;
    final wantX = focus?.x ?? player.position.x;
    final wantY = focus?.y ?? (player.position.y - GameConfig.charHeight / 2);
    final tx = _clampAxis(wantX, halfW, map.worldWidth);
    final ty = _clampAxis(wantY, halfH, map.worldHeight);
    if (!_camInit) {
      _camPos = Vector2(tx, ty);
      _camInit = true;
    } else if (_camSmooth) {
      final k = math.min(1.0, dt * GameConfig.cameraSmooth);
      _camPos = Vector2(_camPos.x + (tx - _camPos.x) * k, _camPos.y + (ty - _camPos.y) * k);
      // đã về tới Toàn thì quay lại kiểu bám sát từng khung hình
      if (focus == null && (tx - _camPos.x).abs() < 0.5 && (ty - _camPos.y).abs() < 0.5) _camSmooth = false;
    } else {
      _camPos = Vector2(tx, ty);
    }
    final cx = _camPos.x;
    final cy = _camPos.y;
    var ox = 0.0;
    var oy = 0.0;
    if (_shakeT > 0 && _shakeDur > 0) {
      final k = _shakeAmp * (_shakeT / _shakeDur);
      ox = (_shakeRnd.nextDouble() - 0.5) * 2 * k;
      oy = (_shakeRnd.nextDouble() - 0.5) * 2 * k;
    }
    camera.viewfinder.position = Vector2(cx + ox, cy + oy);
    // nới vùng vẽ một chút để lúc rung không lộ mép
    const pad = 6.0;
    _viewRect = ui.Rect.fromLTRB(cx - halfW - pad, cy - halfH - pad, cx + halfW + pad, cy + halfH + pad);
  }

  /// Kẹp tâm camera trong map; map nhỏ hơn màn hình thì căn giữa.
  double _clampAxis(double value, double half, double max) {
    if (half * 2 >= max) return max / 2;
    return value.clamp(half, max - half).toDouble();
  }

  // ---------------------------------------------------------------- tương tác

  void _updateInteract() {
    final player = _player;
    final gameMap = _gameMap;
    if (player == null || gameMap == null) return;
    Interactable? target;
    if (!session.controlsLocked) {
      target = gameMap.nearestInteractable(player.position, GameConfig.interactRadius);
      var bestD = target == null
          ? GameConfig.interactRadius * GameConfig.interactRadius
          : _dist2(target.interactPoint, player.position);
      for (final npc in _npcs) {
        final d = _dist2(npc.interactPoint, player.position);
        if (d <= bestD) {
          bestD = d;
          target = npc;
        }
      }
    }
    // chặt cây, đào đá nhường chỗ cho đòn chém khi có quái ở gần (nút chính thành Chém)
    if (target != null && target.yieldsToCombat && _spawner?.mobNear(player.position, GameConfig.gatherYieldRadius) != null) {
      target = null;
    }
    _target = target;
    final label = target?.interactLabel;
    if (session.interactLabel.value != label) session.interactLabel.value = label;
  }

  double _dist2(Vector2 a, Vector2 b) {
    final dx = a.x - b.x;
    final dy = a.y - b.y;
    return dx * dx + dy * dy;
  }

  /// Nút Tương tác/Chém được bấm: có vật gần đó thì tương tác, không thì chém.
  void interact() {
    if (session.menu.value != GameMenu.none || _fadeDir != 0 || session.controlsLocked) return;
    if (_player?.isDead ?? false) return;
    final target = _target;
    if (target == null) {
      _combat?.attack();
      return;
    }
    target.interact(session);
  }

  /// Nút kỹ năng ở ô [slot] (0..2) được bấm.
  void useSkill(int slot) {
    if (session.menu.value != GameMenu.none || _fadeDir != 0 || session.controlsLocked) return;
    _combat?.useSkill(slot);
  }

  void _onNpcTalk(NpcDef def) => unawaited(_talkTo(def));

  /// Nói chuyện với NPC: Toàn quay mặt về phía họ, chọn đoạn thoại theo tiến độ rồi mở hộp thoại.
  Future<void> _talkTo(NpcDef def) async {
    if (session.controlsLocked || (_player?.isDead ?? false)) return;
    _player?.faceToward(Vector2(def.footX, def.footY - 16));
    final node = session.dialogue.db.pickNode(def.id, session);
    if (node == null) {
      session.showToast('${def.name} chưa có gì để nói.');
      return;
    }
    await session.dialogue.start(node);
  }

  // ---------------------------------------------------------------- ngất và hồi sinh

  /// Hết máu thì ngất, tối dần rồi hồi sinh ở điểm dịch chuyển đã kích hoạt gần nhất (không mất đồ).
  void _updateDeath(double dt) {
    final player = _player;
    if (player == null) return;
    if (!_knockedOut) {
      if (player.isDead) {
        _knockedOut = true;
        _koTimer = CombatConfig.knockoutTime;
        session.showToast('Toàn ngất đi...');
      }
      return;
    }
    _koTimer -= dt;
    if (_koTimer <= 0 && _fadeDir == 0) {
      _pendingRespawn = true;
      _fadeDir = 1;
    }
  }

  void _doRespawn() {
    final player = _player;
    final map = _map;
    if (player == null || map == null) return;
    TeleporterData? best;
    var bestD = double.infinity;
    for (final t in map.teleporters) {
      if (!session.unlocked.value.contains(t.id)) continue;
      final dx = player.position.x - t.footX;
      final dy = player.position.y - t.footY;
      final d = dx * dx + dy * dy;
      if (d < bestD) {
        bestD = d;
        best = t;
      }
    }
    if (best != null) {
      player.position = Vector2(best.arriveX, best.arriveY);
    } else {
      player.position = Vector2((map.spawnX + 0.5) * GameConfig.tile, (map.spawnY + 1) * GameConfig.tile);
    }
    player.facing = Facing.down;
    player.restoreAll();
    _knockedOut = false;
    _pendingRespawn = false;
    session.showToast(best != null ? 'Toàn tỉnh lại ở ${best.name}' : 'Toàn tỉnh lại');
    _followPlayer();
  }

  // ---------------------------------------------------------------- dịch chuyển

  /// Dịch chuyển tới điểm [id] (đã kích hoạt): màn hình tối dần, đổi chỗ, rồi sáng lại.
  void teleportTo(String id) {
    final map = _map;
    if (map == null || map.teleporterById(id) == null || _fadeDir != 0 || _knockedOut) return;
    session.menu.value = GameMenu.none; // đóng menu, game chạy tiếp
    _pendingTeleport = id;
    _fadeDir = 1;
  }

  void _updateFade(double dt) {
    if (_fadeDir == 0) return;
    _fade += _fadeDir * dt / GameConfig.fadeSeconds;
    if (_fadeDir > 0 && _fade >= 1) {
      _fade = 1;
      final id = _pendingTeleport;
      _pendingTeleport = null;
      if (id != null) _doTeleport(id);
      if (_pendingRespawn) _doRespawn();
      _fadeDir = -1;
    } else if (_fadeDir < 0 && _fade <= 0) {
      _fade = 0;
      _fadeDir = 0;
    }
    session.fade.value = _fade;
  }

  void _doTeleport(String id) {
    final player = _player;
    final tele = _map?.teleporterById(id);
    if (player == null || tele == null) return;
    player.position = Vector2(tele.arriveX, tele.arriveY);
    player.facing = Facing.down;
    _followPlayer();
  }

  // ---------------------------------------------------------------- cảnh phim

  /// Toàn bước vào làng lần đầu thì chiếu cảnh vào làng.
  void _checkTriggers() {
    if (_cutsceneRunning || _knockedOut || session.controlsLocked || session.menu.value != GameMenu.none || _fadeDir != 0) return;
    final player = _player;
    if (player == null) return;
    if (!session.hasFlag('village_entered')) {
      const r = GameConfig.villageRect;
      final tx = (player.position.x / GameConfig.tile).floor();
      final ty = ((player.position.y - 1) / GameConfig.tile).floor();
      if (tx >= r[0] && tx < r[2] && ty >= r[1] && ty < r[3]) {
        session.setFlag('village_entered'); // đặt ngay để không chiếu lại
        unawaited(playVillageEntry(this));
      }
    }
  }

  // Các lệnh dưới đây dành cho kịch bản trong cutscenes.dart. Bấm Bỏ qua thì chúng ném
  // CutsceneSkipped để kịch bản dừng lại ngay.

  void cutBegin() {
    _cutsceneRunning = true;
    _skipCutscene = false;
    joystick.reset();
    session.cutsceneActive.value = true;
  }

  /// Dọn sạch mọi hiệu ứng và trả điều khiển cho người chơi (kể cả khi bị bỏ qua giữa chừng).
  void cutEnd() {
    _player?.cancelWalk();
    session.dialogue.cancel();
    session.blackout.value = 0;
    session.flash.value = 0;
    session.bolt.value = 0;
    _camFocus = null;
    _camSmooth = true; // camera trượt về Toàn rồi tự chuyển sang bám sát
    _skipCutscene = false;
    _cutsceneRunning = false;
    session.cutsceneActive.value = false;
  }

  /// Nút Bỏ qua.
  void skipCutscene() {
    if (!_cutsceneRunning) return;
    _skipCutscene = true;
    _player?.cancelWalk();
    session.dialogue.cancel();
  }

  void _checkSkip() {
    if (_skipCutscene) throw const CutsceneSkipped();
  }

  /// Chờ [seconds] giây (theo đồng hồ thật, vẫn kiểm tra Bỏ qua).
  Future<void> cutWait(double seconds) async {
    final sw = Stopwatch()..start();
    while (sw.elapsedMilliseconds < seconds * 1000) {
      _checkSkip();
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    _checkSkip();
  }

  /// Mở đoạn thoại [nodeId] và chờ tới khi nói xong.
  Future<void> cutSay(String nodeId) async {
    _checkSkip();
    await session.dialogue.start(nodeId);
    _checkSkip();
  }

  /// Đổi độ đen của cảnh phim tới [to] (0 trong suốt, 1 đen kín) trong [seconds] giây.
  Future<void> cutBlackout(double to, double seconds) async {
    final from = session.blackout.value;
    final sw = Stopwatch()..start();
    while (true) {
      _checkSkip();
      final k = seconds <= 0 ? 1.0 : (sw.elapsedMilliseconds / (seconds * 1000)).clamp(0.0, 1.0).toDouble();
      session.blackout.value = from + (to - from) * k;
      if (k >= 1) break;
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
  }

  /// Tia sét: vẽ một đường sét và chớp trắng [times] lần.
  Future<void> cutFlash({int times = 3}) async {
    for (var i = 0; i < times; i++) {
      session.bolt.value = _rng.nextInt(1000000) + 1;
      session.flash.value = 1;
      await cutWait(0.08);
      session.flash.value = 0.3;
      await cutWait(0.07);
    }
    session.flash.value = 0;
    session.bolt.value = 0;
  }

  /// Đặt tiêu điểm camera tại [target] (tọa độ thế giới); null = quay về bám Toàn.
  void cutCameraFocus(Vector2? target) {
    _camFocus = target?.clone();
    _camSmooth = true;
  }

  /// Cho Toàn đi thẳng tới [target]. Nếu đường thẳng bị chặn (tường, cây, NPC) thì bỏ qua, không đi.
  Future<void> cutWalkPlayerTo(Vector2 target) async {
    final player = _player;
    final map = _map;
    if (player == null || map == null) return;
    final from = player.position.clone();
    final steps = (from.distanceTo(target) / 4).ceil();
    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      if (map.feetBlocked(from.x + (target.x - from.x) * t, from.y + (target.y - from.y) * t)) return;
    }
    await player.walkTo(target);
    _checkSkip();
  }

  /// Toàn quay mặt về phía [p].
  void cutFace(Vector2 p) => _player?.faceToward(p);

  /// Chân của NPC [id] (tọa độ thế giới), null nếu không có.
  Vector2? npcFoot(String id) {
    for (final n in _npcs) {
      if (n.def.id == id) return Vector2(n.def.footX, n.def.footY);
    }
    return null;
  }

  // ---------------------------------------------------------------- FPS

  void _updateFps(double dt) {
    _fpsTime += dt;
    _fpsFrames++;
    if (_fpsTime >= 0.5) {
      session.fps.value = (_fpsFrames / _fpsTime).round();
      _fpsTime = 0;
      _fpsFrames = 0;
    }
  }
}
