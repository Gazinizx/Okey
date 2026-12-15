import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../domain/classic_round_state.dart';
import '../domain/game_mode.dart';
import '../domain/okey101_opening_validator.dart';
import '../domain/okey101_round_state.dart';
import '../domain/okey_deal.dart';
import '../domain/okey_joker.dart';
import '../domain/okey_tile.dart';
import 'widgets/okey_tile_face.dart';
import 'widgets/okey_two_row_rack.dart';

const bg = Color(0xFF071511), gold = Color(0xFFE5C47B), felt = Color(0xFF10513D), muted = Color(0xFF9FB7AC);

class LocalBotTableScreen extends StatefulWidget {
  const LocalBotTableScreen({super.key, required this.mode});
  final GameMode mode;
  @override
  State<LocalBotTableScreen> createState() => _LocalBotTableScreenState();
}

class _LocalBotTableScreenState extends State<LocalBotTableScreen> {
  final rng = Random.secure();
  OkeyDeal? deal;
  ClassicRoundState? classic;
  Okey101RoundState? round101;
  final Set<int> selected = {};
  List<int> rackOrder = [];
  final List<Okey101Meld> drafts = [];
  int? selectedTableMeldIndex;
  bool busy = false, finished = false, animatingDraw = false;
  String message = 'İlk taşı at.';
  int handNo = 1;

  bool get is101 => widget.mode == GameMode.okey101;
  int get turn => is101 ? round101!.activeSeat : classic!.activeSeat;
  List<OkeyTile> get hand => is101 ? round101!.hands[0] : classic!.hands[0];
  List<OkeyTile> get discards => is101 ? round101!.discardPile : classic!.discardPile;
  int get wall => is101 ? round101!.drawPile.length : classic!.drawPile.length;
  bool get myTurn => !finished && turn == 0;
  bool get canDraw => myTurn && (is101 ? round101!.phase == Okey101TurnPhase.draw : classic!.phase == ClassicTurnPhase.draw);
  bool get canDiscard => myTurn && (is101 ? round101!.phase == Okey101TurnPhase.discard || round101!.phase == Okey101TurnPhase.action : classic!.phase == ClassicTurnPhase.discard);
  OkeyJoker get joker => deal!.joker;

  @override
  void initState() {
    super.initState();
    newHand();
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
    super.dispose();
  }

  void newHand() {
    final deck = OkeyTile.createSet().toList()..shuffle(rng);
    deal = OkeyDeal.create(mode: widget.mode, dealerSeat: 0, shuffledTiles: deck);
    if (is101) {
      round101 = Okey101RoundState.fromDeal(deal: deal!, joker: deal!.joker);
      classic = null;
    } else {
      classic = ClassicRoundState.fromDeal(deal!);
      round101 = null;
    }
    selected.clear(); rackOrder.clear(); drafts.clear(); selectedTableMeldIndex = null; finished = false; busy = false;
    message = 'Sen dağıtıcısın. İlk taşı at.';
    setState(() {});
  }

  Future<void> draw({bool fromDiscard = false}) async {
    if (!canDraw || busy) return;
    setState(() {
      busy = true;
      animatingDraw = !fromDiscard;
      message = fromDiscard ? 'Yerden taş aldın.' : 'Ortadan taş çekiyorsun…';
    });
    await Future<void>.delayed(Duration(milliseconds: fromDiscard ? 180 : 420));
    if (!mounted) return;
    if (is101) {
      round101 = fromDiscard ? round101!.drawFromDiscard() : round101!.drawFromWall();
    } else {
      classic = fromDiscard ? classic!.drawFromDiscard() : classic!.drawFromWall();
    }
    setState(() {
      animatingDraw = false;
      busy = false;
      message = fromDiscard ? 'Yerden taş aldın.' : 'Taş ıstakana geldi.';
    });
  }

  Future<void> throwTile(OkeyTile tile) async {
    if (!canDiscard || busy || !hand.contains(tile)) return;
    setState(() { busy = true; selected.clear(); message = 'Taş atıldı. Robotlar oynuyor…'; });
    if (is101) {
      round101 = round101!.discard(tile);
      finished = round101!.phase == Okey101TurnPhase.finished;
    } else {
      classic = classic!.discard(tile, joker: joker);
      finished = classic!.phase == ClassicTurnPhase.finished;
    }
    if (!finished) await botsPlay();
    if (mounted) setState(() => busy = false);
  }

