/// Nơi chế tạo (spec mục 6.1). Lửa trại cũng là bếp: nấu ăn và ngồi nghỉ.
enum CraftStation { workbench, forge, stove }

extension CraftStationName on CraftStation {
  String get label => switch (this) {
        CraftStation.workbench => 'Bàn thủ công',
        CraftStation.forge => 'Lò rèn Ampe',
        CraftStation.stove => 'Bếp lửa',
      };
}

/// Một công thức. [group] là tên nhóm công thức cần được NPC dạy trước (null = biết sẵn).
class Recipe {
  const Recipe({
    required this.out,
    required this.station,
    required this.inputs,
    this.outCount = 1,
    this.group,
  });

  final String out;
  final int outCount;
  final CraftStation station;
  final Map<String, int> inputs;
  final String? group;
}

/// Bảng công thức, đúng như bảng trong spec mục 6.1.
const List<Recipe> craftRecipes = [
  Recipe(out: 'axe', station: CraftStation.workbench, inputs: {'wood': 3, 'stone': 2}, group: 'ampe'),
  Recipe(out: 'pickaxe', station: CraftStation.workbench, inputs: {'wood': 2, 'stone': 3}, group: 'ampe'),
  Recipe(out: 'rubber_glove', station: CraftStation.workbench, inputs: {'hide': 3, 'sap': 2}, group: 'ampe'),
  Recipe(out: 'herb_potion', station: CraftStation.workbench, inputs: {'herb': 3}, group: 'om'),
  Recipe(out: 'copper_wire', station: CraftStation.forge, inputs: {'copper_ore': 2}, group: 'ampe'),
  Recipe(out: 'copper_sword', station: CraftStation.forge, inputs: {'wood': 2, 'copper_ore': 4}, group: 'ampe'),
  Recipe(out: 'conduct_sword', station: CraftStation.forge, inputs: {'copper_sword': 1, 'remnant': 3}, group: 'ampe'),
  Recipe(out: 'lightning_sword', station: CraftStation.forge, inputs: {'conduct_sword': 1, 'jewel': 1}, group: 'ampe'),
  Recipe(out: 'fruit_soup', station: CraftStation.stove, inputs: {'fruit': 3}, group: 'om'),
  Recipe(out: 'meat_bun', station: CraftStation.stove, inputs: {'meat': 2, 'herb': 1}, group: 'fara'),
];
