import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';

import '../game/game_state.dart';
import '../game/player.dart';
import '../world/map_data.dart';
import '../config.dart';
import 'effects.dart';
import 'mob.dart';
import 'skills.dart';
import 'spawner.dart';

/// Quả cầu điện của Phóng: bay thẳng, trúng quái đầu tiên thì nổ.
class ElectricOrb extends PositionComponent {
  ElectricOrb({
    required Vector2 from,
    required Vector2 dir,
    required this.findMob,
    required this.onHit,
  })  : _vel = dir.scaled(CombatConfig.boltSpeed),
        super(position: from.clone(), priority: 900002);

  final Vector2 _vel;

  /// Quái sống gần điểm [p] trong bán kính [r], null nếu không có.
  final Mob? Function(Vector2 p, double r) findMob;

  /// Gọi khi trúng một quái (quả cầu biến mất sau đó).
  final void Function(Vector2 at, Mob mob) onHit;

  double _t = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    position.add(_vel.scaled(dt));
    final m = findMob(position, 6);
    if (m != null) {
      onHit(position.clone(), m);
      removeFromParent();
      return;
    }
    if (_t >= CombatConfig.boltLife) removeFromParent();
  }

  @override
  void render(ui.Canvas canvas) {
    final pulse = 1 + math.sin(_t * 30) * 0.15;
    canvas.drawCircle(ui.Offset.zero, 6 * pulse, ui.Paint()..color = const ui.Color(0x5536D7FF));
    canvas.drawCircle(ui.Offset.zero, 3.6 * pulse, ui.Paint()..color = const ui.Color(0xFF7EF3FF));
    canvas.drawCircle(ui.Offset.zero, 1.8, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  }
}

class _Delayed {
  _Delayed(this.t, this.fn);

  double t;
  final void Function() fn;
}

/// Điều khiển đòn đánh của Toàn: chém, sáu kỹ năng, nghỉ ngơi hồi máu (spec 6.1 và 6.2).
/// Giao diện gọi [attack] và [useSkill]; mọi sát thương đi qua đây.
class CombatSystem extends Component {
  CombatSystem({
    required this.player,
    required this.session,
    required this.spawner,
    required this.map,
  });

  final Player player;
  final GameState session;
  final MobSpawner spawner;
  final MapData map;

  final Map<SkillId, double> _cd = {for (final s in SkillId.values) s: 0.0};
  final List<_Delayed> _timers = <_Delayed>[];

  double _atkCd = 0;
  double _toastCd = 0;
  double _chargeTimer = 0;
  double _restTimer = 0;
  double _restCd = 0;

  // ---------------------------------------------------------------- điều kiện

  bool get _canAct =>
      !player.isDead && !session.controlsLocked && session.menu.value == GameMenu.none && player.actionTimer <= 0;

  bool _spend(double cost) {
    if (player.trySpend(cost)) return true;
    if (_toastCd <= 0) {
      session.showToast(player.exhaustedNow ? 'Hết thể lực, đang thở dốc' : 'Không đủ thể lực');
      _toastCd = 1.5;
    }
    return false;
  }

  void _delay(double seconds, void Function() fn) => _timers.add(_Delayed(seconds, fn));

  void _spawn(Component c) => parent?.add(c);

  void _shake(double amp, double secs) => session.combat.shake?.call(amp, secs);

  // ---------------------------------------------------------------- chém

  /// Sát thương của vũ khí mạnh nhất đang có trong túi.
  double _weaponDamage() {
    for (final e in CombatConfig.weaponDamage.entries) {
      if (session.inventory.countOf(e.key) > 0) return e.value;
    }
    return CombatConfig.unarmedDamage;
  }

  bool _hasConductiveSword() =>
      session.inventory.countOf('conduct_sword') > 0 || session.inventory.countOf('lightning_sword') > 0;

