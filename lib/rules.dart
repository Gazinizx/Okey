import 'dart:math';

typedef StateMap = Map<String, dynamic>;
StateMap deal(bool classic, Random rng) {
  final deck = List.generate(106, (i) => i)..shuffle(rng);
  final indicator = deck.removeAt(deck.indexWhere((i) => i < 104));
  return {
    'classic': classic,
    'indicator': indicator,
    'hands': [
      for (int p = 0; p < 4; p++)
        List.generate(
          (classic ? 14 : 21) + (p == 0 ? 1 : 0),
          (_) => deck.removeLast(),
        ),
    ],
    'deck': deck,
    'piles': [for (int i = 0; i < 4; i++) <int>[]],
    'groups': [],
    'opened': [0, 0, 0, 0],
    'turn': 0,
    'drawn': true,
    'winner': null,
    'rev': 0,
  };
}

class Rules {
  final StateMap s;
  Rules(this.s);
  bool get classic => s['classic'];
  int get wild => s['indicator'] ~/ 26 * 13 + (s['indicator'] ~/ 2 + 1) % 13;
  bool joker(int i) => i ~/ 2 == wild;
  int face(int i) => i >= 104 ? wild : i ~/ 2;
  int n(int i) => face(i) % 13 + 1;
  int c(int i) => face(i) ~/ 13;
  int score(List<int> a) {
    final fixed = a.where((i) => !joker(i)).toList();
    final k = a.length;
    if (k == 2) return fixed.map(face).toSet().length <= 1 ? 0 : -1;
    if (k < 3 || k > 13 || fixed.isEmpty) return -1;
    final nums = fixed.map(n).toSet();
    final colors = fixed.map(c).toSet();
    if (k <= 4 && nums.length == 1 && colors.length == fixed.length)
      return k * nums.first;
    if (colors.length != 1 || nums.length != fixed.length) return -1;
    for (int end = classic ? 14 : 13; end >= k; end--) {
      if (nums.every((x) => (x > end - k && x <= end) || (x == 1 && end == 14)))
        return k * (2 * end - k + 1) ~/ 2;
    }
    return -1;
  }

  // Grow legal melds by one tile. Every longer run contains a legal sub-run.
  List<List<int>> candidates(List<int> hand, bool pairs) {
    final out = <List<int>>[];
    final seen = <int>{};
    void grow(List<int> pos, int mask) {
      if (!seen.add(mask)) return;
      final a = pos.map((i) => hand[i]).toList();
      if (pos.length >= (pairs ? 2 : 3)) {
        if (score(a) < 0) return;
        out.add(a);
        if (pairs || pos.length == 13) return;
      }
      for (int i = 0; i < hand.length; i++) {
        if (mask & (1 << i) != 0) continue;
        if (pos.length < (pairs ? 2 : 3) && pos.isNotEmpty && i < pos.last)
          continue;
        grow([...pos, i], mask | (1 << i));
      }
    }

    grow([], 0);
    // Dart VM and dart2js may order equal sort keys differently. Preserve
    // generation order even when two physical copies have the same face.
    final rank = {
      for (final (index, meld) in out.indexed)
        meld: (points: score(meld), index: index)
    };
    return out
      ..sort((a, b) {
        final x = rank[a]!, y = rank[b]!;
        final byScore = y.points.compareTo(x.points);
        return byScore != 0 ? byScore : x.index.compareTo(y.index);
      });
  }

  List<List<int>>? split(List<int> hand, bool pairs, int target) {
    final options = candidates(hand, pairs);
    final memo = <int, int>{};
    final masks = [
      for (final a in options)
        a.fold<int>(0, (m, t) => m | (1 << hand.indexOf(t))),
    ];
    List<List<int>>? visit(int left, int need) {
      if (left == 0) return need <= 0 ? [] : null;
      if ((memo[left] ?? 9999) <= need) return null;
      memo[left] = need;
      for (int i = 0; i < options.length; i++) {
        final m = masks[i];
        if (m & (left & -left) == 0 || m & left != m) continue;
        final rest = visit(left ^ m, need - score(options[i]));
        if (rest != null) return [options[i], ...rest];
      }
      return null;
    }

    return visit((1 << hand.length) - 1, target);
  }

