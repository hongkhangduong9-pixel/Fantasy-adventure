import 'dart:ui' show FilterQuality;

/// Mọi con số tạm của game nằm trong MỘT file này để chỉnh cho dễ (spec mục 6.1 và 6.2):
/// [GameConfig] thế giới, camera, di chuyển, hội thoại; [CombatConfig] chiến đấu, cấp độ, kỹ năng;
/// [CraftConfig] thu thập, chế tạo, câu đố.
class GameConfig {
  GameConfig._();

  // ---------- Thế giới và camera ----------

  /// Cạnh một ô nền, tính bằng đơn vị thế giới (tile 16x16).
  static const double tile = 16;

  /// Số ô nhìn thấy theo chiều dọc. Camera tự phóng to cho vừa màn hình ngang.
  static const double viewHeightTiles = 11;

  /// File dữ liệu map và atlas hình thế giới.
  static const String mapPath = 'assets/maps/voltage.json';
  static const String atlasImage = 'assets/atlas/world.png';
  static const String atlasJson = 'assets/atlas/world.json';

  /// Cạnh một chunk (số ô). Vật thể chỉ được tạo cho các chunk gần màn hình.
  static const int chunkTiles = 16;

  /// Nạp thêm vật thể ngoài mép màn hình (đơn vị thế giới), đủ lớn hơn cây/nhà cao nhất.
  static const double chunkMargin = 110;

  // ---------- Toàn ----------

  /// Toàn và NPC cao 2 ô, rộng 1 ô (spec: nhân vật 16x32).
  static const double charWidth = 16;
  static const double charHeight = 32;

  /// Chân Toàn dùng để va chạm: nửa bề rộng và chiều sâu (đơn vị thế giới).
  static const double feetHalfWidth = 5;
  static const double feetDepth = 6;

  /// Tốc độ đi và chạy nhanh, đơn vị thế giới mỗi giây.
  static const double walkSpeed = 70;
  static const double sprintSpeed = 120;

  /// Thời gian mỗi khung hình của animation (giây).
  static const double idleStep = 0.5;
  static const double walkStep = 0.14;
  static const double sprintStep = 0.09;

  // ---------- Thể lực (spec mục 6.1) ----------
  // Máu và thể lực tối đa tăng theo cấp nhân vật nên nằm ở CombatConfig (baseHp, baseStamina, hpPerLevel...).

  /// Chạy nhanh tốn 10 thể lực mỗi giây.
  static const double sprintCost = 10;

  /// Thể lực tự hồi mỗi giây khi đứng yên hoặc đi bộ.
  static const double staminaRegenIdle = 25;
  static const double staminaRegenWalk = 12;

  /// Hết thể lực thì thở dốc, không chạy được trong khoảng này (giây).
  static const double exhaustTime = 2;

  // ---------- Tương tác, túi đồ ----------

  /// Khoảng cách tối đa từ chân Toàn tới vật có thể tương tác.
  static const double interactRadius = 26;

  /// Có quái sống trong bán kính này (đơn vị thế giới) thì nút chính là Chém chứ không phải chặt cây, đào đá.
  static const double gatherYieldRadius = 80;

  /// Thời gian màn hình tối dần (hoặc sáng dần) khi dịch chuyển.
  static const double fadeSeconds = 0.25;

  /// Túi đồ 24 ô, mỗi ô tối đa 99 (spec mục 6.1).
  static const int invSlots = 24;
  static const int invMaxStack = 99;

  // ---------- Vẽ ảnh ----------

  /// Ảnh PNG nhân vật to hơn nhiều so với 16x32 nên cần lọc mịn khi thu nhỏ.
  /// Hình thế giới (atlas) vẽ đúng mật độ pixel nên dùng FilterQuality.none.
  static const FilterQuality pngFilter = FilterQuality.medium;

  /// Khung bỏ qua, theo tên animation ("tên_animation": {số khung}).
  /// Bộ ảnh Toàn mới (art_src/toan) sạch cả rồi và chỉ có khung 0 đến 2 khi đi. Ba dòng dưới đây chỉ là
  /// chốt an toàn: lỡ còn sót file toan_walk_*_3.png của bộ cũ trong assets thì khung đó bị bỏ qua.
  static const Map<String, Set<int>> skipFrames = {
    'toan_walk_down': {3},
    'toan_walk_up': {3},
    'toan_walk_right': {3},
  };

