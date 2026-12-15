import 'game_mode.dart';
import 'okey101_opening_validator.dart';
import 'okey_deal.dart';
import 'okey_joker.dart';
import 'okey_tile.dart';
import 'okey101_scorer.dart';

enum Okey101TurnPhase { discard, draw, action, finished }

/// Immutable 101 Okey turn state. All transitions must still be revalidated
/// and committed by the authoritative online game server.
class Okey101RoundState {
  Okey101RoundState._({
    required this.activeSeat,
    required this.phase,
    required List<List<OkeyTile>> hands,
    required List<OkeyTile> drawPile,
    required List<List<OkeyTile>> discardLanes,
    required Set<int> openedSeats,
    required List<Okey101Meld> tableMelds,
    required this.winnerSeat,
    required this.joker,
    required this.scoringRules,
    required this.specialFinish,
    this.scoreResult,
  })  : hands = List.unmodifiable(
          hands.map((hand) => List<OkeyTile>.unmodifiable(hand)),
        ),
        drawPile = List.unmodifiable(drawPile),
        discardLanes = List.unmodifiable(discardLanes.map((lane) => List<OkeyTile>.unmodifiable(lane))),
        openedSeats = Set.unmodifiable(openedSeats),
        tableMelds = List.unmodifiable(tableMelds);

  factory Okey101RoundState.fromDeal({
    required OkeyDeal deal,
    required OkeyJoker joker,
    Okey101ScoringRules scoringRules = const Okey101ScoringRules(),
    bool specialFinish = false,
  }) {
    if (deal.mode != GameMode.okey101) {
      throw ArgumentError.value(deal.mode, 'deal', '101 Okey dağıtımı gerekli.');
    }
    if (deal.joker.color != joker.color ||
        deal.joker.number != joker.number ||
        deal.indicator != joker.indicator) {
      throw ArgumentError('Dağıtımın joker bilgisiyle eşleşmeyen joker verildi.');
    }

    return Okey101RoundState._(
      activeSeat: deal.startingPlayerSeat,
      phase: Okey101TurnPhase.discard,
      hands: deal.hands,
      drawPile: deal.drawPile,
      discardLanes: List.generate(4, (_) => const <OkeyTile>[]),
      openedSeats: const {},
      tableMelds: const [],
      winnerSeat: null,
      joker: joker,
      scoringRules: scoringRules,
      specialFinish: specialFinish,
    );
  }

  final int activeSeat;
  final Okey101TurnPhase phase;
  final List<List<OkeyTile>> hands;
  final List<OkeyTile> drawPile;
  final List<List<OkeyTile>> discardLanes;
  List<OkeyTile> get discardPile => List.unmodifiable(discardLanes.expand((lane) => lane));
  List<OkeyTile> get availableDiscards => discardLanes[activeSeat];
  final Set<int> openedSeats;
  final List<Okey101Meld> tableMelds;
  final int? winnerSeat;
  final OkeyJoker joker;
  final Okey101ScoringRules scoringRules;
  final bool specialFinish;
  final Okey101ScoreResult? scoreResult;

  Okey101RoundState drawFromWall() {
    _requirePhase(Okey101TurnPhase.draw);
    if (drawPile.isEmpty) throw StateError('Çekilecek taş kalmadı.');
    final nextHands = _copyHands();
    nextHands[activeSeat].add(drawPile.first);
    return _next(
      phase: Okey101TurnPhase.action,
      hands: nextHands,
      drawPile: drawPile.skip(1).toList(growable: false),
    );
  }

  Okey101RoundState drawFromDiscard() {
    _requirePhase(Okey101TurnPhase.draw);
    if (discardLanes[activeSeat].isEmpty) throw StateError('Sağındaki oyuncudan henüz taş gelmedi.');
    final nextHands = _copyHands();
    final lane = discardLanes.map((items) => items.toList()).toList();
    nextHands[activeSeat].add(lane[activeSeat].removeLast());
    return _next(
      phase: Okey101TurnPhase.action,
      hands: nextHands,
      discardLanes: lane,
    );
  }

  /// Places one or more complete melds from the active player's hand.
  /// The first opening must reach [openingThreshold] (normally 101).
  Okey101RoundState layMelds({
    required List<Okey101Meld> melds,
    required OkeyJoker joker,
    int openingThreshold = 101,
  }) {
    _requirePhase(Okey101TurnPhase.action);
    if (melds.isEmpty) throw ArgumentError('En az bir per bildirilmelidir.');

    final alreadyOpened = openedSeats.contains(activeSeat);
    final validation = Okey101OpeningValidator.evaluate(
      melds: melds,
      joker: joker,
      threshold: alreadyOpened ? 1 : openingThreshold,
    );
    if (!validation.isValid) {
      throw ArgumentError('Perler geçersiz veya açılış puanı yetersiz.');
    }

    final requested = melds.expand((meld) => meld.tiles).toList();
    final nextHands = _copyHands();
    for (final tile in requested) {
      final index = nextHands[activeSeat].indexWhere((owned) => owned == tile);
      if (index < 0) {
        throw ArgumentError('Bildirilen taş aktif oyuncunun elinde değil.');
      }
      nextHands[activeSeat].removeAt(index);
    }
    if (nextHands[activeSeat].isEmpty) {
      throw StateError('Son taşı atmak için elde en az bir taş kalmalıdır.');
    }

    return _next(
      phase: Okey101TurnPhase.action,
      hands: nextHands,
      openedSeats: {...openedSeats, activeSeat},
      tableMelds: [...tableMelds, ...melds],
    );
  }

