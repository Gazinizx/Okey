import 'package:flutter_test/flutter_test.dart';
import 'package:okey/domain/okey101_scorer.dart';
import 'package:okey/domain/okey_joker.dart';
import 'package:okey/domain/okey_tile.dart';

void main() {
  final joker = OkeyJoker.fromIndicator(
    const OkeyTile(id: 900, color: TileColor.red, number: 5),
  );

  OkeyTile tile(int id, TileColor color, int number) =>
      OkeyTile(id: id, color: color, number: number);

  group('Okey101Scorer', () {
    test('scores opened and unopened players with configurable multiplier', () {
      final result = Okey101Scorer.calculate(
        remainingHands: [
          [tile(1, TileColor.blue, 4)],
          [tile(2, TileColor.red, 8), tile(3, TileColor.red, 9)],
          [tile(4, TileColor.black, 10)],
          [tile(5, TileColor.yellow, 2)],
        ],
        openedSeats: {0, 2},
        winnerSeat: 0,
        joker: joker,
      );

      expect(result.scores, {0: -101, 1: 34, 2: 10, 3: 4});
    });

    test('applies configurable special-finish multiplier to all scores', () {
      final result = Okey101Scorer.calculate(
        remainingHands: [
          [],
          [tile(1, TileColor.blue, 7)],
          [tile(2, TileColor.red, 3)],
          [tile(3, TileColor.black, 1)],
        ],
        openedSeats: {1, 2, 3},
        winnerSeat: 0,
        joker: joker,
        specialFinish: true,
        rules: const Okey101ScoringRules(
          winnerPenalty: 101,
          specialFinishMultiplier: 2,
        ),
      );

      expect(result.scores, {0: -202, 1: 14, 2: 6, 3: 2});
    });

    test('counts false joker as the indicator-derived joker value', () {
      final result = Okey101Scorer.calculate(
        remainingHands: [
          [],
          [const OkeyTile(id: 1, isFalseJoker: true)],
          [],
          [],
        ],
        openedSeats: {1},
        winnerSeat: 0,
        joker: joker,
      );

      expect(result.scores[1], 6);
    });

    test('rejects anything other than four hands and invalid winner seats', () {
      expect(
        () => Okey101Scorer.calculate(
          remainingHands: const [[], [], []],
          openedSeats: const {},
          winnerSeat: 0,
          joker: joker,
        ),
        throwsArgumentError,
      );
      expect(
        () => Okey101Scorer.calculate(
          remainingHands: const [[], [], [], []],
          openedSeats: const {},
          winnerSeat: 4,
          joker: joker,
        ),
        throwsRangeError,
      );
    });
  });
}
