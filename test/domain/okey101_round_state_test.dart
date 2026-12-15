import 'package:flutter_test/flutter_test.dart';
import 'package:okey/domain/game_mode.dart';
import 'package:okey/domain/okey101_opening_validator.dart';
import 'package:okey/domain/okey101_round_state.dart';
import 'package:okey/domain/okey_deal.dart';
import 'package:okey/domain/okey_joker.dart';
import 'package:okey/domain/okey_tile.dart';

void main() {
  OkeyDeal dealForSeatOne(List<int> requiredIds) {
    final all = OkeyTile.createSet();
    final indicator = all.first;
    final selected = requiredIds.map((id) => all.firstWhere((tile) => tile.id == id)).toList();
    final selectedIds = selected.map((tile) => tile.id).toSet();
    final remaining = all.skip(1).where((tile) => !selectedIds.contains(tile.id)).iterator;
    final seatOneSequence = List<OkeyTile?>.filled(105, null);
    for (var i = 0; i < selected.length; i++) {
      seatOneSequence[1 + (i * 4)] = selected[i];
    }
    for (var i = 0; i < seatOneSequence.length; i++) {
      if (seatOneSequence[i] == null) {
        if (!remaining.moveNext()) throw StateError('Test deck exhausted');
        seatOneSequence[i] = remaining.current;
      }
    }
    return OkeyDeal.create(
      mode: GameMode.okey101,
      dealerSeat: 0,
      shuffledTiles: [indicator, ...seatOneSequence.cast<OkeyTile>()],
    );
  }

  List<Okey101Meld> openingMelds() => [
        Okey101Meld(tiles: [
          const OkeyTile(id: 70, color: TileColor.blue, number: 10),
          const OkeyTile(id: 72, color: TileColor.blue, number: 11),
          const OkeyTile(id: 74, color: TileColor.blue, number: 12),
        ]),
        Okey101Meld(tiles: [
          const OkeyTile(id: 18, color: TileColor.red, number: 10),
          const OkeyTile(id: 44, color: TileColor.yellow, number: 10),
          const OkeyTile(id: 96, color: TileColor.black, number: 10),
        ]),
        Okey101Meld(tiles: [
          const OkeyTile(id: 20, color: TileColor.red, number: 11),
          const OkeyTile(id: 22, color: TileColor.red, number: 12),
          const OkeyTile(id: 24, color: TileColor.red, number: 13),
        ]),
        Okey101Meld(tiles: [
          const OkeyTile(id: 46, color: TileColor.yellow, number: 11),
          const OkeyTile(id: 48, color: TileColor.yellow, number: 12),
          const OkeyTile(id: 50, color: TileColor.yellow, number: 13),
        ]),
      ];

  List<Okey101Meld> winningMelds() => [
        Okey101Meld(tiles: [
          const OkeyTile(id: 12, color: TileColor.red, number: 7),
          const OkeyTile(id: 14, color: TileColor.red, number: 8),
          const OkeyTile(id: 16, color: TileColor.red, number: 9),
        ]),
        Okey101Meld(tiles: [
          const OkeyTile(id: 38, color: TileColor.yellow, number: 7),
          const OkeyTile(id: 40, color: TileColor.yellow, number: 8),
          const OkeyTile(id: 42, color: TileColor.yellow, number: 9),
        ]),
        Okey101Meld(tiles: [
          const OkeyTile(id: 64, color: TileColor.blue, number: 7),
          const OkeyTile(id: 66, color: TileColor.blue, number: 8),
          const OkeyTile(id: 68, color: TileColor.blue, number: 9),
        ]),
        Okey101Meld(tiles: [
          const OkeyTile(id: 90, color: TileColor.black, number: 7),
          const OkeyTile(id: 92, color: TileColor.black, number: 8),
          const OkeyTile(id: 94, color: TileColor.black, number: 9),
        ]),
        Okey101Meld(tiles: [
          const OkeyTile(id: 18, color: TileColor.red, number: 10),
          const OkeyTile(id: 44, color: TileColor.yellow, number: 10),
          const OkeyTile(id: 70, color: TileColor.blue, number: 10),
        ]),
        Okey101Meld(tiles: [
          const OkeyTile(id: 20, color: TileColor.red, number: 11),
          const OkeyTile(id: 46, color: TileColor.yellow, number: 11),
          const OkeyTile(id: 98, color: TileColor.black, number: 11),
        ]),
        Okey101Meld(tiles: [
          const OkeyTile(id: 22, color: TileColor.red, number: 12),
          const OkeyTile(id: 74, color: TileColor.blue, number: 12),
          const OkeyTile(id: 100, color: TileColor.black, number: 12),
        ]),
      ];

  group('Okey101RoundState', () {
    test('dealer starts with 22 and must discard first', () {
      final d = dealForSeatOne(const []);
      final state = Okey101RoundState.fromDeal(deal: d, joker: d.joker);

      expect(state.hands[0], hasLength(22));
      expect(state.hands[1], hasLength(21));
      expect(state.phase, Okey101TurnPhase.discard);
      expect(() => state.drawFromWall(), throwsStateError);
    });

    test('discard passes turn and next player draws', () {
      final d = dealForSeatOne(const []);
      final state = Okey101RoundState.fromDeal(deal: d, joker: d.joker);
      final afterDiscard = state.discard(state.hands[0].first);
      final afterDraw = afterDiscard.drawFromWall();

      expect(afterDiscard.activeSeat, 1);
      expect(afterDiscard.phase, Okey101TurnPhase.draw);
      expect(afterDraw.hands[1], hasLength(22));
      expect(afterDraw.phase, Okey101TurnPhase.action);
      expect(afterDraw.drawPile, hasLength(19));
    });

    test('discard is routed to the right-hand seat and only that lane can be drawn', () {
      final d = dealForSeatOne(const []);
      final state = Okey101RoundState.fromDeal(deal: d, joker: d.joker);
      final discarded = state.hands[0].first;
      final afterDiscard = state.discard(discarded);

      expect(afterDiscard.activeSeat, 1);
      expect(afterDiscard.discardLanes[1], [discarded]);
      expect(afterDiscard.discardLanes[0], isEmpty);
      expect(afterDiscard.discardLanes[2], isEmpty);
      expect(afterDiscard.discardLanes[3], isEmpty);
      expect(afterDiscard.availableDiscards, [discarded]);

      final afterTake = afterDiscard.drawFromDiscard();
      expect(afterTake.hands[1], contains(discarded));
      expect(afterTake.discardLanes[1], isEmpty);
    });

    test('first opening requires 101 and removes meld tiles from hand', () {
      final d = dealForSeatOne(const [
        70, 72, 74, 18, 44, 96, 20, 22, 24, 46, 48, 50,
      ]);
      final playerTurn = Okey101RoundState.fromDeal(deal: d, joker: d.joker)
          .discard(d.hands[0].first)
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

    test('an opened player can extend a valid table run', () {
      final d = dealForSeatOne(const [
        70, 72, 74, 76, 18, 44, 96, 20, 22, 24, 46, 48, 50,
      ]);
      final playerTurn = Okey101RoundState.fromDeal(deal: d, joker: d.joker)
          .discard(d.hands[0].first)
          .drawFromWall();
      final opened = playerTurn.layMelds(
        melds: openingMelds(),
        joker: d.joker,
      );
      final extended = opened.extendMeld(
        meldIndex: 0,
        tiles: const [
          OkeyTile(id: 76, color: TileColor.blue, number: 13),
        ],
        joker: d.joker,
      );

      expect(extended.tableMelds[0].tiles, hasLength(4));
      expect(extended.hands[1], hasLength(9));
    });

    test('rejects an extension that breaks the table meld', () {
      final d = dealForSeatOne(const [
        70, 72, 74, 26, 18, 44, 96, 20, 22, 24, 46, 48, 50,
      ]);
      final playerTurn = Okey101RoundState.fromDeal(deal: d, joker: d.joker)
          .discard(d.hands[0].first)
          .drawFromWall();
      final opened = playerTurn.layMelds(
        melds: openingMelds(),
        joker: d.joker,
      );

      expect(
        () => opened.extendMeld(
          meldIndex: 0,
          tiles: const [
            OkeyTile(id: 26, color: TileColor.yellow, number: 1),
          ],
          joker: d.joker,
        ),
        throwsArgumentError,
      );
    });

    test('rejects opening below 101', () {
      final d = dealForSeatOne(const [70, 72, 74]);
      final playerTurn = Okey101RoundState.fromDeal(deal: d, joker: d.joker)
          .discard(d.hands[0].first)
          .drawFromWall();

      expect(
        () => playerTurn.layMelds(
          melds: [
            Okey101Meld(tiles: [
              const OkeyTile(id: 70, color: TileColor.blue, number: 10),
              const OkeyTile(id: 72, color: TileColor.blue, number: 11),
              const OkeyTile(id: 74, color: TileColor.blue, number: 12),
            ]),
          ],
          joker: d.joker,
        ),
        throwsArgumentError,
      );
    });

    test('rejects laying a tile not owned by the active player', () {
      final d = dealForSeatOne(const []);
      final playerTurn = Okey101RoundState.fromDeal(deal: d, joker: d.joker)
          .discard(d.hands[0].first)
          .drawFromWall();

      expect(
        () => playerTurn.layMelds(
          melds: [
            Okey101Meld(tiles: [
              const OkeyTile(id: 1000, color: TileColor.blue, number: 10),
              const OkeyTile(id: 1001, color: TileColor.blue, number: 11),
              const OkeyTile(id: 1002, color: TileColor.blue, number: 12),
            ]),
          ],
          joker: d.joker,
        ),
        throwsArgumentError,
      );
    });

    test('rejects a mismatched joker from another deal', () {
      final d = dealForSeatOne(const []);
      final other = OkeyJoker.fromIndicator(
        const OkeyTile(id: 999, color: TileColor.yellow, number: 1),
      );

      expect(
        () => Okey101RoundState.fromDeal(deal: d, joker: other),
        throwsArgumentError,
      );
    });

    test('wins when the final remaining tile is discarded', () {
      const ids = [
        12, 14, 16, 38, 40, 42, 64, 66, 68, 90, 92, 94,
        18, 44, 70, 20, 46, 98, 22, 74, 100,
      ];
      final d = dealForSeatOne(ids);
      final playerTurn = Okey101RoundState.fromDeal(deal: d, joker: d.joker)
          .discard(d.hands[0].first)
          .drawFromWall();
      final finalMelds = winningMelds();
      expect(
        playerTurn.hands[1],
        containsAll(finalMelds.expand((meld) => meld.tiles)),
      );
      final afterOpening = playerTurn.layMelds(
        melds: finalMelds,
        joker: d.joker,
      );
      expect(afterOpening.hands[1], hasLength(1));

      final finished = afterOpening.discard(afterOpening.hands[1].single);

      expect(finished.phase, Okey101TurnPhase.finished);
      expect(finished.winnerSeat, 1);
      expect(finished.scoreResult, isNotNull);
      expect(finished.scoreResult!.scores[1], -101);
      expect(finished.scoreResult!.scores.keys, containsAll([0, 1, 2, 3]));
      expect(finished.scoreResult!.scores[0], greaterThan(0));
      expect(finished.scoreResult!.scores[2], greaterThan(0));
      expect(finished.scoreResult!.scores[3], greaterThan(0));
    });

    test('state collections are immutable', () {
      final d = dealForSeatOne(const []);
      final state = Okey101RoundState.fromDeal(deal: d, joker: d.joker);

      expect(
        () => state.hands[0].add(const OkeyTile(
          id: 999,
          color: TileColor.red,
          number: 1,
        )),
        throwsUnsupportedError,
      );
      expect(() => state.openedSeats.add(2), throwsUnsupportedError);
    });
  });
}
