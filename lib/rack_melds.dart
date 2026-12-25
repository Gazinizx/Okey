import 'rules.dart';

// Read only entire blocks separated by the player. Never search within a
// block, combine rows, or reorder a hand.
List<List<int>> rackBlocks(Rules rules, List<int?> slots, int columns,
    {required bool pairs}) {
  final parts = <List<int>>[];
  var block = <int>[];
  for (int i = 0; i < slots.length; i++) {
    final id = slots[i];
    if (id != null) block.add(id);
    if (id == null || (i + 1) % columns == 0 || i == slots.length - 1) {
      if (pairs
          ? block.length == 2 && rules.score(block) == 0
          : block.length >= 3 && orderedRackGroup(rules, block))
        parts.add(block);
      block = <int>[];
    }
  }
  return parts;
}

bool orderedRackGroup(Rules rules, List<int> group) {
  if (rules.score(group) < 0) return false;
  final fixed = group.where((t) => !rules.joker(t));
  if (fixed.map(rules.n).toSet().length == 1) return true;
  for (final step in [1, -1]) {
    final index = group.indexOf(fixed.first);
    final first = rules.n(fixed.first);
    final start =
        (rules.classic && step == -1 && first == 1 ? 14 : first) - index * step;
    final end = start + (group.length - 1) * step;
    if (start < 1 || end < 1 || start > 14 || end > 14) continue;
    if (!rules.classic && (start == 14 || end == 14)) continue;
    if (group.indexed.every((item) =>
        rules.joker(item.$2) ||
        rules.n(item.$2) == (start + step * item.$1 - 1) % 13 + 1)) return true;
  }
  return false;
}

// Explicit drafts own their physical tiles. A whole block either counts once
// or stays unmarked. Removing a draft must not join unrelated rack fragments.
List<List<int>> rackGroups(
    Rules rules, List<int?> slots, int columns, List<List<int>> drafts) {
  final reserved = drafts.expand((group) => group).toSet();
  return [
    ...drafts,
    for (final pairs in [false, true])
      for (final block in rackBlocks(rules, slots, columns, pairs: pairs))
        if (!block.any(reserved.contains)) block
  ];
}
