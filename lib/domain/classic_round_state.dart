import 'game_mode.dart';
import 'classic_hand_validator.dart';
import 'okey_deal.dart';
import 'okey_joker.dart';
import 'okey_tile.dart';

enum ClassicTurnPhase { discard, draw, finished }

/// Immutable Classic Okey turn state. Online servers must validate and persist
/// every transition; this model contains no client-side randomness.
class ClassicRoundState {
  ClassicRoundState._({
    required this.activeSeat,
    required this.phase,
    required List<List<OkeyTile>> hands,
    required List<OkeyTile> drawPile,
    required List<OkeyTile> discardPile,
    required this.winnerSeat,
  })  : hands = List.unmodifiable(
          hands.map((hand) => List<OkeyTile>.unmodifiable(hand)),
        ),
        drawPile = List.unmodifiable(drawPile),
        discardPile = List.unmodifiable(discardPile);

  factory ClassicRoundState.fromDeal(OkeyDeal deal) {
    if (deal.mode != GameMode.classic) {
      throw ArgumentError.value(deal.mode, 'deal', 'Klasik Okey dağıtımı gerekli.');
    }
    return ClassicRoundState._(
      activeSeat: deal.startingPlayerSeat,
      phase: ClassicTurnPhase.discard,
      hands: deal.hands,
      drawPile: deal.drawPile,
      discardPile: const [],
      winnerSeat: null,
    );
  }

  final int activeSeat;
  final ClassicTurnPhase phase;
  final List<List<OkeyTile>> hands;
  final List<OkeyTile> drawPile;
  final List<OkeyTile> discardPile;
  final int? winnerSeat;

  ClassicRoundState drawFromWall() {
    _requirePhase(ClassicTurnPhase.draw);
    if (drawPile.isEmpty) throw StateError('Çekilecek taş kalmadı.');
    final nextHands = _copyHands();
    nextHands[activeSeat].add(drawPile.first);
    return _next(
      phase: ClassicTurnPhase.discard,
      hands: nextHands,
      drawPile: drawPile.skip(1).toList(growable: false),
    );
  }

  ClassicRoundState drawFromDiscard() {
    _requirePhase(ClassicTurnPhase.draw);
    if (discardPile.isEmpty) throw StateError('Yerde atılmış taş yok.');
    final nextHands = _copyHands();
    nextHands[activeSeat].add(discardPile.last);
    return _next(
      phase: ClassicTurnPhase.discard,
      hands: nextHands,
      discardPile: discardPile.sublist(0, discardPile.length - 1),
    );
  }

  /// Discarding the fifteenth tile wins when the remaining fourteen form a
  /// valid Classic Okey hand, including the seven-pairs finish.
  ClassicRoundState discard(OkeyTile tile, {required OkeyJoker joker}) {
    _requirePhase(ClassicTurnPhase.discard);
    final hand = hands[activeSeat];
    final index = hand.indexWhere((owned) => owned == tile);
    if (index < 0) {
      throw ArgumentError.value(tile, 'tile', 'Bu taş aktif oyuncunun elinde değil.');
    }
    if (hand.length != 15) {
      throw StateError('Taş atmak için elde 15 taş bulunmalıdır.');
    }

    final nextHands = _copyHands();
    final discarded = nextHands[activeSeat].removeAt(index);
    final won = ClassicHandValidator.canFinish(nextHands[activeSeat], joker);
    if (won) {
      return _next(
        phase: ClassicTurnPhase.finished,
        hands: nextHands,
        discardPile: [...discardPile, discarded],
        winnerSeat: activeSeat,
      );
    }
    return _next(
      activeSeat: (activeSeat + 1) % 4,
      phase: ClassicTurnPhase.draw,
      hands: nextHands,
      discardPile: [...discardPile, discarded],
    );
  }

  void _requirePhase(ClassicTurnPhase expected) {
    if (phase != expected) {
      throw StateError('Hamle mevcut oyun aşamasında yapılamaz.');
    }
  }

  List<List<OkeyTile>> _copyHands() =>
      hands.map((hand) => hand.toList()).toList();

  ClassicRoundState _next({
    int? activeSeat,
    required ClassicTurnPhase phase,
    required List<List<OkeyTile>> hands,
    List<OkeyTile>? drawPile,
    List<OkeyTile>? discardPile,
    int? winnerSeat,
  }) =>
      ClassicRoundState._(
        activeSeat: activeSeat ?? this.activeSeat,
        phase: phase,
        hands: hands,
        drawPile: drawPile ?? this.drawPile,
        discardPile: discardPile ?? this.discardPile,
        winnerSeat: winnerSeat,
      );
}