  List<Okey101Meld> _botMeldCandidates(List<OkeyTile> tiles) {
    final candidates = <Okey101Meld>[];
    final natural = tiles.where((tile) => !joker.isJoker(tile) && !tile.isFalseJoker).toList();
    for (final color in TileColor.values) {
      final sameColor = natural.where((tile) => tile.color == color).toList()
        ..sort((a, b) => a.number!.compareTo(b.number!));
      for (var start = 0; start < sameColor.length; start++) {
        for (var end = start + 2; end < sameColor.length; end++) {
          final run = sameColor.sublist(start, end + 1);
          if (run.last.number! - run.first.number! != run.length - 1) break;
          candidates.add(Okey101Meld(tiles: run));
        }
      }
    }
    for (var number = 1; number <= 13; number++) {
      final group = natural.where((tile) => tile.number == number).toList();
      for (var mask = 0; mask < (1 << group.length); mask++) {
        final picked = [for (var i = 0; i < group.length; i++) if ((mask & (1 << i)) != 0) group[i]];
        if (picked.length >= 3 && picked.length <= 4 && picked.map((tile) => tile.color).toSet().length == picked.length) {
          candidates.add(Okey101Meld(tiles: picked));
        }
      }
    }
    return candidates;
  }

  List<Okey101Meld>? _botOpening(List<OkeyTile> tiles, {required bool alreadyOpened}) {
    final candidates = _botMeldCandidates(tiles);
    int meldValue(Okey101Meld meld) =>
        meld.tiles.fold<int>(0, (sum, tile) => sum + tile.number!);
    candidates.sort((a, b) => meldValue(b).compareTo(meldValue(a)));
    final natural = tiles.where((tile) => !joker.isJoker(tile) && !tile.isFalseJoker).toList();
    final target = alreadyOpened ? 1 : 101;
    List<Okey101Meld>? result;
    void search(int index, Set<int> used, List<Okey101Meld> chosen, int total) {
      if (total >= target) {
        result = List.of(chosen);
        return;
      }
      if (index >= candidates.length || result != null) return;
      for (var i = index; i < candidates.length && result == null; i++) {
        final meld = candidates[i];
        final ids = meld.tiles.map((tile) => tile.id).toSet();
        if (ids.any(used.contains)) continue;
        final nextUsed = {...used, ...ids};
        final value = meldValue(meld);
        final remainingPotential = natural
            .where((tile) => !nextUsed.contains(tile.id))
            .fold<int>(0, (sum, tile) => sum + tile.number!);        if (total + value + remainingPotential < target) continue;        search(i + 1, nextUsed, [...chosen, meld], total + value);
      }
    }
    search(0, <int>{}, <Okey101Meld>[], 0);
    return result;
  }

  OkeyTile _chooseBotDiscard(List<OkeyTile> tiles) {
    if (tiles.length == 1) return tiles.first;
    var candidates = tiles.where((tile) => !joker.isJoker(tile) && !tile.isFalseJoker).toList();
    if (candidates.isEmpty) candidates = tiles.toList();
    var lowest = double.infinity;
    final best = <OkeyTile>[];
    for (final tile in candidates) {
      var support = 0.0;
      for (final other in tiles) {
        if (other.id == tile.id || other.isFalseJoker || joker.isJoker(other)) continue;
        if (tile.color == other.color) {
          final distance = (tile.number! - other.number!).abs();
          if (distance == 1) support += 2.0;
          if (distance == 2) support += .65;
        }
        if (tile.number == other.number && tile.color != other.color) {
          support += 1.6;
        }
      }
      if (support < lowest) {
        lowest = support;
        best
          ..clear()
          ..add(tile);
      } else if (support == lowest) {
        best.add(tile);
      }
    }
    return best[rng.nextInt(best.length)];
  }