  // ---------- Joystick ----------

  /// Cạnh vùng chạm của joystick (logical pixel của Flutter).
  static const double joystickSize = 150;

  /// Gạt nhẹ hơn mức này (thang 0..1) thì coi như chưa gạt.
  static const double joystickDeadZone = 0.2;

  // ---------- Hội thoại, NPC, cảnh phim ----------

  static const String dialoguePath = 'assets/data/dialogues.json';
  static const String questsPath = 'assets/data/quests.json';

  /// Tốc độ chữ chạy trong hộp thoại (ký tự mỗi giây) và bề rộng tối đa của hộp.
  static const double typeCharsPerSecond = 38;
  static const double dialogueMaxWidth = 640;

  /// Đơn vị thế giới trên mỗi pixel ảnh NPC. Dùng chung một tỉ lệ nên người lớn cao ~2 ô,
  /// bé Tụ thấp hơn đúng theo ảnh gốc.
  static const double npcUnitsPerPixel = 0.1;

  /// Thời gian mỗi khung hình đứng yên của NPC (giây).
  static const double npcIdleStep = 0.6;

  /// Khung hình chữ nhật của làng theo ô [x0, y0, x1, y1), khớp ZONES trong tools/make_map.py.
  /// Toàn bước vào đây lần đầu thì chiếu cảnh vào làng.
  static const List<int> villageRect = [54, 38, 106, 82];

  /// Tốc độ camera trượt khi cảnh phim chuyển tiêu điểm (càng lớn càng nhanh).
  static const double cameraSmooth = 3.5;

  /// Thời gian sáng dần khi Toàn tỉnh dậy ở cảnh mở đầu (giây).
  static const double introFadeIn = 1.6;
}

/// Chiến đấu, cấp nhân vật, kỹ năng (spec mục 6.1 và 6.2).
class CombatConfig {
  CombatConfig._();

  // ---------- Cấp nhân vật (spec 6.2) ----------

  static const int maxLevel = 10;

  /// EXP cần để lên cấp N+1 là 40 x N.
  static const int expPerLevel = 40;

  static const double baseHp = 100;
  static const double baseStamina = 100;
  static const double hpPerLevel = 10;
  static const double staminaPerLevel = 5;
  static const double strengthPerLevel = 2;

  // ---------- Nguồn EXP (câu đố, nhiệm vụ phụ, boss gọi dùng) ----------

  static const int expMob = 10;
  static const int expPuzzleSmall = 30;
  static const int expPuzzleMain = 80;
  static const int expSideQuest = 60;
  static const int expBoss = 300;

  // ---------- Cấp thế giới (spec 6.2). Chỉ số = cấp thế giới - 1 ----------

  static const List<double> mobHpMult = [1.0, 1.5, 2.0, 2.5];
  static const List<double> mobDamageMult = [1.0, 1.3, 1.6, 2.0];
  static const List<double> rewardMult = [1.0, 1.3, 1.6, 2.0];

  // ---------- Thể lực của đòn đánh (spec 6.1) ----------

  static const double slashCost = 8;

  /// Sau khi tiêu thể lực, khoảng này (giây) thể lực không tự hồi để không đánh mãi được.
  static const double regenDelay = 0.8;

  // ---------- Chém ----------

  static const double slashTime = 0.34;
  static const double slashHitDelay = 0.14;
  static const double slashCooldown = 0.42;

  /// Sát thương vũ khí theo mã vật phẩm (lấy món mạnh nhất đang có trong túi).
  /// Mã khớp bảng vật phẩm trong game/items.dart.
  static const Map<String, double> weaponDamage = {
    'lightning_sword': 30,
    'conduct_sword': 22,
    'copper_sword': 18,
    'stick': 10,
  };
  static const double unarmedDamage = 5;

  /// Vùng chém: dài về phía trước, rộng hai bên (đơn vị thế giới).
  static const double slashReach = 28;
  static const double slashHalfWidth = 18;
  static const double slashKnock = 70;

  // ---------- Kỹ năng ----------

  /// Sức mạnh của Toàn cộng vào sát thương đòn chém và Đẩy; kỹ năng khác cộng một nửa.
  static const double hutRadius = 64;
  static const double hutDamage = 4;
  static const double hutPull = 16;
  static const double chargedTime = 8; // mục tiêu mang điện dương trong giây này
  static const int maxCharge = 3; // điện tích Toàn tích được qua Hút
  static const double chargeDecay = 12; // không dùng thì mất sau giây này
  static const double chargePerStack = 8; // mỗi điểm cộng vào sát thương Đẩy

