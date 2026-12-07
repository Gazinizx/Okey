enum TileColor {
  red,
  yellow,
  blue,
  black,
}

class OkeyTile {
  const OkeyTile({
    required this.id,
    this.color,
    this.number,
    this.isFalseJoker = false,
  }) : assert(
          isFalseJoker ||
              (color != null && number != null && number >= 1 && number <= 13),
        );

  final int id;
  final TileColor? color;
  final int? number;
  final bool isFalseJoker;

  static List<OkeyTile> createSet() {
    final tiles = <OkeyTile>[];
    var id = 0;

    for (final color in TileColor.values) {
      for (var number = 1; number <= 13; number++) {
        for (var copy = 0; copy < 2; copy++) {
          tiles.add(
            OkeyTile(id: id++, color: color, number: number),
          );
        }
      }
    }

    tiles
      ..add(OkeyTile(id: id++, isFalseJoker: true))
      ..add(OkeyTile(id: id, isFalseJoker: true));

    return List.unmodifiable(tiles);
  }

  @override
  bool operator ==(Object other) =>
      other is OkeyTile &&
      other.id == id &&
      other.color == color &&
      other.number == number &&
      other.isFalseJoker == isFalseJoker;

  @override
  int get hashCode => Object.hash(id, color, number, isFalseJoker);
}
