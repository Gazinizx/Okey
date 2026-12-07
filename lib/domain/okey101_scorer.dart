import 'okey_joker.dart';
import 'okey_tile.dart';

/// Configurable scoring policy because 101 Okey table penalties vary.
class Okey101ScoringRules {
  const Okey101ScoringRules({
    this.winnerPenalty = 101,
    this.unopenedMultiplier = 2,
    this.specialFinishMultiplier = 2,
  })  : assert(winnerPenalty >= 0),
        assert(unopenedMultiplier >= 1),
        assert(specialFinishMultiplier >= 1);

  final int winnerPenalty;
  final int unopenedMultiplier;
  final int specialFinishMultiplier;
}

class Okey101ScoreResult {
  Okey101ScoreResult(Map<int, int> scores)
      : scores = Map.unmodifiable(scores);

  /// Negative is a gain in the round ranking; positive is a penalty.
  final Map<int, int> scores;
}

/// Calculates round penalties from the tiles left in each player's hand.
/// The authoritative server must calculate and persist these scores.
class Okey101Scorer {
  const Okey101Scorer._();

  static Okey101ScoreResult calculate({
    required List<List<OkeyTile>> remainingHands,
    required Set<int> openedSeats,
    required int winnerSeat,
    required OkeyJoker joker,
    Okey101ScoringRules rules = const Okey101ScoringRules(),
    bool specialFinish = false,
  }) {
    if (remainingHands.length != 4) {
      throw ArgumentError.value(
        remainingHands.length,
        'remainingHands',
        'Dört oyuncunun eli verilmelidir.',
      );
    }
    if (winnerSeat < 0 || winnerSeat >= 4) {
      throw RangeError.range(winnerSeat, 0, 3, 'winnerSeat');
    }
    if (openedSeats.any((seat) => seat < 0 || seat >= 4)) {
      throw ArgumentError.value(openedSeats, 'openedSeats');
    }

    final multiplier =
        specialFinish ? rules.specialFinishMultiplier : 1;
    final scores = <int, int>{};
    for (var seat = 0; seat < 4; seat++) {
      if (seat == winnerSeat) {
        scores[seat] = -rules.winnerPenalty * multiplier;
        continue;
      }

      final handValue = remainingHands[seat].fold<int>(
        0,
        (sum, tile) => sum + (tile.isFalseJoker ? joker.number : tile.number!),
      );
      final openingMultiplier =
          openedSeats.contains(seat) ? 1 : rules.unopenedMultiplier;
      scores[seat] = handValue * openingMultiplier * multiplier;
    }
    return Okey101ScoreResult(scores);
  }
}
