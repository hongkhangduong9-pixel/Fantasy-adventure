import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';

import '../art/character_art.dart';
import '../art/palette.dart';
import '../combat/effects.dart';
import '../config.dart';
import '../world/map_data.dart';
import 'game_state.dart';
import 'joystick_controller.dart';

/// Hướng nhìn. Hướng trái dùng lại ảnh hướng phải rồi lật bằng code (spec mục 7).
enum Facing { down, up, left, right }

/// Hành động chiến đấu đang diễn ra (quyết định khung hình tay chân).
enum PlayerAction { none, slash, hut, day }

/// Nhân vật Toàn. `position` là điểm giữa hai bàn chân (anchor bottomCenter).
class Player extends PositionComponent {
  Player({
    required this.joystick,
    required this.art,
    required this.map,
    required this.session,
  }) : super(
          size: Vector2(GameConfig.charWidth, GameConfig.charHeight),
          anchor: Anchor.bottomCenter,
        );

  final JoystickController joystick;
  final CharacterArt art;
  final MapData map;
  final GameState session;

  Facing facing = Facing.down;
  bool moving = false;
  bool sprinting = false;

  // Đi theo kịch bản (cảnh phim): đích, thời gian tối đa còn lại và Future báo khi tới nơi.
  Vector2? _walkTarget;
  double _walkLeft = 0;
  Completer<void>? _walkDone;

  // ---- Chiến đấu ----

  /// Hành động đang làm và thời gian còn lại; CombatSystem đặt qua [startAction].
  PlayerAction action = PlayerAction.none;
  double actionTimer = 0;
  double _actionDuration = 1;

  /// Còn bay (kỹ năng Bay) trong từng này giây.
  double flyTimer = 0;

  /// Bất tử ngắn sau khi bị đánh.
  double invuln = 0;

  /// Điện tích tích được qua Hút (vẽ thành các quả cầu nhỏ quanh Toàn).
  int charge = 0;

  double _hitFlash = 0;
  double _time = 0;
  final Vector2 _knock = Vector2.zero();

  double _stamina = CombatConfig.baseStamina;
  double _exhaustTimer = 0;
  double _regenDelay = 0;
  double _animTime = 0;
  String _action = '';

  /// Khung đang hiển thị. null = không có ảnh, vẽ khối màu thay thế.
  ui.Image? _image;

  /// Có đang dùng khung hành động rộng (thân ở bên trái ảnh, cần căn lại) không.
  bool _wideFrame = false;

  final ui.Paint _imagePaint = ui.Paint()
    ..filterQuality = GameConfig.pngFilter
    ..isAntiAlias = false;
  final ui.Paint _blockPaint = ui.Paint();
  final ui.Paint _debugPaint = ui.Paint()
    ..color = const ui.Color(0xFF00FF66)
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = 0.5;

  bool get isDead => session.hp.value <= 0;
  bool get flying => flyTimer > 0;
  bool get exhaustedNow => _exhaustTimer > 0;

  /// Thể lực hiện có (chưa làm tròn).
  double get stamina => _stamina;

  double get _maxStamina => session.maxStamina.value;

  Vector2 get facingVec => switch (facing) {
        Facing.down => Vector2(0, 1),
        Facing.up => Vector2(0, -1),
        Facing.left => Vector2(-1, 0),
        Facing.right => Vector2(1, 0),
      };

  /// Điểm giữa thân (tọa độ thế giới), dùng để tính tầm đánh.
  Vector2 get bodyCenter => Vector2(position.x, position.y - 14);

  // ---------------------------------------------------------------- hành động

  /// Bắt đầu một hành động chiến đấu kéo dài [seconds] giây (đi chậm lại trong lúc đó).
  void startAction(PlayerAction a, double seconds) {
    action = a;
    _actionDuration = seconds;
    actionTimer = seconds;
    _animTime = 0;
  }

  /// Tiêu [cost] thể lực cho một đòn. false nếu đang thở dốc hoặc không đủ.
  bool trySpend(double cost) {
    if (_exhaustTimer > 0 || _stamina < cost) return false;
    _stamina -= cost;
    _regenDelay = CombatConfig.regenDelay;
    if (_stamina <= 0) {
      _stamina = 0;
      _exhaustTimer = GameConfig.exhaustTime;
      session.exhausted.value = true;
    }
    session.stamina.value = _stamina.floorToDouble();
    return true;
  }

  /// Bay lơ lửng [seconds] giây.
  void fly(double seconds) {
    flyTimer = seconds;
  }

