import 'package:flame/components.dart';

import '../crafting/recipes.dart';
import '../game/gameplay.dart';
import 'gather_objects.dart';
import 'map_data.dart';
import 'puzzle_objects.dart';

/// Chọn thành phần cho vật thể trên map: cây chặt được, đá đào được, bàn chế tạo, trụ câu đố, rương, ghi chép, khối đẩy.
/// GameMap._make gọi hàm này trước tiên; trả về null nếu là vật thể thường.
class ObjectFactory {
  ObjectFactory._();

  /// Đá được đào bằng Cuốc. Đá pha lê và quặng pha lê là vật trang trí thiêng, không đào.
  static const Set<String> _mineable = {'rock_grey_big', 'rock_grey_medium', 'rock_mossy_big', 'ore_copper_glow'};

  static Component? make(MapObjectData o) {
    if (o.item != null) return null;
    final spec = Gameplay.data.lookup(o.x, o.y, o.type);
    if (spec != null) {
      switch (spec['kind']) {
        case 'station':
          return StationObject(o, spec['k'] == 'forge' ? CraftStation.forge : CraftStation.workbench);
        case 'lamp':
          return LampObject(o);
        case 'terminal':
          return TerminalObject(o, spec['id'] as String);
        case 'chest':
          return ChestObject(o, spec);
        case 'note':
          return NoteObject(o, spec);
        case 'block':
          return PushBlockObject(o, spec['id'] as String);
        case 'plate':
          return PlateObject(o, spec['id'] as String);
      }
    }
    final t = o.type;
    if (t == 'prop_campfire') return StationObject(o, CraftStation.stove);
    if (t.startsWith('tree_')) return ChoppableTree(o);
    if (_mineable.contains(t)) return MineableRock(o);
    return null;
  }
}

