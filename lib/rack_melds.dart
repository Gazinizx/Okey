import 'rules.dart';

// Check only adjacent, already ordered tiles. Never rearrange the hand.
List<List<int>> rackMelds(
    Rules rules, List<int?> slots, int columns, Iterable<List<int>> manual) {
  if (manual.isNotEmpty && manual.first.length == 2) return [];
  final reserved = manual.expand((g) => g).toSet();
  // Two runs may touch. Prefer covering both over extending the first
  // into the second. Equal coverage prefers one continuous long run.
  final covered = List.filled(slots.length + 1, 0);
  final lengths = List.filled(slots.length, 0);
  for (var i = slots.length - 1; i >= 0; i--) {
    covered[i] = covered[i + 1];
    final rowEnd = (i ~/ columns + 1) * columns;
    final group = <int>[];
    for (var j = i; j < rowEnd && j < slots.length && group.length < 13; j++) {
      final id = slots[j];
      if (id == null || reserved.contains(id)) break;
      group.add(id);
      if (group.length < 3) continue;
      if (!_ordered(rules, group)) break;
      final count = group.length + covered[j + 1];
      if (count >= covered[i]) {
        lengths[i] = group.length;
        covered[i] = count;
      }
    }
  }
  final result = <List<int>>[];
  for (var i = 0; i < slots.length;) {
    final n = lengths[i];
    if (n > 0) result.add(slots.sublist(i, i + n).cast<int>());
    i += n == 0 ? 1 : n;
  }
  return result;
}

bool _ordered(Rules rules, List<int> group) {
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
