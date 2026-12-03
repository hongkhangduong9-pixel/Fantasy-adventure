/// Trạng thái điều khiển do giao diện ghi vào, game đọc mỗi khung hình.
/// Cần gạt: dx, dy trong khoảng -1..1 (dx dương = sang phải, dy dương = đi xuống màn hình).
class JoystickController {
  double dx = 0;
  double dy = 0;

  /// Đang giữ nút chạy nhanh.
  bool sprint = false;

  /// Nhả cần gạt (không đụng tới nút chạy nhanh vì đó là ngón tay khác).
  void resetStick() {
    dx = 0;
    dy = 0;
  }

  void reset() {
    resetStick();
    sprint = false;
  }
}
