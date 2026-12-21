# Elyndra — Thung Lũng Aster

Game hành động phiêu lưu 2D top-down cho Android, xây bằng Flutter + Flame. Bản hiện tại là nền tảng chơi đơn offline: điều khiển cảm ứng, sáu vùng nối tiếp, chiến đấu và kỹ năng điện, hội thoại/nhiệm vụ, thu thập, HUD và lưu Guest cục bộ.

## Build trên máy có Flutter và Android SDK

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

APK nằm tại `build/app/outputs/flutter-apk/app-debug.apk`. Dự án bật landscape và immersive fullscreen.

## Build bằng GitHub

Đẩy repository lên GitHub; workflow **Android APK** chạy khi push lên `main`/`master` hoặc chạy thủ công. Workflow tạo Android host project, phân tích, test, build rồi đính APK debug vào Actions Artifacts với tên `Elyndra-debug-apk`.

## Điều khiển

- Joystick trái: di chuyển.
- ⚔: tấn công; NÉ: né.
- HÚT, ⚡, ☄: kỹ năng điện.
- TALK: tương tác với NPC / tiến hội thoại.
- Bản đồ và túi đồ mở từ nút menu góc phải.

Dữ liệu lưu cục bộ trên thiết bị. Cloud account và multiplayer chưa được nối backend.
