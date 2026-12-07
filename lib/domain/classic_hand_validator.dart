import 'okey_joker.dart';
import 'okey_tile.dart';

/// Validates whether all 14 tiles can be partitioned into valid Classic Okey
/// groups (runs or same-number groups). Physical joker tiles are wildcards;
/// false jokers represent the indicator-derived joker tile.
class ClassicHandValidator {
  const ClassicHandValidator._();

  static bool canFinish(List<OkeyTile> hand, OkeyJoker joker) {
    if (hand.length != 14 ||
        hand.map((tile) => tile.id).toSet().length != hand.length) {
      return false;
    }

    final memo = <int, bool>{};

    bool solve(int remainingMask) {
      if (remainingMask == 0) return true;
      final cached = memo[remainingMask];
      if (cached != null) return cached;

      final firstIndex = _firstSetBit(remainingMask);
      final available = <int>[
        for (var i = firstIndex + 1; i < hand.length; i++)
          if ((remainingMask & (1 << i)) != 0) i,
      ];

      for (final groupSize in [3, 4]) {
        final needed = groupSize - 1;
        if (available.length < needed) continue;

        for (final rest in _combinations(available, needed)) {
          final groupIndices = [firstIndex, ...rest];
          final group = groupIndices.map((index) => hand[index]).toList();
          if (!_isValidGroup(group, joker)) continue;

          var nextMask = remainingMask;
          for (final index in groupIndices) {
            nextMask &= ~(1 << index);
          }
          if (solve(nextMask)) {
            memo[remainingMask] = true;
            return true;
          }
        }
      }

      memo[remainingMask] = false;
      return false;
    }

    return solve((1 << hand.length) - 1) ||
        _canFinishWithSevenPairs(hand, joker);
  }

  /// Classic Okey also permits finishing with seven identical-value pairs.
  /// A physical joker may represent any tile value; false jokers keep the
  /// indicator-derived joker face.
  static bool _canFinishWithSevenPairs(List<OkeyTile> hand, OkeyJoker joker) {
    final memo = <int, bool>{};

    bool solve(int remainingMask) {
      if (remainingMask == 0) return true;
      final cached = memo[remainingMask];
      if (cached != null) return cached;

      final first = _firstSetBit(remainingMask);
      final firstTile = hand[first];
      for (var other = first + 1; other < hand.length; other++) {
        if ((remainingMask & (1 << other)) == 0) continue;
        final otherTile = hand[other];
        if (!_canPair(firstTile, otherTile, joker)) continue;

        final nextMask = remainingMask & ~(1 << first) & ~(1 << other);
        if (solve(nextMask)) {
          memo[remainingMask] = true;
          return true;
        }
      }
      memo[remainingMask] = false;
      return false;
    }

    return solve((1 << hand.length) - 1);
  }

  static bool _canPair(OkeyTile first, OkeyTile second, OkeyJoker joker) {
    if (joker.isJoker(first) || joker.isJoker(second)) return true;
    final firstFace = first.isFalseJoker
        ? (color: joker.color, number: joker.number)
        : (color: first.color, number: first.number);
    final secondFace = second.isFalseJoker
        ? (color: joker.color, number: joker.number)
        : (color: second.color, number: second.number);
    return firstFace.color != null &&
        firstFace.number != null &&
        firstFace.color == secondFace.color &&
        firstFace.number == secondFace.number;
  }

  static int _firstSetBit(int mask) {
    var index = 0;
    while ((mask & (1 << index)) == 0) {
      index++;
    }
    return index;
  }

  static Iterable<List<int>> _combinations(List<int> values, int count) sync* {
    if (count == 0) {
      yield const [];
      return;
    }
    for (var i = 0; i <= values.length - count; i++) {
      for (final tail in _combinations(values.sublist(i + 1), count - 1)) {
        yield [values[i], ...tail];
      }
    }
  }

  static bool _isValidGroup(List<OkeyTile> group, OkeyJoker joker) {
    final wildcards = group.where(joker.isJoker).length;
    final regularTiles = group.where((tile) => !joker.isJoker(tile)).toList();
    if (regularTiles.any(
      (tile) => tile.isFalseJoker && (tile.color != null || tile.number != null),
    )) {
      return false;
    }

    final effectiveTiles = regularTiles.map((tile) {
      if (tile.isFalseJoker) {
        return (color: joker.color, number: joker.number);
      }
      if (tile.color == null || tile.number == null) {
        return (color: null, number: null);
      }
      return (color: tile.color, number: tile.number);
    }).toList();

    if (effectiveTiles.any((tile) => tile.color == null || tile.number == null)) {
      return false;
    }

    final numbers = effectiveTiles.map((tile) => tile.number!).toList();
    final colors = effectiveTiles.map((tile) => tile.color!).toList();

    // Same-number group: each color may appear only once; wildcards fill gaps.
    final sameNumber = numbers.toSet().length == 1 &&
        colors.toSet().length == colors.length &&
        colors.length + wildcards == group.length &&
        group.length <= 4;
    if (sameNumber) return true;

    // Run: same color, unique consecutive numbers, with wildcards filling gaps.
    if (colors.toSet().length != 1 || numbers.toSet().length != numbers.length) {
      return false;
    }

    for (var start = 1; start <= 14 - group.length; start++) {
      final end = start + group.length - 1;
      if (numbers.every((number) => number >= start && number <= end) &&
          (end - start + 1 - numbers.length) == wildcards) {
        return true;
      }
    }
    return false;
  }
}