  Future<void> botsPlay() async {
    for (var seat = 1; seat < 4 && !finished; seat++) {
      if (turn != seat) break;
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      final takeDiscard = discards.isNotEmpty && rng.nextInt(4) == 0;
      if (is101) {
        round101 = takeDiscard ? round101!.drawFromDiscard() : round101!.drawFromWall();
        final tiles = round101!.hands[seat];
        final opening = _botOpening(tiles, alreadyOpened: round101!.openedSeats.contains(seat));
        if (opening != null) {
          try { round101 = round101!.layMelds(melds: opening, joker: joker); } catch (_) {}
        }
        final remaining = round101!.hands[seat];
        round101 = round101!.discard(_chooseBotDiscard(remaining));
        finished = round101!.phase == Okey101TurnPhase.finished;
      } else {
        classic = takeDiscard ? classic!.drawFromDiscard() : classic!.drawFromWall();
        final tiles = classic!.hands[seat];
        classic = classic!.discard(_chooseBotDiscard(tiles), joker: joker);
        finished = classic!.phase == ClassicTurnPhase.finished;
      }
      if (mounted) setState(() => message = finished ? 'Robot ' + seat.toString() + ' eli bitirdi.' : 'Robot ' + seat.toString() + ' hamlesini yaptı.');
    }
    if (!finished && mounted) setState(() => message = 'Sıra sende. Taş çek.');
  }

  Set<int> get draftedTileIds => drafts.expand((meld) => meld.tiles).map((tile) => tile.id).toSet();
  
  int get draftOpeningValue => drafts.fold<int>(
    0,
    (total, meld) => total + meld.tiles.fold<int>(
      0,
      (sum, tile) => sum + (meld.jokerAssignments[tile.id]?.number ?? tile.number ?? 0),
    ),
  );

  void tapTile(OkeyTile tile) {
    if (!myTurn || busy || !canDiscard) return;
    if (draftedTileIds.contains(tile.id)) {
      setState(() => message = 'Bu taş hazırladığın per içinde.');
      return;
    }
    setState(() {
      if (!selected.add(tile.id)) {
        selected.remove(tile.id);
      } else if (!is101) {
        selected.removeWhere((id) => id != tile.id);
      }
      message = selected.contains(tile.id)
          ? 'Taş seçildi. Atma alanına dokun veya taşı sürükle.'
          : 'Taş seçimi kaldırıldı.';
    });
  }

  void discardSelectedTile() {
    if (!canDiscard || busy || selected.length != 1) {
      setState(() => message = 'Atmak için önce tek bir taş seç.');
      return;
    }
    final id = selected.single;
    final tile = hand.where((item) => item.id == id).firstOrNull;
    if (tile == null) {
      setState(() => selected.clear());
      return;
    }
    throwTile(tile);
  }

  Okey101Meld? _buildMeld(List<OkeyTile> tiles) {
    final jokerTiles = tiles.where(joker.isJoker).toList();
    final assignments = <int, Okey101Face>{};
    bool search(int index) {
      if (index == jokerTiles.length) {
        return Okey101OpeningValidator.evaluate(
          melds: [Okey101Meld(tiles: tiles, jokerAssignments: assignments)],
          joker: joker,
          threshold: 1,
        ).isValid;
      }
      final tile = jokerTiles[index];
      for (final color in TileColor.values) {
        for (var number = 1; number <= 13; number++) {
          assignments[tile.id] = Okey101Face(color: color, number: number);
          if (search(index + 1)) return true;
        }
      }
      assignments.remove(tile.id);
      return false;
    }
    if (!search(0)) return null;
    return Okey101Meld(tiles: tiles, jokerAssignments: assignments);
  }

  void addMeld() {
    final tiles = hand.where((t) => selected.contains(t.id)).toList();
    if (tiles.length < 3) { setState(() => message = 'Per için en az 3 taş seç.'); return; }
    final meld = _buildMeld(tiles);
    if (meld == null) {
      setState(() => message = 'Seçtiğin taşlar geçerli bir seri veya grup oluşturmuyor.');
      return;
    }
    setState(() { drafts.add(meld); selected.clear(); message = 'Geçerli per hazırlandı. Diğer perleri de ekleyebilirsin.'; });
  }

  void openMelds() {
    try {
      round101 = round101!.layMelds(melds: drafts, joker: joker);
      setState(() { drafts.clear(); selected.clear(); message = 'Perlerin açıldı. Şimdi bir taş at.'; });
    } catch (e) { setState(() => message = e.toString().replaceFirst('ArgumentError: ', '')); }
  }

