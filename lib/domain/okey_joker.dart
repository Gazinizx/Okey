import 'okey_tile.dart';

/// The indicator is a normal numbered tile. The joker is the next number
/// in the same color; 13 wraps around to 1.
class OkeyJoker {
  const OkeyJoker._({
    required this.indicator,
    required this.color,
    required this.number,
  });

  factory OkeyJoker.fromIndicator(OkeyTile indicator) {
    if (indicator.isFalseJoker ||
        indicator.color == null ||
        indicator.number == null) {
      throw ArgumentError.value(
        indicator,
        'indicator',
        'Gösterge taşı renkli ve numaralı bir taş olmalıdır.',
      );
    }

    return OkeyJoker._(
      indicator: indicator,
      color: indicator.color!,
      number: indicator.number == 13 ? 1 : indicator.number! + 1,
    );
  }

  final OkeyTile indicator;
  final TileColor color;
  final int number;

  /// True only for the two physical tiles that act as the joker.
  bool isJoker(OkeyTile tile) =>
      !tile.isFalseJoker && tile.color == color && tile.number == number;

  /// A false joker represents the face/value of the actual joker tile.
  bool isFalseJoker(OkeyTile tile) => tile.isFalseJoker;
}
