import 'package:flutter_test/flutter_test.dart';
import 'package:okey/domain/okey_tile.dart';

void main() {
  group('OkeyTile.createSet', () {
    test('creates 106 unique tile identities', () {
      final tiles = OkeyTile.createSet();

      expect(tiles, hasLength(106));
      expect(tiles.map((tile) => tile.id).toSet(), hasLength(106));
    });

    test('creates two copies of every colored number', () {
      final tiles = OkeyTile.createSet();

      for (final color in TileColor.values) {
        for (var number = 1; number <= 13; number++) {
          expect(
            tiles.where(
              (tile) => tile.color == color && tile.number == number,
            ),
            hasLength(2),
          );
        }
      }
    });

    test('includes exactly two false jokers', () {
      final tiles = OkeyTile.createSet();

      expect(tiles.where((tile) => tile.isFalseJoker), hasLength(2));
    });

    test('returns an unmodifiable tile set', () {
      final tiles = OkeyTile.createSet();

      expect(() => tiles.add(const OkeyTile(id: 999, color: TileColor.red, number: 1)), throwsUnsupportedError);
    });
  });
}
