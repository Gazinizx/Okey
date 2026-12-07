import 'game_mode.dart';
import 'okey_joker.dart';
import 'okey_tile.dart';

/// A deterministic opening deal built from a server-shuffled tile sequence.
///
/// The caller must obtain [shuffledTiles] from a trusted game server. This
/// class deliberately does not shuffle or generate randomness on the client.
class OkeyDeal {
  OkeyDeal._({
    required this.mode,
    required this.dealerSeat,
    required this.indicator,
    required this.joker,
    required List<List<OkeyTile>> hands,
    required List<OkeyTile> drawPile,
  })  : hands = List.unmodifiable(
          hands.map((hand) => List<OkeyTile>.unmodifiable(hand)),
        ),
        drawPile = List.unmodifiable(drawPile);

  factory OkeyDeal.create({
    required GameMode mode,
    required int dealerSeat,
    required List<OkeyTile> shuffledTiles,
  }) {
    if (dealerSeat < 0 || dealerSeat > 3) {
      throw RangeError.range(dealerSeat, 0, 3, 'dealerSeat');
    }

    _validateShuffledSet(shuffledTiles);

    final indicator = shuffledTiles.first;
    final joker = OkeyJoker.fromIndicator(indicator);
    final tilesToDeal = shuffledTiles.skip(1).toList(growable: false);

    final regularHandSize = switch (mode) {
      GameMode.classic => 14,
      GameMode.okey101 => 21,
    };
    final handSizes = List<int>.filled(4, regularHandSize);
    handSizes[dealerSeat] = regularHandSize + 1;
    final hands = List.generate(4, (_) => <OkeyTile>[]);

    var cursor = 0;
    final largestHand = regularHandSize + 1;
    for (var round = 0; round < largestHand; round++) {
      for (var offset = 0; offset < 4; offset++) {
        final seat = (dealerSeat + offset) % 4;
        if (hands[seat].length < handSizes[seat]) {
          hands[seat].add(tilesToDeal[cursor++]);
        }
      }
    }

    return OkeyDeal._(
      mode: mode,
      dealerSeat: dealerSeat,
      indicator: indicator,
      joker: joker,
      hands: hands,
      drawPile: tilesToDeal.skip(cursor).toList(growable: false),
    );
  }

  final GameMode mode;
  final int dealerSeat;
  final OkeyTile indicator;
  final OkeyJoker joker;
  final List<List<OkeyTile>> hands;
  final List<OkeyTile> drawPile;

  int get startingPlayerSeat => dealerSeat;

  static void _validateShuffledSet(List<OkeyTile> tiles) {
    final expected = OkeyTile.createSet().toSet();
    if (tiles.length != expected.length ||
        tiles.toSet().length != tiles.length ||
        !tiles.toSet().containsAll(expected)) {
      throw ArgumentError.value(
        tiles,
        'shuffledTiles',
        'Deste, 106 benzersiz standart Okey taşının tamamını içermelidir.',
      );
    }
  }
}
