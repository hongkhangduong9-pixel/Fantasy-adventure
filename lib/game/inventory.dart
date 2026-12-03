import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../config.dart';

class ItemStack {
  ItemStack(this.id, this.count);

  final String id;
  int count;
}

/// Túi đồ 24 ô, mỗi ô tối đa 99 (spec mục 6.1). Báo cho giao diện khi có thay đổi.
class Inventory extends ChangeNotifier {
  final List<ItemStack?> slots = List<ItemStack?>.filled(GameConfig.invSlots, null);

  /// Thêm [count] vật phẩm. Trả về số còn dư không nhét vừa (0 = nhét hết).
  int add(String id, [int count = 1]) {
    var left = count;
    const cap = GameConfig.invMaxStack;
    for (final s in slots) {
      if (left == 0) break;
      if (s != null && s.id == id && s.count < cap) {
        final put = math.min(cap - s.count, left);
        s.count += put;
        left -= put;
      }
    }
    for (var i = 0; i < slots.length && left > 0; i++) {
      if (slots[i] == null) {
        final put = math.min(cap, left);
        slots[i] = ItemStack(id, put);
        left -= put;
      }
    }
    if (left != count) notifyListeners();
    return left;
  }

  /// Tổng số vật phẩm [id] đang có.
  int countOf(String id) {
    var n = 0;
    for (final s in slots) {
      if (s != null && s.id == id) n += s.count;
    }
    return n;
  }

  /// Bỏ [count] vật phẩm [id] khỏi túi (lấy từ các ô cuối trước). Không đủ thì không bỏ gì và trả về false.
  bool remove(String id, [int count = 1]) {
    if (count <= 0 || countOf(id) < count) return false;
    var left = count;
    for (var i = slots.length - 1; i >= 0 && left > 0; i--) {
      final s = slots[i];
      if (s == null || s.id != id) continue;
      final take = math.min(s.count, left);
      s.count -= take;
      left -= take;
      if (s.count <= 0) slots[i] = null;
    }
    notifyListeners();
    return true;
  }

  /// Còn đủ chỗ chứa thêm [count] vật phẩm [id] không (kể cả ghép vào chồng đang có).
  bool canFit(String id, int count) {
    var room = 0;
    for (final s in slots) {
      if (s == null) {
        room += GameConfig.invMaxStack;
      } else if (s.id == id) {
        room += GameConfig.invMaxStack - s.count;
      }
    }
    return room >= count;
  }
}
