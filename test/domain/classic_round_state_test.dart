import 'package:flutter_test/flutter_test.dart';
import 'package:okey/domain/classic_round_state.dart';
import 'package:okey/domain/game_mode.dart';
import 'package:okey/domain/okey_deal.dart';
import 'package:okey/domain/okey_tile.dart';

void main() {
  OkeyDeal createDeal({int dealerSeat = 0}) {
    final deck = OkeyTile.createSet().toList();
    final indicator = deck.removeAt(0);
    return ClassicRoundState.fromDeal(
      OkeyDeal.create(
        mode: GameMode.classic,
        dealerSeat: dealerSeat,
        shuffledTiles: [indicator, ...deck],
      ),
    );
  }

  ClassicRoundState createState({int dealerSeat = 0}) =>\n      ClassicRoundState.fromDeal(createDeal(dealerSeat: dealerSeat));\n\n  group('ClassicRoundState', () {
    test('dealer starts by discarding from 15 tiles', () {
      final state = createState(dealerSeat: 2);

      expect(state.activeSeat, 2);
      expect(state.phase, ClassicTurnPhase.discard);
      expect(state.hands[2], hasLength(15));
      expect(state.hands[0], hasLength(14));
    });

    test('discard advances turn to next player who must draw', () {
      final state = createState();
      final next = state.discard(state.hands[0].first, joker: createDeal().joker);

      expect(next.activeSeat, 1);
      expect(next.phase, ClassicTurnPhase.draw);
      expect(next.hands[0], hasLength(14));
      expect(next.discardPile, hasLength(1));
    });

    test('player can draw from wall then must discard', () {
      final state = createState().discard(createState().hands[0].first, joker: createDeal().joker);
      final next = state.drawFromWall();

      expect(next.activeSeat, 1);
      expect(next.phase, ClassicTurnPhase.discard);
      expect(next.hands[1], hasLength(15));
      expect(next.drawPile, hasLength(47));
    });

    test('player can take the latest discarded tile', () {
      final initial = createState();
      final afterDiscard = initial.discard(initial.hands[0].first, joker: createDeal().joker);
      final picked = afterDiscard.discardPile.last;
      final next = afterDiscard.drawFromDiscard();

      expect(next.hands[1].last, picked);
      expect(next.discardPile, isEmpty);
      expect(next.phase, ClassicTurnPhase.discard);
    });

    test('rejects drawing before discarding', () {
      final state = createState();

      expect(() => state.drawFromWall(), throwsStateError);
    });

    test('rejects discarding before drawing on a normal turn', () {
      final state = createState().discard(createState().hands[0].first, joker: createDeal().joker);

      expect(
        () => state.discard(state.hands[1].first, joker: createDeal().joker),
        throwsStateError,
      );
    });

    test('rejects taking a tile not in the active hand', () {
      final state = createState();
      const foreignTile = OkeyTile(id: 999, color: TileColor.red, number: 1);

      expect(() => state.discard(foreignTile, joker: createDeal().joker), throwsArgumentError);
    });

    test('rejects a forged tile that reuses an owned tile id', () {
      final state = createState();
      final owned = state.hands[0].first;
      final forged = OkeyTile(
        id: owned.id,
        color: owned.color == TileColor.red ? TileColor.blue : TileColor.red,
        number: owned.number == 1 ? 2 : 1,
      );

      expect(() => state.discard(forged, joker: createDeal().joker), throwsArgumentError);
    });

    test('rejects a 101 deal', () {
      final deck = OkeyTile.createSet().toList();
      final indicator = deck.removeAt(0);
      final deal = OkeyDeal.create(
        mode: GameMode.okey101,
        dealerSeat: 0,
        shuffledTiles: [indicator, ...deck],
      );

      expect(() => ClassicRoundState.fromDeal(deal), throwsArgumentError);
    });

    test('state snapshots are immutable', () {
      final state = createState();

      expect(
        () => state.hands[0].add(const OkeyTile(id: 999, color: TileColor.red, number: 1)),
        throwsUnsupportedError,
      );
      expect(
        () => state.drawPile.add(const OkeyTile(id: 998, color: TileColor.blue, number: 1)),
        throwsUnsupportedError,
      );
    });
  });
}
