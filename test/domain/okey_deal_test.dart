import 'package:flutter_test/flutter_test.dart';
import 'package:okey/domain/game_mode.dart';
import 'package:okey/domain/okey_deal.dart';
import 'package:okey/domain/okey_tile.dart';

void main() {
  List<OkeyTile> deckWithIndicatorFirst({
    TileColor color = TileColor.red,
    int number = 1,
  }) {
    final tiles = OkeyTile.createSet().toList();
    final indicatorIndex = tiles.indexWhere(
      (tile) => tile.color == color && tile.number == number,
    );
    final indicator = tiles.removeAt(indicatorIndex);
    return [indicator, ...tiles];
  }

  group('OkeyDeal.create', () {
    test('deals Classic Okey 15 to dealer and 14 to others', () {
      final deal = OkeyDeal.create(
        mode: GameMode.classic,
        dealerSeat: 2,
        shuffledTiles: deckWithIndicatorFirst(),
      );

      expect(deal.hands.map((hand) => hand.length).toList(), [14, 14, 15, 14]);
      expect(deal.startingPlayerSeat, 2);
      expect(deal.drawPile, hasLength(48));
    });

    test('deals 101 Okey 22 to dealer and 21 to others', () {
      final deal = OkeyDeal.create(
        mode: GameMode.okey101,
        dealerSeat: 1,
        shuffledTiles: deckWithIndicatorFirst(),
      );

      expect(deal.hands.map((hand) => hand.length).toList(), [21, 22, 21, 21]);
      expect(deal.startingPlayerSeat, 1);
      expect(deal.drawPile, hasLength(20));
    });

    test('preserves every tile exactly once across indicator, hands and pile', () {
      final deal = OkeyDeal.create(
        mode: GameMode.classic,
        dealerSeat: 0,
        shuffledTiles: deckWithIndicatorFirst(
          color: TileColor.blue,
          number: 13,
        ),
      );
      final allDealtTiles = [
        deal.indicator,
        ...deal.hands.expand((hand) => hand),
        ...deal.drawPile,
      ];

      expect(allDealtTiles, hasLength(106));
      expect(allDealtTiles.toSet(), hasLength(106));
      expect(allDealtTiles.toSet(), OkeyTile.createSet().toSet());
      expect(deal.joker.color, TileColor.blue);
      expect(deal.joker.number, 1);
    });

    test('rejects a false joker as the indicator tile', () {
      final deck = OkeyTile.createSet().toList();
      final falseJokerIndex = deck.indexWhere((tile) => tile.isFalseJoker);
      final falseJoker = deck.removeAt(falseJokerIndex);
      deck.insert(0, falseJoker);

      expect(
        () => OkeyDeal.create(
          mode: GameMode.classic,
          dealerSeat: 0,
          shuffledTiles: deck,
        ),
        throwsArgumentError,
      );
    });

    test('rejects a deck with a missing tile', () {
      final incomplete = OkeyTile.createSet().toList()..removeLast();

      expect(
        () => OkeyDeal.create(
          mode: GameMode.classic,
          dealerSeat: 0,
          shuffledTiles: incomplete,
        ),
        throwsArgumentError,
      );
    });

    test('rejects a deck containing a duplicate tile', () {
      final duplicate = OkeyTile.createSet().toList();
      duplicate[1] = duplicate[0];

      expect(
        () => OkeyDeal.create(
          mode: GameMode.classic,
          dealerSeat: 0,
          shuffledTiles: duplicate,
        ),
        throwsArgumentError,
      );
    });

    test('rejects an invalid dealer seat', () {
      expect(
        () => OkeyDeal.create(
          mode: GameMode.classic,
          dealerSeat: 4,
          shuffledTiles: deckWithIndicatorFirst(),
        ),
        throwsRangeError,
      );
    });

    test('returns immutable hands and draw pile', () {
      final deal = OkeyDeal.create(
        mode: GameMode.classic,
        dealerSeat: 0,
        shuffledTiles: deckWithIndicatorFirst(),
      );

      expect(
        () => deal.hands[0].add(const OkeyTile(id: 500, color: TileColor.red, number: 1)),
        throwsUnsupportedError,
      );
      expect(
        () => deal.drawPile.add(const OkeyTile(id: 501, color: TileColor.blue, number: 1)),
        throwsUnsupportedError,
      );
    });
  });
}
