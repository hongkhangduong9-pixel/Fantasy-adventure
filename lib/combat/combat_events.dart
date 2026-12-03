/// Thông tin một quái bị hạ, để nhiệm vụ (Giai đoạn 3/5) lắng nghe mà không đọc thẳng vào code chiến đấu.
class KillInfo {
  const KillInfo({required this.mobId, required this.zone, required this.flying});

  /// Mã loại quái (xem `mob_defs.dart`), ví dụ `thu_rung`, `quai_da`, `xac_chim`.
  final String mobId;

  /// Mã khu nơi quái xuất hiện: `start`, `dry`, `quarry`, `swamp`.
  final String zone;
  final bool flying;
}

typedef KillListener = void Function(KillInfo info);

/// Các sự kiện chiến đấu cho phần khác của game đăng ký lắng nghe.
class CombatEvents {
  final List<KillListener> _kill = <KillListener>[];

  /// Gọi [listener] mỗi khi một quái bị hạ.
  void onKill(KillListener listener) => _kill.add(listener);

  void emitKill(KillInfo info) {
    for (final l in List<KillListener>.of(_kill)) {
      l(info);
    }
  }

  /// Rung màn hình, do FantasyGame gắn vào. [amplitude] tính bằng đơn vị thế giới.
  void Function(double amplitude, double seconds)? shake;
}