  /// Adds tiles to an existing table meld. Only players who have opened
  /// may extend a meld; the updated group must still be a valid run or set.
  Okey101RoundState extendMeld({
    required int meldIndex,
    required List<OkeyTile> tiles,
    required OkeyJoker joker,
    Map<int, Okey101Face> jokerAssignments = const {},
  }) {
    _requirePhase(Okey101TurnPhase.action);
    if (!openedSeats.contains(activeSeat)) {
      throw StateError('Önce 101 açmalısınız.');
    }
    if (meldIndex < 0 || meldIndex >= tableMelds.length) {
      throw RangeError.index(meldIndex, tableMelds, 'meldIndex');
    }
    if (tiles.isEmpty) throw ArgumentError('Eklenecek taş seçilmedi.');

    final existing = tableMelds[meldIndex];
    final updatedAssignments = {
      ...existing.jokerAssignments,
      ...jokerAssignments,
    };
    final updatedMeld = Okey101Meld(
      tiles: [...existing.tiles, ...tiles],
      jokerAssignments: updatedAssignments,
    );
    final validation = Okey101OpeningValidator.evaluate(
      melds: [updatedMeld],
      joker: joker,
      threshold: 1,
    );
    if (!validation.isValid) {
      throw ArgumentError('Eklenen taşlar bu peri geçerli tutmuyor.');
    }

    final otherMeldIds = <int>{
      for (var i = 0; i < tableMelds.length; i++)
        if (i != meldIndex)
          for (final tile in tableMelds[i].tiles) tile.id,
    };
    if (tiles.any((tile) => otherMeldIds.contains(tile.id))) {
      throw ArgumentError('Taş başka bir masadaki per içinde kullanılmış.');
    }

    final nextHands = _copyHands();
    for (final tile in tiles) {
      final index = nextHands[activeSeat].indexWhere((owned) => owned == tile);
      if (index < 0) {
        throw ArgumentError('Eklenecek taş aktif oyuncunun elinde değil.');
      }
      nextHands[activeSeat].removeAt(index);
    }
    if (nextHands[activeSeat].isEmpty) {
      throw StateError('Son taşı atmak için elde en az bir taş kalmalıdır.');
    }

    final nextMelds = tableMelds.toList();
    nextMelds[meldIndex] = updatedMeld;
    return _next(
      phase: Okey101TurnPhase.action,
      hands: nextHands,
      tableMelds: nextMelds,
    );
  }

  Okey101RoundState discard(OkeyTile tile) {
    _requirePhase(Okey101TurnPhase.discard, Okey101TurnPhase.action);
    final nextHands = _copyHands();
    final index = nextHands[activeSeat].indexWhere((owned) => owned == tile);
    if (index < 0) {
      throw ArgumentError.value(tile, 'tile', 'Bu taş aktif oyuncunun elinde değil.');
    }
    final discarded = nextHands[activeSeat].removeAt(index);
    if (nextHands[activeSeat].isEmpty) {
      final scores = Okey101Scorer.calculate(
        remainingHands: nextHands,
        openedSeats: openedSeats,
        winnerSeat: activeSeat,
        joker: joker,
        rules: scoringRules,
        specialFinish: specialFinish,
      );
      return _next(
        phase: Okey101TurnPhase.finished,
        hands: nextHands,
        discardLanes: _appendToReceiverLane(discarded),
        winnerSeat: activeSeat,
        scoreResult: scores,
      );
    }
    return _next(
      activeSeat: (activeSeat + 1) % 4,
      phase: Okey101TurnPhase.draw,
      hands: nextHands,
      discardLanes: _appendToReceiverLane(discarded),
    );
  }

  void _requirePhase(Okey101TurnPhase first, [Okey101TurnPhase? second]) {
    if (phase != first && phase != second) {
      throw StateError('Bu hamle mevcut oyun aşamasında yapılamaz.');
    }
  }

  List<List<OkeyTile>> _copyHands() =>
      hands.map((hand) => hand.toList()).toList();

  List<List<OkeyTile>> _appendToReceiverLane(OkeyTile tile) {
    final lanes = discardLanes.map((lane) => lane.toList()).toList();
    lanes[(activeSeat + 1) % 4].add(tile);
    return lanes;
  }

  Okey101RoundState _next({
    int? activeSeat,
    required Okey101TurnPhase phase,
    required List<List<OkeyTile>> hands,
    List<OkeyTile>? drawPile,
    List<List<OkeyTile>>? discardLanes,
    Set<int>? openedSeats,
    List<Okey101Meld>? tableMelds,
    int? winnerSeat,
    Okey101ScoreResult? scoreResult,
  }) =>
      Okey101RoundState._(
        activeSeat: activeSeat ?? this.activeSeat,
        phase: phase,
        hands: hands,
        drawPile: drawPile ?? this.drawPile,
        discardLanes: discardLanes ?? this.discardLanes,
        openedSeats: openedSeats ?? this.openedSeats,
        tableMelds: tableMelds ?? this.tableMelds,
        winnerSeat: winnerSeat,
        joker: joker,
        scoringRules: scoringRules,
        specialFinish: specialFinish,
        scoreResult: scoreResult ?? this.scoreResult,
      );
}