  /// Nút Chém (khi không có vật nào để tương tác).
  void attack() {
    if (!_canAct || _atkCd > 0) return;
    if (!_spend(CombatConfig.slashCost)) return;
    _atkCd = CombatConfig.slashCooldown;
    player.startAction(PlayerAction.slash, CombatConfig.slashTime);
    final dir = player.facingVec;
    _delay(CombatConfig.slashHitDelay, () => _slashHit(dir));
  }

  void _slashHit(Vector2 dir) {
    if (player.isDead) return;
    final origin = player.bodyCenter;
    final dmg = _weaponDamage() + session.progress.strength;
    var hits = 0;
    for (final m in spawner.alive) {
      final rel = m.center - origin;
      final fwd = rel.dot(dir);
      final side = (rel.x * dir.y - rel.y * dir.x).abs();
      final r = m.def.hitRadius;
      if (fwd > -6 - r && fwd < CombatConfig.slashReach + r && side < CombatConfig.slashHalfWidth + r) {
        _spawn(SparkBurst(m.center, inward: false, count: 6, radius: 10, life: 0.3));
        m.takeDamage(dmg, knockDir: rel, knockForce: CombatConfig.slashKnock);
        hits++;
      }
    }
    if (hits > 0) _shake(1.2, 0.08);
    session.skills.recordMultiHit(hits);
  }

  // ---------------------------------------------------------------- kỹ năng

  /// Nút kỹ năng ở ô [slot] (0..2) được bấm.
  void useSkill(int slot) {
    if (slot < 0 || slot >= session.skills.slots.length) return;
    final id = session.skills.slots[slot];
    if (id == null || !session.skills.isUnlocked(id)) return;
    if (!_canAct) return;
    if ((_cd[id] ?? 0) > 0) return;
    if (player.flying && id == SkillId.bay) return;
    if (!_spend(session.skills.costOf(id))) return;
    _cd[id] = skillDefs[id]!.cooldown;
    switch (id) {
      case SkillId.hut:
        _castHut();
      case SkillId.day:
        _castPush();
      case SkillId.goiSet:
        _castCall();
      case SkillId.phong:
        _castBolt();
      case SkillId.bay:
        _castFly();
      case SkillId.phongDien:
        _castBurst();
    }
  }

  void _addCharge() {
    if (player.charge < CombatConfig.maxCharge) player.charge++;
    _chargeTimer = CombatConfig.chargeDecay;
  }

  /// Hút: hút electron quanh người. Quái trong tầm bị kéo lại, mang điện dương; Toàn tích thêm 1 điện tích.
  void _castHut() {
    player.startAction(PlayerAction.hut, 0.55);
    _spawn(SparkBurst(player.bodyCenter, inward: true, count: 22, radius: CombatConfig.hutRadius, life: 0.5));
    _addCharge();
    _delay(0.3, () {
      if (player.isDead) return;
      final pc = player.bodyCenter;
      final mult = session.skills.damageMult(SkillId.hut);
      var hits = 0;
      for (final m in spawner.alive) {
        final reach = CombatConfig.hutRadius + m.def.hitRadius;
        if ((m.center - pc).length2 > reach * reach) continue;
        m.applyCharge(CombatConfig.chargedTime);
        m.pull(pc, CombatConfig.hutPull);
        m.takeDamage(CombatConfig.hutDamage * mult, stun: 0.35);
        hits++;
      }
      if (hits > 0) session.skills.recordUse(SkillId.hut);
      session.skills.recordMultiHit(hits);
    });
  }

