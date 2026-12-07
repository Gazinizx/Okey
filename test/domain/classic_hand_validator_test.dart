import 'package:flutter_test/flutter_test.dart';
import 'package:okey/domain/classic_hand_validator.dart';
import 'package:okey/domain/okey_joker.dart';
import 'package:okey/domain/okey_tile.dart';

void main() {
  final indicator = const OkeyTile(
    id: 500,
    color: TileColor.red,
    number: 5,
  );
  final joker = OkeyJoker.fromIndicator(indicator);

  OkeyTile tile(int id, TileColor color, int number) =>
      OkeyTile(id: id, color: color, number: number);

  group('ClassicHandValidator', () {
    test('accepts a hand partitioned into valid runs and sets', () {
      final hand = [
        tile(1, TileColor.red, 1),
        tile(2, TileColor.red, 2),
        tile(3, TileColor.red, 3),
        tile(4, TileColor.red, 4),
        tile(5, TileColor.blue, 7),
        tile(6, TileColor.yellow, 7),
        tile(7, TileColor.black, 7),
        tile(8, TileColor.blue, 9),
        tile(9, TileColor.blue, 10),
        tile(10, TileColor.blue, 11),
        tile(11, TileColor.blue, 12),
        tile(12, TileColor.blue, 6),
        tile(13, TileColor.yellow, 6),
        const OkeyTile(id: 14, isFalseJoker: true),
      ];

      expect(ClassicHandValidator.canFinish(hand, joker), isTrue);
    });

    test('rejects a hand with an ungroupable tile', () {
      final hand = [
        tile(1, TileColor.red, 1),
        tile(2, TileColor.red, 2),
        tile(3, TileColor.red, 3),
        tile(4, TileColor.red, 4),
        tile(5, TileColor.blue, 7),
        tile(6, TileColor.yellow, 7),
        tile(7, TileColor.black, 7),
        tile(8, TileColor.blue, 9),
        tile(9, TileColor.blue, 10),
        tile(10, TileColor.blue, 11),
        tile(11, TileColor.blue, 13),
        tile(12, TileColor.blue, 6),
        tile(13, TileColor.yellow, 6),
        const OkeyTile(id: 14, isFalseJoker: true),
      ];

      expect(ClassicHandValidator.canFinish(hand, joker), isFalse);
    });

    test('uses the physical joker as a wildcard in a run', () {
      final hand = [
        tile(1, TileColor.red, 1),
        tile(2, TileColor.red, 2),
        tile(3, TileColor.red, 3),
        tile(4, TileColor.red, 4),
        tile(5, TileColor.blue, 7),
        tile(6, TileColor.yellow, 7),
        tile(7, TileColor.black, 7),
        tile(8, TileColor.blue, 9),
        tile(9, TileColor.blue, 10),
        tile(10, TileColor.blue, 11),
        tile(11, TileColor.blue, 12),
        tile(12, TileColor.blue, 6),
        tile(13, TileColor.yellow, 6),
        tile(14, TileColor.red, 6),
      ];

      expect(ClassicHandValidator.canFinish(hand, joker), isTrue);
    });

    test('rejects wrong hand size and duplicate tile ids', () {
      final shortHand = List.generate(
        13,
        (i) => tile(i, TileColor.red, (i % 13) + 1),
      );
      final duplicateIds = [
        ...List.generate(13, (i) => tile(i, TileColor.red, (i % 13) + 1)),
        tile(0, TileColor.blue, 13),
      ];

      expect(ClassicHandValidator.canFinish(shortHand, joker), isFalse);
      expect(ClassicHandValidator.canFinish(duplicateIds, joker), isFalse);
    });

    test('accepts a hand made of seven identical-value pairs', () {
      final hand = [
        tile(1, TileColor.red, 1),
        tile(2, TileColor.red, 1),
        tile(3, TileColor.red, 2),
        tile(4, TileColor.red, 2),
        tile(5, TileColor.red, 3),
        tile(6, TileColor.red, 3),
        tile(7, TileColor.red, 4),
        tile(8, TileColor.red, 4),
        tile(9, TileColor.red, 5),
        tile(10, TileColor.red, 5),
        tile(11, TileColor.red, 7),
        tile(12, TileColor.red, 7),
        tile(13, TileColor.red, 8),
        tile(14, TileColor.red, 8),
      ];

      expect(ClassicHandValidator.canFinish(hand, joker), isTrue);
    });

    test('allows a physical joker to complete a seven-pairs hand', () {
      final hand = [
        tile(1, TileColor.red, 1),
        tile(2, TileColor.red, 1),
        tile(3, TileColor.red, 2),
        tile(4, TileColor.red, 2),
        tile(5, TileColor.red, 3),
        tile(6, TileColor.red, 3),
        tile(7, TileColor.red, 4),
        tile(8, TileColor.red, 4),
        tile(9, TileColor.red, 5),
        tile(10, TileColor.red, 5),
        tile(11, TileColor.red, 7),
        tile(12, TileColor.red, 7),
        tile(13, TileColor.blue, 9),
        tile(14, TileColor.red, 6),
      ];

      expect(ClassicHandValidator.canFinish(hand, joker), isTrue);
    });

    test('rejects a hand that cannot form seven complete pairs', () {
      final hand = [
        tile(1, TileColor.red, 1),
        tile(2, TileColor.red, 1),
        tile(3, TileColor.red, 2),
        tile(4, TileColor.red, 2),
        tile(5, TileColor.red, 3),
        tile(6, TileColor.red, 3),
        tile(7, TileColor.red, 4),
        tile(8, TileColor.red, 4),
        tile(9, TileColor.red, 5),
        tile(10, TileColor.red, 5),
        tile(11, TileColor.red, 7),
        tile(12, TileColor.red, 7),
        tile(13, TileColor.blue, 9),
        tile(14, TileColor.yellow, 8),
      ];

      expect(ClassicHandValidator.canFinish(hand, joker), isFalse);
    });

    test('false joker represents the indicator-derived joker tile', () {
      final hand = [
        tile(1, TileColor.red, 1),
        tile(2, TileColor.red, 2),
        tile(3, TileColor.red, 3),
        tile(4, TileColor.red, 4),
        tile(5, TileColor.blue, 7),
        tile(6, TileColor.yellow, 7),
        tile(7, TileColor.black, 7),
        tile(8, TileColor.blue, 9),
        tile(9, TileColor.blue, 10),
        tile(10, TileColor.blue, 11),
        tile(11, TileColor.blue, 12),
        tile(12, TileColor.blue, 6),
        tile(13, TileColor.yellow, 6),
        const OkeyTile(id: 14, isFalseJoker: true),
      ];

      expect(ClassicHandValidator.canFinish(hand, joker), isTrue);
    });
  });
}