  bool wins(List<int> hand) =>
      hand.length == 14 &&
      (split(hand, true, 0) != null || split(hand, false, 0) != null);

  // Single-hand 101 scoring, including exhausted draws.
  void settle(int finisher, int last) {
    final multiplier =
        (finisher >= 0 && joker(last) ? 2 : 1) * (s['direct'] == true ? 2 : 1);
    int points(int seat) {
      if (seat == finisher) return -101 * multiplier;
      final mode = s['opened'][seat];
      if (mode == 0) return 202 * multiplier;
      final hand = List<int>.from(s['hands'][seat]);
      final sum = hand.fold<int>(0, (v, t) => v + (joker(t) ? 101 : n(t)));
      return sum * (mode == 2 ? 2 : 1) * multiplier;
    }

    final scores = List.generate(4, points);
    s['scores'] = scores;
    final lowest = scores.reduce(min);
    s['winner'] = scores.indexOf(lowest) == scores.lastIndexOf(lowest)
        ? scores.indexOf(lowest)
        : -1;
  }

  String? play(int p, String action, List<int> ids) {
    if (p < 0 || p > 3) return 'Geçersiz oyuncu';
    if (ids.isNotEmpty && const {'çek', 'sol', 'iade'}.contains(action))
      return 'Geçersiz taş';
    if (p != s['turn'] || s['winner'] != null) return 'Sıra sende değil';
    final h = s['hands'][p] as List;
    final deck = s['deck'] as List;
    final piles = s['piles'] as List;
    final groups = s['groups'] as List;
    final int opened = s['opened'][p];
    if (ids.length > h.length ||
        ids.toSet().length != ids.length ||
        !ids.every(h.contains)) return 'Geçersiz taş';
    if (action == 'çek' || action == 'sol') {
      final src = action == 'çek' ? deck : piles[(p + 3) % 4] as List;
      if (s['drawn'] || src.isEmpty) return 'Taş çekemezsin';
      final int t = src.removeLast();
      h.add(t);
      s['drawn'] = true;
      if (action == 'sol' && !classic) s['taken'] = t;
    } else {
      if (!s['drawn']) return 'Önce taş çek';
      if (action == 'at') {
        if (ids.length != 1 || s['taken'] != null)
          return 'Soldan aldığın taşı açmalısın';
        h.remove(ids.first);
        piles[p].add(ids.first);
        if (classic ? wins(h.cast<int>()) : h.isEmpty) {
          s['winner'] = p;
        } else if (deck.isEmpty) {
          s['winner'] = -1;
        }
        if (!classic && s['winner'] != null) settle(s['winner'], ids.first);
        s['drawn'] = false;
        s['turn'] = (p + 1) % 4;
      } else if (action == 'iade' && s['taken'] != null) {
        final t = s.remove('taken');
        h.remove(t);
        piles[(p + 3) % 4].add(t);
        s['drawn'] = false;
      } else {
        if (classic || ids.isEmpty || ids.length >= h.length)
          return 'Son taşı atmak için ayır';
        if (s['taken'] != null && !ids.contains(s['taken']))
          return 'Soldan alınan taşı kullan veya iade et';
        if (action.startsWith('okey:') &&
            opened != 0 &&
            ids.length == 1 &&
            !joker(ids.first)) {
          final index = int.tryParse(action.substring(5));
          if (index == null || index < 0 || index >= groups.length)
            return 'Per seç';
          final original = List<int>.from(groups[index]);
          final j = original.indexWhere(joker);
          if (j < 0) return 'Perde okey yok';
          final next = [...original]..[j] = ids.first;
          if (score(next) != score(original))
            return 'Taş okeyin yerine geçmiyor';
          groups[index] = next;
          h.add(original[j]);
        } else if ((action == 'işle' || action.startsWith('işle:')) &&
            opened != 0 &&
            ids.length == 1) {
          bool accepts(dynamic g) =>
              g.length >= 3 && score([...List<int>.from(g), ids.first]) > 0;
          final i = action == 'işle'
              ? groups.indexWhere(accepts)
              : int.tryParse(action.substring(5));
          if (i == null || i < 0 || i >= groups.length || !accepts(groups[i]))
            return 'Taş bu pere işlenemez';
          groups[i].add(ids.first);
        } else {
          // Optional group lengths preserve the player's exact partition.
          final segments = action.split(':');
          if (segments.length > 2) return 'Geçersiz işlem';
          action = segments.first;
          final pairs = action == 'çift';
          if (!pairs && action != 'aç') return 'Geçersiz işlem';
          if (opened == 2 && !pairs ||
              opened == 1 && pairs && !s['opened'].contains(2))
            return 'Açılış türü uygun değil';
          final direct = !pairs &&
              opened == 0 &&
              groups.isEmpty &&
              ids.length == h.length - 1;
          final minimumPairs = s['pairsMin'] as int? ?? 5;
          if (pairs && opened == 0 && ids.length < minimumPairs * 2)
            return 'En az $minimumPairs çift seç';
          final target = opened == 0 && !pairs && !direct
              ? (s['seriesMin'] as int? ?? 101)
              : 0;
          List<List<int>>? parts;
          if (segments.length == 1) {
            parts = split(ids, pairs, target);
          } else {
            parts = [];
            int pos = 0, total = 0;
            for (final entry in segments.last.split(',')) {
              final k = int.tryParse(entry);
              if (k == null ||
                  k > 13 ||
                  (pairs ? k != 2 : k < 3) ||
                  pos + k > ids.length) return 'Geçersiz per';
              final g = ids.sublist(pos, pos + k);
              final points = score(g);
              if (points < 0) return 'Geçersiz per';
              parts.add(g);
              total += points;
              pos += k;
            }
            if (pos != ids.length) return 'Geçersiz per';
            if (total < target) return 'Açılış barajı sağlanmadı';
          }
          if (parts == null)
            return opened == 0
                ? '101 puan veya 5 çift gerekli'
                : 'Geçersiz per';
          if (direct) s['direct'] = true;
          if (s['progressive'] == true && opened == 0) {
            if (pairs) {
              s['pairsMin'] = parts.length + 1;
            } else {
              s['seriesMin'] = parts.fold<int>(0, (v, g) => v + score(g)) + 1;
            }
          }
          groups.addAll(parts);
          if (opened == 0) s['opened'][p] = pairs ? 2 : 1;
        }
        s.remove('taken');
        h.removeWhere(ids.contains);
      }
    }
    s['rev']++;
    return null;
  }