  /// Đẩy: phóng điện thành tia ngắn về phía trước, dùng hết điện tích đã hút để mạnh thêm.
  void _castPush() {
    player.startAction(PlayerAction.day, 0.45);
    final dir = player.facingVec;
    _delay(0.2, () {
      if (player.isDead) return;
      final origin = player.bodyCenter;
      var dmg = CombatConfig.pushDamage + session.progress.strength + player.charge * CombatConfig.chargePerStack;
      dmg *= session.skills.damageMult(SkillId.day);
      if (_hasConductiveSword()) dmg *= CombatConfig.conductiveSwordPushMult;
      player.charge = 0;
      _spawn(ZapBeam(origin, dir, CombatConfig.pushReach));
      var hits = 0;
      for (final m in spawner.alive) {
        final rel = m.center - origin;
        final fwd = rel.dot(dir);
        final side = (rel.x * dir.y - rel.y * dir.x).abs();
        final r = m.def.hitRadius;
        if (fwd > -4 - r && fwd < CombatConfig.pushReach + r && side < CombatConfig.pushHalfWidth + r) {
          _spawn(SparkBurst(m.center, inward: false, count: 8, radius: 12, life: 0.3));
          m.takeDamage(dmg, knockDir: rel, knockForce: CombatConfig.pushKnock, stun: 0.4);
          hits++;
        }
      }
      if (hits > 0) {
        session.skills.recordUse(SkillId.day);
        _shake(1.8, 0.1);
      }
      session.skills.recordMultiHit(hits);
    });
  }

  /// Gọi sét: chọn quái gần nhất phía trước (hoặc một điểm trước mặt), khựng nó lại, rồi sét đánh xuống.
  void _castCall() {
    player.startAction(PlayerAction.hut, 0.7);
    final dir = player.facingVec;
    Mob? best;
    var bestDist = CombatConfig.callRange;
    for (final m in spawner.alive) {
      final rel = m.center - player.bodyCenter;
      final d = rel.length;
      if (d > bestDist || rel.dot(dir) < -4) continue;
      bestDist = d;
      best = m;
    }
    final target = best;
    final aim = target != null
        ? target.position.clone()
        : Vector2(player.position.x + dir.x * CombatConfig.callAhead, player.position.y + dir.y * CombatConfig.callAhead);
    target?.freeze(CombatConfig.callDelay + 0.1);
    _spawn(TelegraphRing(aim, CombatConfig.callRadius, CombatConfig.callDelay));
    _spawn(SparkBurst(aim, inward: true, count: 14, radius: 26, life: CombatConfig.callDelay));
    _delay(CombatConfig.callDelay, () {
      final at = (target != null && target.alive) ? target.position.clone() : aim;
      _spawn(LightningStrike(at, radius: CombatConfig.callRadius));
      _shake(4, 0.3);
      final base = (CombatConfig.callDamage + session.progress.strength) * session.skills.damageMult(SkillId.goiSet);
      var hits = 0;
      for (final m in spawner.alive) {
        final reach = CombatConfig.callRadius + m.def.hitRadius * 0.5;
        if ((m.position - at).length2 > reach * reach) continue;
        final dmg = base * (m.charged ? CombatConfig.callChargedMult : 1.0);
        m.takeDamage(dmg, knockDir: m.position - at, knockForce: 60, stun: 0.6);
        hits++;
      }
      if (hits > 0) session.skills.recordUse(SkillId.goiSet);
      session.skills.recordMultiHit(hits);
    });
  }

  /// Phóng: bắn quả cầu điện ra xa.
  void _castBolt() {
    player.startAction(PlayerAction.day, 0.35);
    final dir = player.facingVec;
    _delay(0.12, () {
      if (player.isDead) return;
      final dmg = (CombatConfig.boltDamage + session.progress.strength * 0.5) * session.skills.damageMult(SkillId.phong);
      _spawn(ElectricOrb(
        from: player.bodyCenter + dir.scaled(10),
        dir: dir,
        findMob: spawner.mobNear,
        onHit: (at, mob) {
          _spawn(SparkBurst(at, inward: false, count: 10, radius: 14, life: 0.3));
          mob.takeDamage(dmg, knockDir: mob.center - at, knockForce: 80, stun: 0.3);
          session.skills.recordUse(SkillId.phong);
          _shake(1.0, 0.06);
        },
      ));
    });
  }

  /// Bay: lơ lửng một lúc, quái không đánh trúng được.
  void _castFly() {
    player.fly(CombatConfig.flyTime);
    _spawn(ShockRing(player.position.clone(), 22, life: 0.3));
    session.skills.recordUse(SkillId.bay);
  }