  void extendSelectedMeld() {
    final index = selectedTableMeldIndex;
    if (!is101 || index == null || selected.isEmpty || busy) return;
    final additions = hand.where((tile) => selected.contains(tile.id)).toList();
    final existing = round101!.tableMelds[index];
    final combined = _buildMeld([...existing.tiles, ...additions]);
    if (combined == null) {
      setState(() => message = 'Seçtiğin taşlar bu peri tamamlamıyor.');
      return;
    }
    try {
      round101 = round101!.extendMeld(
        meldIndex: index,
        tiles: additions,
        joker: joker,
        jokerAssignments: combined.jokerAssignments,
      );
      setState(() {
        selected.clear();
        selectedTableMeldIndex = null;
        message = 'Taşlar masadaki pere eklendi.';
      });
    } catch (e) {
      setState(() => message = e.toString().replaceFirst('ArgumentError: ', ''));
    }
  }

  List<OkeyTile> get sortedHand {
    final tiles = hand.toList();    tiles.sort((a, b) {
      if (a.isFalseJoker != b.isFalseJoker) return a.isFalseJoker ? 1 : -1;      final c = (a.color?.index ?? 4).compareTo(b.color?.index ?? 4);
      return c != 0 ? c : (a.number ?? 0).compareTo(b.number ?? 0);
    });
    if (rackOrder.isNotEmpty) {
      final rank = {for (var i = 0; i < rackOrder.length; i++) rackOrder[i]: i};
      tiles.sort((a, b) => (rank[a.id] ?? 999).compareTo(rank[b.id] ?? 999));
    }
    return tiles;
  }

  Color tileColor(OkeyTile t) {
    if (t.isFalseJoker) return const Color(0xFF7954B7);
    return switch (t.color) {
      TileColor.red => const Color(0xFFC43D48), TileColor.blue => const Color(0xFF2877C7),
      TileColor.black => const Color(0xFF202A31), TileColor.yellow => const Color(0xFFB47C16), null => gold,
    };
  }


  void sortPairs() {
    final tiles = hand.toList()
      ..sort((a, b) {
        if (a.isFalseJoker != b.isFalseJoker) return a.isFalseJoker ? 1 : -1;
        final numberOrder = (a.number ?? 99).compareTo(b.number ?? 99);
        if (numberOrder != 0) return numberOrder;
        return (a.color?.index ?? 4).compareTo(b.color?.index ?? 4);
      });
    setState(() {
      rackOrder = tiles.map((tile) => tile.id).toList();
      message = 'Aynı sayıdaki taşlar yan yana dizildi.';
    });
  }

