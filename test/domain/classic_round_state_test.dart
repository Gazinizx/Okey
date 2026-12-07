import 'package:flutter_test/flutter_test.dart';
import 'package:okey/domain/classic_round_state.dart';
import 'package:okey/domain/game_mode.dart';
import 'package:okey/domain/okey_deal.dart';
import 'package:okey/domain/okey_tile.dart';

void main() {
  OkeyDeal createDeal({int dealerSeat = 0}) {
    final deck = OkeyTile.createSet().toList();
    final indicator = deck.removeAt(0);
    return OkeyDeal.create(
      mode: GameMode.classic,
      dealerSeat: dealerSeat,
      shuffledTiles: [indicator, ...deck],
    );
  }

  ClassicRoundState createState({int dealerSeat = 0}) =>
      ClassicRoundState.fromDeal(createDeal(dealerSeat: dealerSeat));

  group('ClassicRoundState', () {
    test('dealer starts with 15 and must discard first', () {
      final state = createState(dealerSeat: 2);
      expect(state.activeSeat, 2);
      expect(state.phase, ClassicTurnPhase.discard);
      expect(state.hands[2], hasLength(15));
      expect(state.hands[0], hasLength(14));
      expect(() => state.drawFromWall(), throwsStateError);
    });

    test('discard advances turn and next player draws from wall', () {
      final deal = createDeal();
      final afterDiscard = ClassicRoundState.fromDeal(deal).discard(
        deal.hands[0].first,
        joker: deal.joker,
      );
      final afterDraw = afterDiscard.drawFromWall();

      expect(afterDiscard.activeSeat, 1);
      expect(afterDiscard.phase, ClassicTurnPhase.draw);
      expect(afterDraw.hands[1], hasLength(15));
      expect(afterDraw.phase, ClassicTurnPhase.discard);
      expect(afterDraw.drawPile, hasLength(47));
    });

    test('player can take the latest discarded tile', () {
      final deal = createDeal();
      final initial = ClassicRoundState.fromDeal(deal);
      final afterDiscard = initial.discard(deal.hands[0].first, joker: deal.joker);
      final picked = afterDiscard.discardPile.last;
      final next = afterDiscard.drawFromDiscard();

      expect(next.hands[1].last, picked);
      expect(next.discardPile, isEmpty);
      expect(next.phase, ClassicTurnPhase.discard);
    });

    test('rejects drawing before discarding', () {
      expect(() => createState().drawFromWall(), throwsStateError);
    });

    test('rejects discarding before drawing on a normal turn', () {
      final deal = createDeal();
      final next = ClassicRoundState.fromDeal(deal).discard(
        deal.hands[0].first,
        joker: deal.joker,
      );
      expect(
        () => next.discard(next.hands[1].first, joker: deal.joker),
        throwsStateError,
      );
    });

    test('rejects a tile not owned by the active player', () {
      final deal = createDeal();
      const foreign = OkeyTile(id: 999, color: TileColor.red, number: 1);
      expect(
        () => ClassicRoundState.fromDeal(deal).discard(foreign, joker: deal.joker),
        throwsArgumentError,
      );
    });

    test('rejects a forged tile that reuses an owned tile id', () {
      final deal = createDeal();
      final owned = deal.hands[0].first;
      final forged = OkeyTile(
        id: owned.id,
        color: owned.color == TileColor.red ? TileColor.blue : TileColor.red,
        number: owned.number == 1 ? 2 : 1,
      );
      expect(
        () => ClassicRoundState.fromDeal(deal).discard(forged, joker: deal.joker),
        throwsArgumentError,
      );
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
