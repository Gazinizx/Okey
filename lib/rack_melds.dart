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

// Insert into a fixed-width shelf. Consume the closest gaps, keeping the
// relative order of the other tiles. Only overflow can cross shelves.
void insertOnRack(List<int?> slots, int columns, int source, int target,
    {int width = 1, int grip = 0}) {
  final first = source - grip;
  if (source == target ||
      width < 1 ||
      grip < 0 ||
      grip >= width ||
      first < 0 ||
      target < 0 ||
      target >= slots.length ||
      first + width > slots.length ||
      first ~/ columns != (first + width - 1) ~/ columns) return;
  final moving = slots.sublist(first, first + width);
  if (moving.contains(null)) return;
  final base = target ~/ columns * columns;
  final start = (target - base - grip).clamp(0, columns - width);
  final end = start + width - 1;
  slots.fillRange(first, first + width, null);
  final row = slots.sublist(base, base + columns);
  final gaps = [
    for (int i = 0; i < columns; i++)
      if (row[i] == null) i
  ];
  int cost(int i) => i < start
      ? start - i
      : i > end
          ? i - end
          : 0;
  gaps.sort((a, b) =>
      cost(a) == cost(b) ? b.compareTo(a) : cost(a).compareTo(cost(b)));
  final consumed = gaps.take(width).toList()..sort();
  for (final i in consumed.reversed) {
    row.removeAt(i);
  }
  final overflow = width - consumed.length;
  if (overflow > 0) {
    final edge = start > columns - 1 - end ? 0 : row.length - overflow;
    slots.setRange(first, first + overflow, row, edge);
    row.removeRange(edge, edge + overflow);
  }
  row.insertAll(start, moving);
  slots.setRange(base, base + columns, row);
}
