import '../game/items.dart';
import '../game/gameplay.dart';

/// Câu đố VẬT PHẨM - CHÌA KHÓA (không có bảng riêng): khóa chỉ mở khi trong túi có đúng vật phẩm,
/// dùng xong thì mất. Rương "Kho khóa" ở Mỏ Đá dùng loại này (chìa khóa nằm trong Rương cổ ở Rừng Khô).
class KeyLockPuzzle {
  const KeyLockPuzzle({this.keyItem = 'key'});

  final String keyItem;

  /// Thử mở: có chìa thì lấy chìa và trả true, không có thì báo và trả false.
  bool tryOpen() {
    final name = itemDefs[keyItem]?.name ?? keyItem;
    if (Gameplay.count(keyItem) <= 0) {
      Gameplay.session.showToast('Cần $name để mở');
      return false;
    }
    Gameplay.session.inventory.remove(keyItem, 1);
    Gameplay.session.showToast('Đã dùng $name');
    return true;
  }
}