  /// Bị quái đánh: trừ máu, hất lùi, bất tử ngắn. Đang bay hay đang bất tử thì né được.
  void takeHit(double damage, Vector2 from) {
    if (isDead || invuln > 0 || flying) return;
    final dmg = damage.roundToDouble();
    session.hp.value = math.max(0.0, session.hp.value - dmg);
    invuln = CombatConfig.invulnTime;
    _hitFlash = 0.15;
    actionTimer = 0;
    action = PlayerAction.none;
    final d = position - from;
    final len = d.length;
    if (len > 0.001) _knock.setValues(d.x / len * CombatConfig.hitKnock, d.y / len * CombatConfig.hitKnock);
    parent?.add(DamageText(position + Vector2(0, -30), '-${dmg.round()}', color: const ui.Color(0xFFFF6B6B)));
    session.combat.shake?.call(2.5, 0.2);
  }

  /// Hồi sinh đầy máu và thể lực (sau khi ngất, ở điểm dịch chuyển).
  void restoreAll() {
    session.hp.value = session.maxHp.value;
    _stamina = _maxStamina;
    _exhaustTimer = 0;
    _regenDelay = 0;
    session.exhausted.value = false;
    session.stamina.value = _stamina.floorToDouble();
    _knock.setZero();
    invuln = 1.5;
    flyTimer = 0;
    actionTimer = 0;
    action = PlayerAction.none;
    charge = 0;
  }

  /// Hồi đầy máu và thể lực khi nghỉ ngơi (không đổi vị trí).
  void rest() {
    session.hp.value = session.maxHp.value;
    _stamina = _maxStamina;
    _exhaustTimer = 0;
    session.exhausted.value = false;
    session.stamina.value = _stamina.floorToDouble();
  }

