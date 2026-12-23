import 'rules.dart';

// The search is advisory. Only Rules.play can actually put a meld on the table.
List<int> suggest(Rules rules, List<int> hand, bool pairs, int? required) {
  final options = rules.candidates(hand, pairs);
  final masks = [
    for (final a in options)
      a.fold<int>(0, (m, t) => m | (1 << hand.indexOf(t)))
  ];
  final scores = [
    for (final a in options)
      (pairs ? 1 : rules.score(a)) +
          (required != null && a.contains(required) ? 1000 : 0)
  ];
  final byTile = List.generate(
      hand.length,
      (i) => [
            for (int j = 0; j < masks.length; j++)
              if (masks[j] & (1 << i) != 0) j
          ]);
  final cache = <int, (int, int)>{};
  int budget = 4500;
  (int, int) best(int left) {
    if (left == 0 || budget-- <= 0) return (0, 0);
    if (cache.containsKey(left)) return cache[left]!;
    final bit = left & -left;
    var result = (0, 0);
    for (final j in byTile[bit.bitLength - 1]) {
      final m = masks[j];
      if (m & left != m) continue;
      final rest = best(left ^ m);
      final value = rest.$1 + scores[j];
      if (value > result.$1) result = (value, m | rest.$2);
    }
    final skip = best(left ^ bit);
    return cache[left] = skip.$1 > result.$1 ? skip : result;
  }

  final full = (1 << hand.length) - 1;
  var answer = best(full);
  if (answer.$2 == full) {
    answer = (0, 0);
    for (int i = 0; i < hand.length; i++) {
      final next = best(full ^ (1 << i));
      if (next.$1 > answer.$1) answer = next;
    }
  }
  return [
    for (int i = 0; i < hand.length; i++)
      if (answer.$2 & (1 << i) != 0) hand[i]
  ];
}

List<int> arranged(Rules r, List<int> group) {
  final fixed = group.where((t) => !r.joker(t)).toList()
    ..sort((a, b) => r.n(a).compareTo(r.n(b)));
  if (group.length < 3 || fixed.map(r.c).toSet().length != 1) return group;
  final jokers = group.where(r.joker).toList();
  final first = (r.score(group) * 2 ~/ group.length - group.length + 1) ~/ 2;
  return [
    for (int i = first; i < first + group.length; i++)
      fixed.firstWhere((t) => r.n(t) == i, orElse: () => jokers.removeLast())
  ];
}