  static const double pushDamage = 18;
  static const double pushReach = 64;
  static const double pushHalfWidth = 14;
  static const double pushKnock = 150;

  static const double callDamage = 45;
  static const double callRange = 120; // tìm mục tiêu phía trước trong tầm này
  static const double callAhead = 56; // không có mục tiêu thì sét đánh chỗ cách chân từng này
  static const double callDelay = 0.7;
  static const double callRadius = 34;
  static const double callChargedMult = 1.5; // mục tiêu đang mang điện dương

  static const double boltDamage = 14;
  static const double boltSpeed = 190;
  static const double boltLife = 0.8;

  static const double flyTime = 3;
  static const double flySpeedMult = 1.25;
  static const double flyLift = 10;

  static const double burstDamage = 22;
  static const double burstRadius = 58;
  static const double burstKnock = 120;

  /// Bậc thành thạo: dùng trúng 30 lần lên bậc 2, 80 lần lên bậc 3.
  static const int masteryTier2 = 30;
  static const int masteryTier3 = 80;
  static const List<double> masteryDamage = [1.0, 1.25, 1.5];
  static const List<double> masteryCost = [1.0, 0.85, 0.7];

  /// Lực đánh lên kiếm dẫn điện: Đẩy mạnh hơn 50%.
  static const double conductiveSwordPushMult = 1.5;

  // ---------- Quái ----------

  /// Quái chỉ hoạt động khi ở gần Toàn hơn khoảng này (đơn vị thế giới) để đỡ tốn máy.
  static const double mobActiveRadius = 300;

  /// Thời gian hồi sinh quái sau khi bị hạ (giây).
  static const double mobRespawnTime = 90;

  /// Quái chỉ hồi sinh khi Toàn đứng xa chỗ đó hơn khoảng này.
  static const double mobRespawnClear = 220;

  static const double mobDieTime = 0.9;
  static const double mobFadeTime = 0.4;
  static const double mobHurtStun = 0.25;

  /// Khoảng cách tối thiểu (ô) từ điểm xuất phát và cột dịch chuyển tới chỗ quái xuất hiện.
  static const int spawnSafeTiles = 12;
  static const int teleporterSafeTiles = 9;

  // ---------- Toàn bị đánh ----------

  static const double invulnTime = 0.9;
  static const double hitKnock = 90;
  static const double actionMoveMult = 0.4; // vừa đánh vừa đi chậm lại

  /// Hồi sinh sau khi ngất (giây tối đi trước khi hiện ở điểm dịch chuyển).
  static const double knockoutTime = 1.0;

  // ---------- Hồi máu ----------

  /// Đứng yên cạnh điểm dịch chuyển đã kích hoạt từng này giây thì hồi đầy máu và thể lực.
  static const double restRadius = 40;
  static const double restTime = 1.5;
  static const double restCooldown = 20;

  // ---------- Vật rơi ----------

  static const double pickupRadius = 20;
  static const double dropLife = 120;
}

/// Thu thập, chế tạo, câu đố (spec mục 6.1). Thể lực của phép dùng trong câu đố lấy từ SkillBook (CombatConfig).
class CraftConfig {
  CraftConfig._();

  // ---------- Thu thập ----------

  /// Số cú chặt một cây, và thể lực mỗi cú (spec: 3 cú, 8 thể lực).
  static const int chopHits = 3;
  static const double chopStamina = 8;

  /// Đào đá 3-4 cú, thể lực mỗi cú 10. Đá thường 3 cú, quặng đồng 4 cú.
  static const int mineHitsRock = 3;
  static const int mineHitsOre = 4;
  static const double mineStamina = 10;

  /// Cây và đá mọc lại sau chừng này giây CHƠI (game tạm dừng khi mở menu thì đồng hồ cũng dừng).
  static const double regrowSeconds = 300;

  /// Thời gian chờ giữa hai cú chặt/đào (giây).
  static const double hitCooldown = 0.35;

  // ---------- Câu đố ----------

  /// Máu mất khi nối sai làm điện giật (không bao giờ kéo máu xuống dưới 1: câu đố không làm Toàn ngất).
  static const double shockDamage = 10;
}
