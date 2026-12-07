import 'package:flutter_test/flutter_test.dart';
import 'package:okey/domain/okey_joker.dart';
import 'package:okey/domain/okey_tile.dart';

void main() {
  group('OkeyJoker.fromIndicator', () {
    test('selects the next number in the indicator color', () {
      final indicator = OkeyTile(
        id: 1,
        color: TileColor.blue,
        number: 6,
      );

      final joker = OkeyJoker.fromIndicator(indicator);

      expect(joker.indicator, indicator);
      expect(joker.color, TileColor.blue);
      expect(joker.number, 7);
      expect(
        joker.isJoker(
          OkeyTile(id: 2, color: TileColor.blue, number: 7),
        ),
        isTrue,
      );
      expect(
        joker.isJoker(
          OkeyTile(id: 3, color: TileColor.red, number: 7),
        ),
        isFalse,
      );
    });

    test('wraps from 13 to 1', () {
      final joker = OkeyJoker.fromIndicator(
        OkeyTile(id: 1, color: TileColor.red, number: 13),
      );

      expect(joker.number, 1);
      expect(
        joker.isJoker(
          OkeyTile(id: 2, color: TileColor.red, number: 1),
        ),
        isTrue,
      );
    });

    test('does not treat false jokers as physical joker tiles', () {
      final joker = OkeyJoker.fromIndicator(
        OkeyTile(id: 1, color: TileColor.black, number: 12),
      );
      const falseJoker = OkeyTile(id: 2, isFalseJoker: true);

      expect(joker.isJoker(falseJoker), isFalse);
      expect(joker.isFalseJoker(falseJoker), isTrue);
    });

    test('rejects a false joker as indicator', () {
      const falseJoker = OkeyTile(id: 1, isFalseJoker: true);

      expect(
        () => OkeyJoker.fromIndicator(falseJoker),
        throwsArgumentError,
      );
    });
  });
}