  void reorderRack(int from, int to) {
    final ids = sortedHand.map((tile) => tile.id).toList();
    if (from < 0 || to < 0 || from >= ids.length || to >= ids.length) return;
    final moved = ids.removeAt(from);
    ids.insert(to, moved);
    setState(() => rackOrder = ids);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080B16),
      body: SafeArea(child: LayoutBuilder(builder: (context, viewport) {
        final compact = viewport.maxHeight < 520;
        return Container(
          decoration: const BoxDecoration(gradient: RadialGradient(
            center: Alignment.topCenter, radius: 1.35,
            colors: [Color(0xFF28203A), Color(0xFF100F1C), Color(0xFF070910)])),
          child: Column(children: [
            topBar(compact),
            Expanded(child: table(compact)),
            rack(compact),
            bottomBar(compact),
          ]),
        );
      })),
    );
  }

  Widget topBar(bool compact) => Container(
    height: compact ? 48 : 56,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [Color(0xFF090A12), Color(0xFF21172A), Color(0xFF090A12)]),
      border: Border(bottom: BorderSide(color: const Color(0xFFE7B95B).withValues(alpha: .65))),
      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 12, offset: Offset(0, 4))]),
    child: Row(children: [
      playerBadge('MELİS', 1, compact), const Spacer(),
      Container(
        padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 18, vertical: 5),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF70431D), Color(0xFF2C1A16), Color(0xFF70431D)]),
          borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xFFFFD77A), width: 1.1),
          boxShadow: const [BoxShadow(color: Color(0x88E9A83E), blurRadius: 12, spreadRadius: 1)]),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFD36B), size: 17),
          const SizedBox(width: 6),
          Text(finished ? 'EL TAMAMLANDI' : (myTurn ? 'SIRA SİZDE' : 'SIRA ROBOTTA'),
            style: const TextStyle(color: Color(0xFFFFE8B2), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: .8)),
          const SizedBox(width: 7),
          Container(width: 25, height: 25, alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF130F16),
              border: Border.all(color: const Color(0xFFFFD77A), width: 1.2)),
            child: Text(finished ? '✓' : (myTurn ? '30' : '…'),
              style: const TextStyle(color: Color(0xFFFFD77A), fontSize: 10, fontWeight: FontWeight.w900))),
        ]),
      ),
      const Spacer(), playerBadge('EMRE', 2, compact),
    ]),
  );

  Widget playerBadge(String name, int seatIndex, bool compact) {
    final active = turn == seatIndex && !finished;
    final score = seatIndex == 1 ? '125.750' : '98.420';
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 10, vertical: 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: active ? [const Color(0xFF65451F), const Color(0xFF211713)]
          : [const Color(0xFF211B2B), const Color(0xFF100E18)]),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: active ? const Color(0xFFFFD46C) : const Color(0xFF8B6B46), width: active ? 1.4 : .8),
        boxShadow: active ? const [BoxShadow(color: Color(0x77E8B34F), blurRadius: 10)]
          : const [BoxShadow(color: Colors.black54, blurRadius: 5, offset: Offset(0, 2))]),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        CircleAvatar(radius: compact ? 14 : 17, backgroundColor: const Color(0xFF4A3445),
          child: Text(name.substring(0, 1), style: const TextStyle(color: Color(0xFFFFE4AD), fontSize: 14, fontWeight: FontWeight.w900))),
        const SizedBox(width: 6),
        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
          Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.star_rounded, color: Color(0xFFFFC94D), size: 10),
            Text(' $score', style: const TextStyle(color: Color(0xFFFFD982), fontSize: 8, fontWeight: FontWeight.w800)),
            Text('  ·  ' + round101!.hands[seatIndex].length.toString() + ' taş',
              style: const TextStyle(color: Colors.white54, fontSize: 7)),
          ]),
        ]),
        if (active) const Padding(padding: EdgeInsets.only(left: 5),
          child: Icon(Icons.circle, color: Color(0xFFFFD36B), size: 6)),
      ]),
    );
  }

  Widget sidePlayer(String name, int seatIndex) {
    final active = turn == seatIndex && !finished;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
      decoration: BoxDecoration(color: const Color(0xE8100D16), borderRadius: BorderRadius.circular(14),
        border: Border.all(color: active ? const Color(0xFFFFD36B) : const Color(0xFF9C7445), width: active ? 1.5 : .8),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 9, offset: Offset(2, 3))]),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        CircleAvatar(radius: 14, backgroundColor: const Color(0xFF443144),
          child: Text(name.substring(0, 1), style: const TextStyle(color: Color(0xFFFFE4AD), fontWeight: FontWeight.w900, fontSize: 12))),
        const SizedBox(height: 3),
        Text(name, style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w900)),
        Text(round101!.hands[seatIndex].length.toString() + ' taş',
          style: const TextStyle(color: Color(0xFFFFD982), fontSize: 7)),
      ]),
    );
  }

  Widget table(bool compact) => Padding(
    padding: EdgeInsets.fromLTRB(compact ? 5 : 9, 3, compact ? 5 : 9, 3),
    child: Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFFFFD18A), Color(0xFF80502B), Color(0xFF2D170E), Color(0xFFB77A3F)]),
        borderRadius: BorderRadius.circular(compact ? 18 : 25),
        border: Border.all(color: const Color(0xFFFFE0A0), width: 1.5),
        boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 18, offset: Offset(0, 7)),
          BoxShadow(color: Color(0x55FFCB70), blurRadius: 8, spreadRadius: 1)]),
      padding: EdgeInsets.all(compact ? 4 : 7),
      child: Container(
        decoration: BoxDecoration(
          gradient: const RadialGradient(center: Alignment(0, -.15), radius: 1.2,
            colors: [Color(0xFF168052), Color(0xFF07583B), Color(0xFF043522)]),
          borderRadius: BorderRadius.circular(compact ? 15 : 21),
          border: Border.all(color: const Color(0xFFB9D8A2), width: .8),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 12, offset: Offset(0, 3))]),
        child: LayoutBuilder(builder: (context, bounds) => Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _VelvetTablePainter())),
          Positioned(top: compact ? 5 : 10, left: compact ? 8 : 16, child: sidePlayer('SENA', 3)),
          Positioned(right: compact ? 8 : 16, top: compact ? 5 : 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(color: const Color(0xAA10251B), borderRadius: BorderRadius.circular(9),
                border: Border.all(color: const Color(0x66E9D29B))),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('101 OKEY', style: TextStyle(color: Color(0x55F2E0A8), fontSize: 9,
                  fontWeight: FontWeight.w900, letterSpacing: 2)),
                Text('EL $handNo  •  ' + round101!.openedSeats.length.toString() + '/4 AÇTI',
                  style: const TextStyle(color: Color(0xFFD5E7C9), fontSize: 7, fontWeight: FontWeight.w800)),
              ]))),
          Center(child: DragTarget<int>(
            onWillAcceptWithDetails: (details) => canDiscard && !busy && details.data >= 0 && details.data < sortedHand.length,
            onAcceptWithDetails: (details) => throwTile(sortedHand[details.data]),
            builder: (context, candidates, rejected) => AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: bounds.maxWidth * (compact ? .68 : .61), height: bounds.maxHeight * .76,
              padding: EdgeInsets.all(compact ? 5 : 10),
              decoration: BoxDecoration(
                color: candidates.isNotEmpty ? const Color(0x5537B879) : const Color(0x1C00180F),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: candidates.isNotEmpty ? const Color(0xFFFFD36B) : const Color(0x339AD6A9),
                  width: candidates.isNotEmpty ? 1.6 : .7),
                boxShadow: candidates.isNotEmpty ? const [BoxShadow(color: Color(0x88F2C86B), blurRadius: 15)] : const []),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (candidates.isNotEmpty) const Text('TAŞI ATMA ALANINA BIRAK',
                  style: TextStyle(color: Color(0xFFFFE6A6), fontSize: 9, fontWeight: FontWeight.w900)),
                if (finished) ...[
                  const Icon(Icons.emoji_events_rounded, color: Color(0xFFFFD36B), size: 28),
                  Text(round101!.winnerSeat == 0 ? 'KAZANDIN!' : 'EL BİTTİ',
                    style: const TextStyle(color: Color(0xFFFFE6A6), fontSize: 15, fontWeight: FontWeight.w900)),
                  Text(message, style: const TextStyle(color: Colors.white70, fontSize: 9)),
                  TextButton(onPressed: () { handNo++; newHand(); }, child: const Text('YENİ EL')),
                ] else ...[
                  Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [stockPile(), discardStack(), indicatorTile()]),
                  if (round101!.tableMelds.isNotEmpty) ...[
                    SizedBox(height: compact ? 3 : 7),
                    Expanded(child: ListView(
                      scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 2),
                      children: [
                        for (var i = 0; i < round101!.tableMelds.length; i++)
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 2), padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: selectedTableMeldIndex == i ? const Color(0x995D4824) : const Color(0x66301E17),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: selectedTableMeldIndex == i
                                ? const Color(0xFFFFD36B) : const Color(0x668BC69A))),
                            child: InkWell(
                              onTap: round101!.openedSeats.contains(0) ? () => setState(() => selectedTableMeldIndex = i) : null,
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                for (final tile in round101!.tableMelds[i].tiles)
                                  Padding(padding: const EdgeInsets.symmetric(horizontal: 1),
                                    child: IgnorePointer(child: face(tile, width: compact ? 19 : 23, height: compact ? 29 : 34))),
                              ]))),
                      ],
                    )),
                  ] else
                    Padding(padding: const EdgeInsets.only(top: 7),
                      child: Text(message, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFFD8E9D9), fontSize: 8))),
                ],
              ]),
            ),
          )),
          if (busy) const Positioned(right: 12, bottom: 10,
            child: SizedBox(width: 15, height: 15,
              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFFFD36B)))),
        ])),
      ),
    ),
  );

  Widget tileBack({double width = 31, double height = 43}) => Container(
    width: width, height: height,
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(5),
      border: Border.all(color: const Color(0xFFFFD47A), width: .8),
      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 5, offset: Offset(0, 3))]),
    clipBehavior: Clip.antiAlias,
    child: Image.asset('assets/online_okey/tile_back.png', fit: BoxFit.fill),
  );

  Widget stockPile() => GestureDetector(
    onTap: canDraw && wall > 0 && !busy ? () => draw() : null,
    child: Opacity(opacity: canDraw && wall > 0 ? 1 : .62,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(width: 49, height: 46, child: Stack(children: [
          Positioned(left: 1, top: 6, child: tileBack(width: 30, height: 38)),
          Positioned(left: 6, top: 3, child: tileBack(width: 30, height: 38)),
          Positioned(left: 11, top: 0, child: tileBack(width: 30, height: 38)),
        ])),
        const Text('ORTA DESTE', style: TextStyle(color: Color(0xFFFFE5A7), fontSize: 8, fontWeight: FontWeight.w900)),
        Text('$wall taş', style: const TextStyle(color: Colors.white70, fontSize: 7)),
      ])),
  );

  Widget discardStack() => GestureDetector(
    onTap: canDraw && discards.isNotEmpty && !busy ? () => draw(fromDiscard: true) : null,
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(width: 38, height: 44, child: Stack(alignment: Alignment.center, children: [
        if (discards.length > 1) Transform.rotate(angle: -.1, child: tileBack(width: 27, height: 38)),
        if (discards.isNotEmpty) IgnorePointer(child: Transform.rotate(angle: .06, child: face(discards.last, width: 26, height: 38))),
        if (discards.isEmpty) tileBack(width: 27, height: 38),
      ])),
      const Text('YERDEN AL', style: TextStyle(color: Color(0xFFFFE5A7), fontSize: 8, fontWeight: FontWeight.w900)),
      Text(discards.isEmpty ? 'Boş' : 'Atılan taş', style: const TextStyle(color: Colors.white70, fontSize: 7)),
    ]),
  );

  Widget indicatorTile() => Column(mainAxisSize: MainAxisSize.min, children: [
    IgnorePointer(child: face(deal!.indicator, width: 27, height: 39)),
    const Text('GÖSTERGE', style: TextStyle(color: Color(0xFFFFE5A7), fontSize: 8, fontWeight: FontWeight.w900)),
    Text('OKEY ' + joker.number.toString(), style: const TextStyle(color: Colors.white70, fontSize: 7)),
  ]);

  Widget rack(bool compact) => Container(
    height: compact ? 126 : 148,
    margin: EdgeInsets.fromLTRB(compact ? 5 : 9, 1, compact ? 5 : 9, 2),
    decoration: BoxDecoration(
      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0xFFFFD99A), Color(0xFF9B5D2F), Color(0xFF32190E), Color(0xFFB67A3E)]),
      borderRadius: BorderRadius.circular(13), border: Border.all(color: const Color(0xFFFFE5AD), width: 1.4),
      boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 13, offset: Offset(0, 4)),
        BoxShadow(color: Color(0x66F9D58D), blurRadius: 4)]),
    padding: const EdgeInsets.fromLTRB(8, 4, 8, 5),
    child: Column(children: [
      Row(children: [
        const CircleAvatar(radius: 9, backgroundColor: Color(0xFF52331E),
          child: Icon(Icons.person_rounded, color: Color(0xFFFFE0A0), size: 12)),
        const SizedBox(width: 5),
        const Text('GAZİ', style: TextStyle(color: Color(0xFFFFF0CC), fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: .7)),
        const SizedBox(width: 7),
        Text(hand.length.toString() + ' TAŞ', style: const TextStyle(color: Colors.white70, fontSize: 8, fontWeight: FontWeight.w800)),
        const Spacer(),
        Text(round101!.openedSeats.contains(0) ? 'AÇTIN' : (drafts.isEmpty ? '101 AÇILIŞ' : '$draftOpeningValue / 101'),
          style: const TextStyle(color: Color(0xFFFFE6A9), fontSize: 8, fontWeight: FontWeight.w900)),
        if (round101!.phase == Okey101TurnPhase.action && selected.length >= 3 && !round101!.openedSeats.contains(0)) ...[
          const SizedBox(width: 7), smallRackButton('PER EKLE', addMeld),
        ],
        if (drafts.isNotEmpty && round101!.phase == Okey101TurnPhase.action) ...[
          const SizedBox(width: 5), smallRackButton('101 AÇ', openMelds, primary: true),
        ],
        if (round101!.openedSeats.contains(0) && selectedTableMeldIndex != null && selected.isNotEmpty && canDiscard) ...[
          const SizedBox(width: 5), smallRackButton('PERE İŞLE', extendSelectedMeld, primary: true),
        ],
      ]),
      const SizedBox(height: 3),
      Expanded(child: LayoutBuilder(builder: (context, box) {
        final tiles = sortedHand;
        final perRow = tiles.length > 22 ? (tiles.length / 2).ceil() : 11;
        final tileWidth = ((box.maxWidth - 18) / perRow).clamp(24.0, compact ? 37.0 : 45.0).toDouble();
        return OkeyTwoRowRack<OkeyTile>(
          items: tiles, itemKey: (tile) => tile.id.toString(), maxPerRow: perRow,
          tileWidth: tileWidth, rowHeight: compact ? 47 : 55, rowGap: 1, spacing: 1,
          onReorder: reorderRack,
          itemBuilder: (context, tile, index) => face(tile, width: tileWidth, height: compact ? 43 : 51,
            selected: selected.contains(tile.id) || draftedTileIds.contains(tile.id)),
        );
      })),
    ]),
  );

  Widget smallRackButton(String label, VoidCallback action, {bool primary = false}) => SizedBox(
    height: 22,
    child: FilledButton(
      onPressed: busy || finished ? null : action,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        backgroundColor: primary ? const Color(0xFFFFD36B) : const Color(0xFF50311C),
        foregroundColor: primary ? const Color(0xFF27160D) : const Color(0xFFFFE6B2),
        minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6),
          side: const BorderSide(color: Color(0xFFFFD36B), width: .7))),
      child: Text(label, style: const TextStyle(fontSize: 7, fontWeight: FontWeight.w900)),
    ),
  );

  Widget face(OkeyTile tile, {double width = 38, double? height, bool compact = false, bool selected = false}) =>
    OkeyTileFace(
      number: tile.number, color: tileColor(tile), isFalseJoker: tile.isFalseJoker,
      selected: selected, width: compact ? 36 : width, height: compact ? 52 : height ?? 58,
      onTap: () => tapTile(tile),
    );

  Widget bottomBar(bool compact) => Container(
    height: compact ? 37 : 43,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF17101A), Color(0xFF080910)]),
      border: Border(top: BorderSide(color: const Color(0xFFE2B45A).withValues(alpha: .65)))),
    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      sortButton('SERİ DİZ', Icons.sort_rounded, () => setState(() {
        rackOrder.clear(); message = 'Taşlar renge ve sayıya göre sıralandı.';
      })),
      const SizedBox(width: 9),
      sortButton('ÇİFT DİZ', Icons.filter_2_rounded, sortPairs),
      if (finished) ...[
        const SizedBox(width: 9), sortButton('YENİ EL', Icons.refresh_rounded, () { handNo++; newHand(); }),
      ],
    ]),
  );

  Widget sortButton(String label, IconData icon, VoidCallback onPressed) => SizedBox(
    height: 31,
    child: FilledButton(
      onPressed: busy || (finished && label != 'YENİ EL') ? null : onPressed,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 17),
        backgroundColor: const Color(0xFF211722), foregroundColor: const Color(0xFFFFE0A0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: Color(0xFFD5A34F), width: .9)), elevation: 3),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14), const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: .7)),
      ]),
    ),
  );
}

class _VelvetTablePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ring = Paint()..color = const Color(0xFFD4E8B8).withValues(alpha: .075)
      ..style = PaintingStyle.stroke..strokeWidth = 1;
    for (final factor in [.54, .76, .94]) {
      canvas.drawOval(Rect.fromCenter(center: center, width: size.width * factor, height: size.height * factor), ring);
    }
    final dots = Paint()..color = const Color(0xFFD8E9C6).withValues(alpha: .10);
    for (double x = 15; x < size.width; x += 26) {
      for (double y = 12; y < size.height; y += 22) {
        canvas.drawCircle(Offset(x, y), .65, dots);
      }
    }
    final title = TextPainter(
      text: const TextSpan(text: '101\nOKEY', style: TextStyle(color: Color(0x24DCEFCF),
        fontSize: 35, height: .9, fontWeight: FontWeight.w900, letterSpacing: 2, fontStyle: FontStyle.italic)),
      textDirection: TextDirection.ltr, textAlign: TextAlign.center,
    )..layout();
    title.paint(canvas, Offset(center.dx - title.width / 2, center.dy - title.height / 2));
  }
  @override
  bool shouldRepaint(covariant _VelvetTablePainter oldDelegate) => false;
}
