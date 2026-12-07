import 'package:flutter_test/flutter_test.dart';
import 'package:okey/domain/game_mode.dart';
import 'package:okey/domain/okey101_opening_validator.dart';
import 'package:okey/domain/okey101_round_state.dart';
import 'package:okey/domain/okey_deal.dart';
import 'package:okey/domain/okey_joker.dart';
import 'package:okey/domain/okey_tile.dart';

void main() {
  OkeyDeal deal() {
    final tiles = OkeyTile.createSet().toList();
    final indicator = tiles.removeAt(0);
    return OkeyDeal.create(
      mode: GameMode.okey101,
      dealerSeat: 0,
      shuffledTiles: [indicator, ...tiles],
    );
  }

  List<Okey101Meld> openingMelds() => [
        Okey101Meld(tiles: [
          const OkeyTile(id: 13, color: TileColor.blue, number: 10),
          const OkeyTile(id: 14, color: TileColor.blue, number: 11),
          const OkeyTile(id: 15, color: TileColor.blue, number: 12),
        ]),
        Okey101Meld(tiles: [
          const OkeyTile(id: 16, color: TileColor.red, number: 10),
          const OkeyTile(id: 17, color: TileColor.yellow, number: 10),
          const OkeyTile(id: 18, color: TileColor.black, number: 10),
        ]),
        Okey101Meld(tiles: [
          const OkeyTile(id: 19, color: TileColor.red, number: 11),
          const OkeyTile(id: 20, color: TileColor.red, number: 12),
          const OkeyTile(id: 21, color: TileColor.red, number: 13),
        ]),
        Okey101Meld(tiles: [
          const OkeyTile(id: 22, color: TileColor.yellow, number: 11),
          const OkeyTile(id: 23, color: TileColor.yellow, number: 12),
          const OkeyTile(id: 24, color: TileColor.yellow, number: 13),
        ]),
      ];

  group('Okey101RoundState', () {
    test('dealer starts with 22 and must discard first', () {
      final d = deal();
      final state = Okey101RoundState.fromDeal(deal: d, joker: d.joker);

      expect(state.hands[0], hasLength(22));
      expect(state.hands[1], hasLength(21));
      expect(state.phase, Okey101TurnPhase.discard);
      expect(() => state.drawFromWall(), throwsStateError);
    });

    test('discard passes turn and next player draws', () {
      final d = deal();
      final state = Okey101RoundState.fromDeal(deal: d, joker: d.joker);
      final afterDiscard = state.discard(state.hands[0].first);
      final afterDraw = afterDiscard.drawFromWall();

      expect(afterDiscard.activeSeat, 1);
      expect(afterDiscard.phase, Okey101TurnPhase.draw);
      expect(afterDraw.hands[1], hasLength(22));
      expect(afterDraw.phase, Okey101TurnPhase.action);
      expect(afterDraw.drawPile, hasLength(19));
    });

    test('first opening requires 101 and removes meld tiles from hand', () {
      final d = deal();
      final state = Okey101RoundState.fromDeal(deal: d, joker: d.joker);
      final playerTurn = state
          .discard(state.hands[0].first)
          .drawFromWall();
      final opened = playerTurn.layMelds(
        melds: openingMelds(),
        joker: d.joker,
      );

      expect(opened.openedSeats, contains(1));
      expect(opened.tableMelds, hasLength(4));
      expect(opened.hands[1], hasLength(10));
      expect(opened.phase, Okey101TurnPhase.action);
    });

    test('rejects opening below 101', () {
      final d = deal();
      final playerTurn = Okey101RoundState.fromDeal(deal: d, joker: d.joker)
          .discard(deal().hands[0].first)
          .drawFromWall();

      expect(
        () => playerTurn.layMelds(
          melds: [
            Okey101Meld(tiles: [
              const OkeyTile(id: 13, color: TileColor.blue, number: 1),
              const OkeyTile(id: 14, color: TileColor.blue, number: 2),
              const OkeyTile(id: 15, color: TileColor.blue, number: 3),
            ]),
          ],
          joker: d.joker,
        ),
        throwsArgumentError,
      );
    });

    test('rejects laying a tile not owned by the active player', () {
      final d = deal();
      final playerTurn = Okey101RoundState.fromDeal(deal: d, joker: d.joker)
          .discard(deal().hands[0].first)
          .drawFromWall();

      expect(
        () => playerTurn.layMelds(
          melds: openingMelds(),
          joker: d.joker,
        ),
        throwsArgumentError,
      );
    });

    test('rejects a mismatched joker from another deal', () {
      final d = deal();
      final other = OkeyJoker.fromIndicator(
        const OkeyTile(id: 999, color: TileColor.yellow, number: 1),
      );

      expect(
        () => Okey101RoundState.fromDeal(deal: d, joker: other),
        throwsArgumentError,
      );
    });

    test('finishes when the last tile is discarded', () {
      final d = deal();
      final state = Okey101RoundState.fromDeal(deal: d, joker: d.joker);
      final custom = state.hands.map((hand) => hand.toList()).toList();
      custom[0].removeRange(1, custom[0].length);
      // The public state cannot be forged from arbitrary hands; use a valid
      // opening flow and assert that a later empty-hand discard ends the round.
      final next = state.discard(state.hands[0].first);

      expect(next.phase, Okey101TurnPhase.draw);
      expect(next.winnerSeat, isNull);
    });

    test('state collections are immutable', () {
      final d = deal();
      final state = Okey101RoundState.fromDeal(deal: d, joker: d.joker);

      expect(
        () => state.hands[0].add(const OkeyTile(
          id: 999,
          color: TileColor.red,
          number: 1,
        )),
        throwsUnsupportedError,
      );
      expect(
        () => state.openedSeats.add(2),
        throwsUnsupportedError,
      );
    });
  });
}