  // ---------------------------------------------------------------- vòng lặp

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    if (actionTimer > 0) {
      actionTimer -= dt;
      if (actionTimer <= 0) {
        actionTimer = 0;
        action = PlayerAction.none;
      }
    }
    if (flyTimer > 0) flyTimer = math.max(0.0, flyTimer - dt);
    if (invuln > 0) invuln -= dt;
    if (_hitFlash > 0) _hitFlash -= dt;
    _move(dt);
    _updateStamina(dt);
    _pickFrame(dt);
    // y-sort (spec mục 2): đứng thấp hơn trên màn hình thì vẽ sau, che lên vật phía trên.
    priority = position.y.round();
  }

  /// Đi theo cần gạt. Va chạm tính theo từng trục nên Toàn trượt dọc theo tường được.
  void _move(double dt) {
    // bị hất lùi (không bị khóa điều khiển cản)
    if (_knock.length2 > 4) {
      final kx = position.x + _knock.x * dt;
      if (!map.feetBlocked(kx, position.y)) position.x = kx;
      final ky = position.y + _knock.y * dt;
      if (!map.feetBlocked(position.x, ky)) position.y = ky;
      _knock.scale(math.exp(-10 * dt));
    } else {
      _knock.setZero();
    }

    // Đi theo cần gạt, hoặc đi thẳng tới đích khi cảnh phim ra lệnh [walkTo]. Đang nói chuyện,
    // xem cảnh phim hoặc đã ngất thì cần gạt bị khóa.
    double dx;
    double dy;
    final target = _walkTarget;
    final scripted = target != null;
    if (target != null) {
      _walkLeft -= dt;
      final vx = target.x - position.x;
      final vy = target.y - position.y;
      final dist = math.sqrt(vx * vx + vy * vy);
      if (dist < 2 || _walkLeft <= 0) {
        _finishWalk();
        moving = false;
        sprinting = false;
        return;
      }
      dx = vx / dist;
      dy = vy / dist;
    } else if (isDead || session.controlsLocked) {
      moving = false;
      sprinting = false;
      return;
    } else {
      dx = joystick.dx;
      dy = joystick.dy;
    }
    final len = math.sqrt(dx * dx + dy * dy);
    moving = scripted || len > GameConfig.joystickDeadZone;
    sprinting = !scripted && moving && joystick.sprint && _exhaustTimer <= 0 && _stamina > 0 && actionTimer <= 0;
    if (!moving) return;

    var speed = sprinting ? GameConfig.sprintSpeed : GameConfig.walkSpeed;
    if (actionTimer > 0) speed *= CombatConfig.actionMoveMult;
    if (flying) speed *= CombatConfig.flySpeedMult;
    final step = speed * dt;

    final nx = position.x + dx / len * step;
    if (!map.feetBlocked(nx, position.y)) position.x = nx;
    final ny = position.y + dy / len * step;
    if (!map.feetBlocked(position.x, ny)) position.y = ny;

    // quay mặt theo trục đẩy mạnh hơn
    if (dx.abs() > dy.abs()) {
      facing = dx > 0 ? Facing.right : Facing.left;
    } else {
      facing = dy > 0 ? Facing.down : Facing.up;
    }
  }

  /// Đi thẳng tới [target] (cảnh phim). Hoàn thành khi tới nơi hoặc sau [maxSeconds] giây
  /// (phòng khi bị chặn giữa đường), không bao giờ treo.
  Future<void> walkTo(Vector2 target, {double maxSeconds = 8}) {
    _finishWalk();
    _walkTarget = target.clone();
    _walkLeft = maxSeconds;
    final done = Completer<void>();
    _walkDone = done;
    return done.future;
  }

  /// Dừng đi theo kịch bản ngay.
  void cancelWalk() => _finishWalk();

  void _finishWalk() {
    _walkTarget = null;
    final d = _walkDone;
    _walkDone = null;
    if (d != null && !d.isCompleted) d.complete();
  }

  /// Quay mặt về phía điểm [p] (khi bắt đầu nói chuyện với NPC).
  void faceToward(Vector2 p) {
    final vx = p.x - position.x;
    final vy = p.y - position.y;
    if (vx.abs() > vy.abs()) {
      facing = vx > 0 ? Facing.right : Facing.left;
    } else {
      facing = vy > 0 ? Facing.down : Facing.up;
    }
  }

  /// Thể lực (spec mục 6.1): chạy nhanh tốn 10/giây, hết thì thở dốc 2 giây không chạy được,
  /// còn lại tự hồi khi đứng yên hoặc đi bộ. Đòn đánh và phép cũng tiêu thể lực qua [trySpend].
  void _updateStamina(double dt) {
    final max = _maxStamina;
    if (session.staminaRefill) {
      session.staminaRefill = false;
      _stamina = max;
      _exhaustTimer = 0;
      session.exhausted.value = false;
    }
    if (session.pendingStamina > 0) {
      _stamina = math.min(max, _stamina + session.pendingStamina);
      session.pendingStamina = 0;
    }
    if (_regenDelay > 0) _regenDelay -= dt;

    if (_exhaustTimer > 0) {
      _exhaustTimer -= dt;
      if (_exhaustTimer <= 0) {
        _exhaustTimer = 0;
        session.exhausted.value = false;
      }
    } else if (sprinting) {
      _stamina -= GameConfig.sprintCost * dt;
      if (_stamina <= 0) {
        _stamina = 0;
        _exhaustTimer = GameConfig.exhaustTime;
        sprinting = false;
        session.exhausted.value = true;
      }
    } else if (_regenDelay <= 0) {
      final regen = moving ? GameConfig.staminaRegenWalk : GameConfig.staminaRegenIdle;
      _stamina = math.min(max, _stamina + regen * dt);
    }
    if (_stamina > max) _stamina = max;
    final shown = _stamina.floorToDouble();
    if (shown != session.stamina.value) session.stamina.value = shown;
  }

  /// Khung hình của hành động đang làm, null nếu không có hành động hoặc thiếu ảnh.
  List<ui.Image> _actionFrames() {
    switch (action) {
      case PlayerAction.slash:
        return art.anim('slash_right');
      case PlayerAction.hut:
        return art.anim('hut_down');
      case PlayerAction.day:
        return art.anim('day_right');
      case PlayerAction.none:
        return const <ui.Image>[];
    }
  }

  /// Chọn khung hình theo hướng và trạng thái. Chỉ có 3 hướng ảnh: xuống, lên, phải.
  void _pickFrame(double dt) {
    if (!art.hasArt) {
      _image = null;
      return;
    }
    _wideFrame = false;
    if (action != PlayerAction.none && actionTimer > 0) {
      final af = _actionFrames();
      if (af.isNotEmpty) {
        final p = (1 - actionTimer / _actionDuration).clamp(0.0, 0.999).toDouble();
        _image = af[(p * af.length).floor()];
        _wideFrame = action != PlayerAction.hut; // chém và Đẩy hướng phải: thân nằm bên trái ảnh
        return;
      }
    }
    final walkKey = switch (facing) {
      Facing.up => 'walk_up',
      Facing.left || Facing.right => 'walk_right',
      Facing.down => 'walk_down',
    };
    final idleKey = switch (facing) {
      Facing.up => 'idle_up',
      Facing.left || Facing.right => 'idle_right',
      Facing.down => 'idle_down',
    };
    var key = moving ? walkKey : idleKey;
    var frames = art.anim(key);
    var still = false;
    if (frames.isEmpty && !moving) {
      // chưa có ảnh idle cho hướng này: giữ khung đầu của animation đi
      key = walkKey;
      frames = art.anim(key);
      still = true;
    }
    if (frames.isEmpty) {
      _image = null;
      return;
    }
    if (key != _action) {
      _action = key;
      _animTime = 0;
    }
    if (still) {
      _image = frames.first;
      return;
    }
    _animTime += dt;
    final step = !moving ? GameConfig.idleStep : (sprinting ? GameConfig.sprintStep : GameConfig.walkStep);
    _image = frames[(_animTime / step).floor() % frames.length];
  }

  // ---------------------------------------------------------------- vẽ

  @override
  void render(ui.Canvas canvas) {
    final lift = flying
        ? CombatConfig.flyLift * math.min(1.0, (CombatConfig.flyTime - flyTimer) * 6 + 0.2).clamp(0.0, 1.0).toDouble() +
            math.sin(_time * 6) * 1.2
        : 0.0;
    if (flying) {
      canvas.drawOval(
        ui.Rect.fromCenter(center: ui.Offset(size.x / 2, size.y - 1), width: 12, height: 4),
        ui.Paint()..color = const ui.Color(0x55000000),
      );
    }

    // nhấp nháy khi đang bất tử sau khi bị đánh
    final blinkOff = invuln > 0 && !flying && (invuln * 18).floor().isOdd;
    _imagePaint.color = ui.Color.fromRGBO(255, 255, 255, blinkOff ? 0.4 : (isDead ? 0.6 : 1.0));
    _imagePaint.colorFilter = _hitFlash > 0 ? const ui.ColorFilter.mode(ui.Color(0xFFFF8080), ui.BlendMode.srcATop) : null;

    canvas.save();
    canvas.translate(0, -lift);
    final image = _image;
    if (image == null) {
      _renderBlock(canvas);
    } else {
      // Mọi khung dùng chung một tỉ lệ, neo ở giữa bàn chân (đáy ảnh).
      final w = image.width * art.scale;
      final h = image.height * art.scale;
      final src = ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
      var left = (size.x - w) / 2;
      if (_wideFrame) {
        // khung chém/Đẩy rộng hơn thân (kiếm, tia điện ở bên phải): căn mép trái theo thân
        final idle = art.anim('idle_right');
        final bodyW = (idle.isNotEmpty ? idle.first.width * art.scale : size.x);
        left = (size.x - bodyW) / 2;
      }
      final dst = ui.Rect.fromLTWH(left, size.y - h, w, h);
      if (facing == Facing.left) {
        canvas.save();
        canvas.translate(size.x, 0);
        canvas.scale(-1, 1); // lật ngang quanh trục giữa thân
        canvas.drawImageRect(image, src, dst, _imagePaint);
        canvas.restore();
      } else {
        canvas.drawImageRect(image, src, dst, _imagePaint);
      }
    }
    canvas.restore();

    _renderCharge(canvas, lift);

    if (session.showCollision.value) {
      canvas.drawRect(
        ui.Rect.fromLTWH(
          size.x / 2 - GameConfig.feetHalfWidth,
          size.y - GameConfig.feetDepth,
          GameConfig.feetHalfWidth * 2,
          GameConfig.feetDepth,
        ),
        _debugPaint,
      );
    }
  }

  /// Điện tích tích được: các hạt sáng xoay quanh thân.
  void _renderCharge(ui.Canvas canvas, double lift) {
    if (charge <= 0) return;
    final cx = size.x / 2;
    final cy = size.y - 16 - lift;
    for (var i = 0; i < charge; i++) {
      final a = _time * 3 + i * math.pi * 2 / charge;
      final p = ui.Offset(cx + math.cos(a) * 11, cy + math.sin(a) * 5 - 6);
      canvas.drawCircle(p, 2.4, ui.Paint()..color = const ui.Color(0x6636D7FF));
      canvas.drawCircle(p, 1.3, ui.Paint()..color = const ui.Color(0xFFFFE36A));
    }
  }

  /// Hình thay thế khi thiếu ảnh: khối màu, chấm vàng chỉ hướng đang quay mặt.
  void _renderBlock(ui.Canvas canvas) {
    final p = _blockPaint;
    p.color = Palette.pants;
    canvas.drawRect(ui.Rect.fromLTWH(4, 22, 8, 10), p);
    p.color = Palette.hoodBlue;
    canvas.drawRect(ui.Rect.fromLTWH(2, 10, 12, 13), p);
    p.color = Palette.skin;
    canvas.drawRect(ui.Rect.fromLTWH(4, 1, 8, 10), p);
    if (facing == Facing.up) {
      p.color = Palette.hair; // quay lưng: thấy tóc
      canvas.drawRect(ui.Rect.fromLTWH(4, 1, 8, 7), p);
      return;
    }
    p.color = Palette.electricYellow;
    switch (facing) {
      case Facing.left:
        canvas.drawRect(ui.Rect.fromLTWH(4, 5, 3, 2), p);
      case Facing.right:
        canvas.drawRect(ui.Rect.fromLTWH(9, 5, 3, 2), p);
      default:
        canvas.drawRect(ui.Rect.fromLTWH(6, 6, 4, 2), p);
    }
  }
}