  /// Phóng điện: vòng điện quanh người, trúng mọi quái trong tầm.
  void _castBurst() {
    player.startAction(PlayerAction.hut, 0.55);
    _delay(0.3, () {
      if (player.isDead) return;
      final c = player.bodyCenter;
      _spawn(ShockRing(player.position.clone(), CombatConfig.burstRadius, life: 0.45));
      _shake(3, 0.25);
      final dmg = (CombatConfig.burstDamage + session.progress.strength * 0.5) * session.skills.damageMult(SkillId.phongDien);
      var hits = 0;
      for (final m in spawner.alive) {
        final reach = CombatConfig.burstRadius + m.def.hitRadius;
        if ((m.center - c).length2 > reach * reach) continue;
        m.takeDamage(dmg, knockDir: m.center - c, knockForce: CombatConfig.burstKnock, stun: 0.4);
        hits++;
      }
      if (hits > 0) session.skills.recordUse(SkillId.phongDien);
      session.skills.recordMultiHit(hits);
    });
  }

  // ---------------------------------------------------------------- vòng lặp

  @override
  void update(double dt) {
    super.update(dt);
    if (_atkCd > 0) _atkCd -= dt;
    if (_toastCd > 0) _toastCd -= dt;
    _tickTimers(dt);
    _tickCooldowns(dt);
    _tickCharge(dt);
    _tickRest(dt);
  }

  void _tickTimers(double dt) {
    if (_timers.isEmpty) return;
    final due = <_Delayed>[];
    for (final d in _timers) {
      d.t -= dt;
      if (d.t <= 0) due.add(d);
    }
    _timers.removeWhere((d) => d.t <= 0);
    for (final d in due) {
      d.fn();
    }
  }

  void _tickCooldowns(double dt) {
    for (final id in SkillId.values) {
      double rem = _cd[id] ?? 0.0;
      if (rem > 0) {
        rem = math.max(0.0, rem - dt);
        _cd[id] = rem;
      }
      final total = skillDefs[id]!.cooldown;
      final frac = rem <= 0 ? 0.0 : (rem / total).clamp(0.0, 1.0).toDouble();
      final n = session.skills.cooldown[id]!;
      if ((frac - n.value).abs() > 0.02 || (frac == 0 && n.value != 0)) n.value = frac;
    }
  }

  /// Điện tích Toàn tích được tan dần nếu không dùng.
  void _tickCharge(double dt) {
    if (player.charge <= 0) return;
    _chargeTimer -= dt;
    if (_chargeTimer <= 0) player.charge = 0;
  }

  /// Đứng yên cạnh điểm dịch chuyển đã kích hoạt một lúc thì hồi đầy máu và thể lực (spec 6.1).
  void _tickRest(double dt) {
    if (_restCd > 0) _restCd -= dt;
    final standing = !player.moving && !player.isDead && player.actionTimer <= 0;
    var near = false;
    if (standing) {
      final r2 = CombatConfig.restRadius * CombatConfig.restRadius;
      for (final t in map.teleporters) {
        if (!session.unlocked.value.contains(t.id)) continue;
        final dx = player.position.x - t.footX;
        final dy = player.position.y - t.footY;
        if (dx * dx + dy * dy <= r2) {
          near = true;
          break;
        }
      }
    }
    final full = session.hp.value >= session.maxHp.value && player.stamina >= session.maxStamina.value - 0.5;
    if (!near || _restCd > 0 || full) {
      _restTimer = 0;
      return;
    }
    _restTimer += dt;
    if (_restTimer >= CombatConfig.restTime) {
      player.rest();
      _spawn(SparkBurst(player.bodyCenter, inward: true, count: 14, radius: 24, life: 0.6));
      session.showToast('Nghỉ ngơi: hồi đầy máu và thể lực');
      _restCd = CombatConfig.restCooldown;
      _restTimer = 0;
    }
  }
}
