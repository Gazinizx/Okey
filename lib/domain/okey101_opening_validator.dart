import 'okey_joker.dart';
import 'okey_tile.dart';

/// The face a physical joker represents inside a declared meld.
class Okey101Face {
  const Okey101Face({required this.color, required this.number});

  final TileColor color;
  final int number;

  @override
  bool operator ==(Object other) =>
      other is Okey101Face &&
      other.color == color &&
      other.number == number;

  @override
  int get hashCode => Object.hash(color, number);
}

/// A declared 101 meld. Physical joker tiles must have an explicit face
/// assignment; false jokers always represent the indicator-derived joker.
class Okey101Meld {
  Okey101Meld({
    required List<OkeyTile> tiles,
    Map<int, Okey101Face> jokerAssignments = const {},
  })  : tiles = List.unmodifiable(tiles),
        jokerAssignments = Map.unmodifiable(jokerAssignments);

  final List<OkeyTile> tiles;
  final Map<int, Okey101Face> jokerAssignments;
}

class Okey101OpeningResult {
  const Okey101OpeningResult({
    required this.isValid,
    required this.total,
    required this.threshold,
  });

  final bool isValid;
  final int total;
  final int threshold;
}

/// Validates a standard 101 Okey opening made from runs and same-number sets.
///
/// Table variants such as pair opening are deliberately not assumed here.
class Okey101OpeningValidator {
  const Okey101OpeningValidator._();

  static Okey101OpeningResult evaluate({
    required List<Okey101Meld> melds,
    required OkeyJoker joker,
    int threshold = 101,
  }) {
    if (threshold < 1) {
      throw ArgumentError.value(threshold, 'threshold', 'Eşik pozitif olmalıdır.');
    }

    final usedIds = <int>{};
    var total = 0;
    for (final meld in melds) {
      if (!_isValidMeld(meld, joker, usedIds)) {
        return Okey101OpeningResult(
          isValid: false,
          total: total,
          threshold: threshold,
        );
      }
      total += _meldValue(meld, joker);
    }

    return Okey101OpeningResult(
      isValid: melds.isNotEmpty && total >= threshold,
      total: total,
      threshold: threshold,
    );
  }

  static bool _isValidMeld(
    Okey101Meld meld,
    OkeyJoker joker,
    Set<int> usedIds,
  ) {
    final tiles = meld.tiles;
    if (tiles.length < 3 || tiles.length > 13 ||
        tiles.map((tile) => tile.id).toSet().length != tiles.length) {
      return false;
    }

    for (final tile in tiles) {
      if (!usedIds.add(tile.id)) return false;
      final isPhysicalJoker = joker.isJoker(tile);
      final assignment = meld.jokerAssignments[tile.id];
      if (isPhysicalJoker) {
        if (assignment == null ||
            assignment.number < 1 ||
            assignment.number > 13) {
          return false;
        }
      } else if (assignment != null) {
        return false;
      }
      if (tile.isFalseJoker &&
          (tile.color != null || tile.number != null)) {
        return false;
      }
      if (!tile.isFalseJoker &&
          (tile.color == null ||
              tile.number == null ||
              tile.number! < 1 ||
              tile.number! > 13)) {
        return false;
      }
    }

    if (meld.jokerAssignments.keys.any(
      (id) => !tiles.any((tile) => tile.id == id && joker.isJoker(tile)),
    )) {
      return false;
    }

    final faces = tiles.map((tile) {
      if (joker.isJoker(tile)) return meld.jokerAssignments[tile.id]!;
      if (tile.isFalseJoker) {
        return Okey101Face(color: joker.color, number: joker.number);
      }
      return Okey101Face(color: tile.color!, number: tile.number!);
    }).toList();

    final sameNumber = faces.every((face) => face.number == faces.first.number) &&
        faces.map((face) => face.color).toSet().length == faces.length &&
        faces.length <= 4;
    if (sameNumber) return true;

    if (faces.map((face) => face.color).toSet().length != 1) return false;
    final numbers = faces.map((face) => face.number).toList()..sort();
    if (numbers.toSet().length != numbers.length) return false;

    for (var i = 1; i < numbers.length; i++) {
      if (numbers[i] != numbers[i - 1] + 1) return false;
    }
    return true;
  }

  static int _meldValue(Okey101Meld meld, OkeyJoker joker) {
    return meld.tiles.fold<int>(0, (sum, tile) {
      if (joker.isJoker(tile)) {
        return sum + meld.jokerAssignments[tile.id]!.number;
      }
      return sum + (tile.isFalseJoker ? joker.number : tile.number!);
    });
  }
}
