import 'game_mode.dart';
import 'okey_deal.dart';
import 'okey_tile.dart';

enum ClassicTurnPhase {
  /// The active player must discard. The dealer starts in this phase with 15.
  discard,

  /// The active player must draw from the wall or discard pile.
  draw,
}

/// Immutable turn state for one Classic Okey round.
///
/// This is a domain transition model, not an authority boundary. In online
/// games the trusted game server must validate and persist every transition.
class ClassicRoundState {
  ClassicRoundState._({
    required this.activeSeat,
    required this.phase,
    required List<List<OkeyTile>> hands,
    required List<OkeyTile> drawPile,
    required List<OkeyTile> discardPile,
  })  : hands = List.unmodifiable(
          hands.map((hand) => List<OkeyTile>.unmodifiable(hand)),
        ),
        drawPile = List.unmodifiable(drawPile),
        discardPile = List.unmodifiable(discardPile);

  factory ClassicRoundState.fromDeal(OkeyDeal deal) {
    if (deal.mode != GameMode.classic) {
      throw ArgumentError.value(deal.mode, 'deal', 'Classic Okey dağıtımı gerekli.');
    }

    return ClassicRoundState._(
      activeSeat: deal.startingPlayerSeat,
      phase: ClassicTurnPhase.discard,
      hands: deal.hands,
      drawPile: deal.drawPile,
      discardPile: const [],
    );
  }

  final int activeSeat;
  final ClassicTurnPhase phase;
  final List<List<OkeyTile>> hands;
  final List<OkeyTile> drawPile;
  final List<OkeyTile> discardPile;

  ClassicRoundState drawFromWall() {
    _requirePhase(ClassicTurnPhase.draw);
    if (drawPile.isEmpty) {
      throw StateError('Çekilecek taş kalmadı.');
    }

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
    if (discardPile.isEmpty) {
      throw StateError('Yerde atılmış taş yok.');
    }

    final nextHands = _copyHands();
    nextHands[activeSeat].add(discardPile.last);
    return _next(
      phase: ClassicTurnPhase.discard,
      hands: nextHands,
      discardPile: discardPile.sublist(0, discardPile.length - 1),
    );
  }

  ClassicRoundState discard(OkeyTile tile) {
    _requirePhase(ClassicTurnPhase.discard);
    final hand = hands[activeSeat];
    final tileIndex = hand.indexWhere((candidate) => candidate.id == tile.id);
    if (tileIndex < 0) {
      throw ArgumentError.value(tile, 'tile', 'Bu taş aktif oyuncunun elinde değil.');
    }
    if (hand.length != 15) {
      throw StateError('Taş atmak için elde 15 taş bulunmalıdır.');
    }

    final nextHands = _copyHands();
    final discarded = nextHands[activeSeat].removeAt(tileIndex);
    return _next(
      activeSeat: (activeSeat + 1) % 4,
      phase: ClassicTurnPhase.draw,
      hands: nextHands,
      discardPile: [...discardPile, discarded],
    );
  }

  void _requirePhase(ClassicTurnPhase expected) {
    if (phase != expected) {
      throw StateError(
        expected == ClassicTurnPhase.draw
            ? 'Önce elinizden bir taş atmalısınız.'
            : 'Önce taş çekmelisiniz.',
      );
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
  }) =>
      ClassicRoundState._(
        activeSeat: activeSeat ?? this.activeSeat,
        phase: phase,
        hands: hands,
        drawPile: drawPile ?? this.drawPile,
        discardPile: discardPile ?? this.discardPile,
      );
}
