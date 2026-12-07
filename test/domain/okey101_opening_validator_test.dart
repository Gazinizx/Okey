import 'package:flutter_test/flutter_test.dart';
import 'package:okey/domain/okey101_opening_validator.dart';
import 'package:okey/domain/okey_joker.dart';
import 'package:okey/domain/okey_tile.dart';

void main() {
  final joker = OkeyJoker.fromIndicator(
    const OkeyTile(id: 900, color: TileColor.red, number: 5),
  );

  OkeyTile tile(int id, TileColor color, int number) =>
      OkeyTile(id: id, color: color, number: number);

  group('Okey101OpeningValidator', () {
    test('accepts a 101+ opening made of valid runs and sets', () {
      final result = Okey101OpeningValidator.evaluate(
        joker: joker,
        melds: [
          Okey101Meld(tiles: [
            tile(1, TileColor.blue, 10),
            tile(2, TileColor.blue, 11),
            tile(3, TileColor.blue, 12),
          ]),
          Okey101Meld(tiles: [
            tile(4, TileColor.red, 10),
            tile(5, TileColor.yellow, 10),
            tile(6, TileColor.black, 10),
          ]),
          Okey101Meld(tiles: [
            tile(7, TileColor.red, 11),
            tile(8, TileColor.red, 12),
            tile(9, TileColor.red, 13),
          ]),
          Okey101Meld(tiles: [
            tile(10, TileColor.yellow, 11),
            tile(11, TileColor.yellow, 12),
            tile(12, TileColor.yellow, 13),
          ]),
        ],
      );

      expect(result.isValid, isTrue);
      expect(result.total, 138);
    });

    test('rejects a valid meld total below 101', () {
      final result = Okey101OpeningValidator.evaluate(
        joker: joker,
        melds: [
          Okey101Meld(tiles: [
            tile(1, TileColor.blue, 1),
            tile(2, TileColor.blue, 2),
            tile(3, TileColor.blue, 3),
          ]),
        ],
      );

      expect(result.isValid, isFalse);
      expect(result.total, 6);
    });

    test('rejects non-consecutive runs and repeated colors in sets', () {
      final badRun = Okey101OpeningValidator.evaluate(
        joker: joker,
        melds: [
          Okey101Meld(tiles: [
            tile(1, TileColor.blue, 1),
            tile(2, TileColor.blue, 2),
            tile(3, TileColor.blue, 4),
          ]),
        ],
      );
      final badSet = Okey101OpeningValidator.evaluate(
        joker: joker,
        melds: [
          Okey101Meld(tiles: [
            tile(4, TileColor.blue, 8),
            tile(5, TileColor.blue, 8),
            tile(6, TileColor.red, 8),
          ]),
        ],
      );

      expect(badRun.isValid, isFalse);
      expect(badSet.isValid, isFalse);
    });

    test('requires a physical joker to have a valid declared face', () {
      final physicalJoker = tile(1, TileColor.red, 6);
      final missingAssignment = Okey101OpeningValidator.evaluate(
        joker: joker,
        melds: [
          Okey101Meld(tiles: [
            tile(2, TileColor.blue, 10),
            tile(3, TileColor.blue, 11),
            physicalJoker,
          ]),
        ],
      );
      final assigned = Okey101OpeningValidator.evaluate(
        joker: joker,
        melds: [
          Okey101Meld(
            tiles: [
              tile(2, TileColor.blue, 10),
              tile(3, TileColor.blue, 11),
              physicalJoker,
            ],
            jokerAssignments: {
              physicalJoker.id: const Okey101Face(
                color: TileColor.blue,
                number: 12,
              ),
            },
          ),
        ],
      );

      expect(missingAssignment.isValid, isFalse);
      expect(assigned.isValid, isFalse); // 33 points is below the opening limit.
      expect(assigned.total, 33);
    });

    test('false joker scores as the indicator-derived joker face', () {
      final result = Okey101OpeningValidator.evaluate(
        joker: joker,
        threshold: 30,
        melds: [
          Okey101Meld(tiles: [
            tile(1, TileColor.blue, 10),
            tile(2, TileColor.blue, 11),
            const OkeyTile(id: 3, isFalseJoker: true),
          ]),
        ],
      );

      expect(result.isValid, isTrue);
      expect(result.total, 27);
    });

    test('rejects duplicate physical tiles across melds', () {
      final shared = tile(1, TileColor.blue, 1);
      final result = Okey101OpeningValidator.evaluate(
        joker: joker,
        melds: [
          Okey101Meld(tiles: [
            shared,
            tile(2, TileColor.blue, 2),
            tile(3, TileColor.blue, 3),
          ]),
          Okey101Meld(tiles: [
            shared,
            tile(4, TileColor.red, 1),
            tile(5, TileColor.yellow, 1),
          ]),
        ],
      );

      expect(result.isValid, isFalse);
    });
  });
}