  void bot() {
    final int p = s['turn'];
    if (!s['drawn']) play(p, 'çek', []);
    final hand = List<int>.from(s['hands'][p]);
    final keep = <int>{};
    final options = candidates(hand, false);
    for (final a in options) {
      if (keep.length + a.length < hand.length && !a.any(keep.contains))
        keep.addAll(a);
    }
    final pairs = <int>{};
    for (final a in candidates(hand, true)) {
      if (!a.any(pairs.contains) && pairs.length + 2 < hand.length)
        pairs.addAll(a);
    }
    if (!classic) {
      if (keep.isNotEmpty && s['opened'][p] != 2) play(p, 'aç', keep.toList());
      if (pairs.isNotEmpty && s['opened'][p] != 1)
        play(p, 'çift', pairs.toList());
      if (s['opened'][p] != 0) {
        for (final t in List<int>.from(s['hands'][p])) {
          if (s['hands'][p].length == 1) break;
          play(p, 'işle', [t]);
        }
      }
    }
    final remaining = List<int>.from(s['hands'][p]);
    int value(int t) => joker(t)
        ? 100
        : keep.contains(t)
            ? 50
            : remaining
                .where(
                  (x) =>
                      x != t &&
                      (n(t) == n(x) || c(x) == c(t) && (n(t) - n(x)).abs() < 3),
                )
                .length;
    remaining.sort((a, b) {
      final byValue = value(a).compareTo(value(b));
      return byValue != 0 ? byValue : a.compareTo(b);
    });
    if (classic &&
        (pairs.length == 14 || options.expand((a) => a).toSet().length >= 14)) {
      for (final t in remaining) {
        if (wins([...remaining]..remove(t))) {
          play(p, 'at', [t]);
          return;
        }
      }
    }
    play(p, 'at', [remaining.first]);
  }
}

StateMap view(StateMap s, int p) => {
      ...s,
      'deck': s['deck'].length,
      'hands': [
        for (int i = 0; i < 4; i++)
          i == p ? s['hands'][i] : s['hands'][i].length,
      ],
    };
