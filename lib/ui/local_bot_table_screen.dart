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

  @override
  Widget build(BuildContext context) {
    return Scaffold(backgroundColor: bg, body: SafeArea(child: Container(
      decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0, -.2), radius: 1.2, colors: [Color(0xFF183B2F), bg])),
      child: Stack(children: [
        Column(children: [header(), opponents(), Expanded(child: table()), rack(), actions()]),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeInOutCubic,
              alignment: animatingDraw ? const Alignment(0, .82) : Alignment.center,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOut,
                opacity: animatingDraw ? 1 : 0,
                child: Transform.rotate(
                  angle: animatingDraw ? .10 : 0,
                  child: tileBack(width: 32, height: 45),
                ),
              ),
            ),
          ),
        ),
      ]),
    )));
  }

  Widget header() => Container(
    height: 48,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(
      color: const Color(0x9905120E),
      border: Border(bottom: BorderSide(color: gold.withValues(alpha: .18))),
    ),
    child: Row(children: [
      IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.close_rounded, size: 19, color: muted),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF2B6048), Color(0xFF123B2D)]),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: gold.withValues(alpha: .5)),
        ),
        child: Text(is101 ? '101 OKEY' : 'KLASİK OKEY',
          style: const TextStyle(color: Color(0xFFFFE7B0), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.8)),
      ),
      const Spacer(),
      pill('BOT ANTRENMANI', Icons.smart_toy_outlined),
      const SizedBox(width: 8),
      pill('EL $handNo', Icons.layers_outlined),
      const SizedBox(width: 5),
    ]),
  );

  Widget opponents() => SizedBox(
    height: 34,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        _opponentMini('MERT', 1),
        _opponentMini('SENA', 2),
        _opponentMini('EMRE', 3),
      ]),
    ),
  );

  Widget _opponentMini(String name, int seatIndex) {
    final active = turn == seatIndex && !finished;
    final count = is101 ? round101!.hands[seatIndex].length : classic!.hands[seatIndex].length;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: active ? gold.withValues(alpha: .15) : const Color(0x77202D27),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: active ? gold : Colors.white12),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.smart_toy_rounded, color: gold, size: 12),
        const SizedBox(width: 5),
        Text(name, style: TextStyle(color: active ? gold : Colors.white70, fontSize: 9, fontWeight: FontWeight.w900)),
        const SizedBox(width: 5),
        Text('$count taş', style: const TextStyle(color: muted, fontSize: 8)),
        const SizedBox(width: 5),
        ...List.generate(3, (i) => Container(
          width: 7, height: 11, margin: const EdgeInsets.only(left: 1),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            gradient: const LinearGradient(colors: [Color(0xFF315E4B), Color(0xFF102D22)]),
            border: Border.all(color: gold.withValues(alpha: .55), width: .5),
          ),
        )),
      ]),
    );
  }

  Widget tileBack({double width = 30, double height = 44}) => Container(
    width: width, height: height,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(5),
      border: Border.all(color: const Color(0xFFD8B66A), width: .8),
      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 5, offset: Offset(0, 3))],
    ),
    clipBehavior: Clip.antiAlias,
    child: Image.asset('assets/online_okey/tile_back.png', fit: BoxFit.fill),
  );

  Widget stockPile() => GestureDetector(
    onTap: canDraw && wall > 0 && !busy ? () => draw() : null,
    child: Opacity(
      opacity: canDraw && wall > 0 ? 1 : .58,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(width: 58, height: 66, child: Stack(clipBehavior: Clip.none, children: [
          Positioned(left: 4, top: 8, child: tileBack(width: 38, height: 48)),
          Positioned(left: 8, top: 5, child: tileBack(width: 38, height: 48)),
          Positioned(left: 12, top: 2, child: tileBack(width: 38, height: 48)),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeInOutCubic,
            left: 14,
            top: animatingDraw ? 48 : 7,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 360),
              opacity: animatingDraw ? 1 : 0,
              child: Transform.rotate(
                angle: animatingDraw ? .10 : 0,
                child: tileBack(width: 30, height: 43),
              ),
            ),
          ),
        ])),
        const SizedBox(height: 3),
        const Text('ORTA DESTE', style: TextStyle(color: Color(0xFFFFE4AC), fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: .7)),
        Text('$wall taş', style: const TextStyle(color: Colors.white60, fontSize: 8)),
        if (canDraw) const Text('TAŞA DOKUN', style: TextStyle(color: gold, fontSize: 8, fontWeight: FontWeight.w900)),
      ]),
    ),
  );

  Widget discardStack() => GestureDetector(
    onTap: canDraw && discards.isNotEmpty && !busy ? () => draw(fromDiscard: true) : null,
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(width: 48, height: 58, child: Stack(alignment: Alignment.center, children: [
        if (discards.length > 1) Transform.rotate(angle: -.12, child: tileBack(width: 34, height: 48)),
        if (discards.isNotEmpty)
          IgnorePointer(child: Transform.rotate(angle: .08, child: face(discards.last, width: 32, compact: true))),
        if (discards.isEmpty) tileBack(width: 34, height: 48),
      ])),
      const SizedBox(height: 3),
      const Text('ATILAN TAŞ', style: TextStyle(color: Color(0xFFFFE4AC), fontSize: 8, fontWeight: FontWeight.w900)),
      Text(discards.isEmpty ? 'Boş' : 'Yerden al', style: const TextStyle(color: Colors.white60, fontSize: 8)),
    ]),
  );

  Widget indicatorTile() => Column(mainAxisSize: MainAxisSize.min, children: [
    IgnorePointer(child: face(deal!.indicator, width: 30, compact: true)),
    const SizedBox(height: 3),    const Text('GÖSTERGE', style: TextStyle(color: Colors.white70, fontSize: 8, fontWeight: FontWeight.w900)),
    Text('OKEY: ${joker.color.name.toUpperCase()} ${joker.number}', style: const TextStyle(color: gold, fontSize: 8, fontWeight: FontWeight.w900)),
  ]);
  Widget seat(String name, int index) {
    final active = turn == index && !finished;
    final count = is101 ? round101!.hands[index].length : classic!.hands[index].length;
    return AnimatedContainer(duration: const Duration(milliseconds: 220), padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      decoration: BoxDecoration(color: active ? gold.withValues(alpha: .16) : Colors.white.withValues(alpha: .035), borderRadius: BorderRadius.circular(24), border: Border.all(color: active ? gold : Colors.white12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        CircleAvatar(radius: 12, backgroundColor: active ? gold : const Color(0xFF29483C), child: Icon(index == 0 ? Icons.person_rounded : Icons.smart_toy_rounded, size: 13, color: active ? bg : muted)),
        const SizedBox(width: 6), Text(name, style: TextStyle(color: active ? gold : Colors.white70, fontSize: 9, fontWeight: FontWeight.w900)),
        const SizedBox(width: 6), Text(count.toString(), style: const TextStyle(color: muted, fontSize: 9)),
        if (active) const Padding(padding: EdgeInsets.only(left: 5), child: Icon(Icons.circle, color: gold, size: 6)),
      ]),
    );
  }

  Widget table() => Padding(
    padding: const EdgeInsets.fromLTRB(10, 5, 10, 5),
    child: LayoutBuilder(builder: (context, constraints) {
      return Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF9A7044), Color(0xFF4C2E1B), Color(0xFF24170F)],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFE6C58A), width: 1.4),
          boxShadow: const [
            BoxShadow(color: Colors.black54, blurRadius: 16, offset: Offset(0, 7)),
            BoxShadow(color: Color(0x55F8DDA8), blurRadius: 2, spreadRadius: 1),
          ],
        ),
        padding: const EdgeInsets.all(6),
        child: Container(
          decoration: BoxDecoration(
            gradient: const RadialGradient(
              center: Alignment(0, -.15),
              radius: 1.2,
              colors: [Color(0xFF16765A), Color(0xFF0B503D), Color(0xFF073426)],
            ),
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: const Color(0xFF6DAA87), width: 1),
            boxShadow: const [
              BoxShadow(color: Colors.black45, blurRadius: 9, offset: Offset(0, 3)),
            ],
          ),
          child: Stack(children: [
            Positioned.fill(child: CustomPaint(painter: _ReferenceBoardGridPainter())),
            Positioned(top: 7, left: 12, child: seat('MERT', 1)),
            Positioned(left: 7, top: 0, bottom: 0, child: Center(
              child: RotatedBox(quarterTurns: 3, child: seat('SENA', 2)),
            )),
            Positioned(right: 7, top: 0, bottom: 0, child: Center(
              child: RotatedBox(quarterTurns: 1, child: seat('EMRE', 3)),
            )),
            Positioned(bottom: 7, left: 0, right: 0, child: Center(child: seat('SEN', 0))),
            Align(
              alignment: Alignment.center,
              child: DragTarget<int>(
                onWillAcceptWithDetails: (details) =>
                    canDiscard && !busy && details.data >= 0 && details.data < sortedHand.length,
                onAcceptWithDetails: (details) => throwTile(sortedHand[details.data]),
                builder: (context, candidates, rejected) => AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: constraints.maxWidth * .62,
                  height: constraints.maxHeight * .70,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: candidates.isNotEmpty
                        ? const Color(0xCC164E3D)
                        : const Color(0x66305243),
                    border: Border.all(
                      color: candidates.isNotEmpty ? gold : const Color(0x668CC5A4),
                      width: candidates.isNotEmpty ? 1.6 : .8,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 9, offset: Offset(0, 3)),
                      BoxShadow(color: Color(0x227FE0AC), blurRadius: 16, spreadRadius: 1),
                    ],
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (candidates.isNotEmpty)
                      const Text('TAŞI BURAYA BIRAK',
                        style: TextStyle(color: gold, fontWeight: FontWeight.w900, fontSize: 9)),
                    if (finished) ...[
                      const Icon(Icons.emoji_events_rounded, color: gold, size: 24),
                      Text((is101 ? round101!.winnerSeat : classic!.winnerSeat) == 0
                          ? 'EL SENİN!' : 'ROBOT KAZANDI',
                        style: const TextStyle(color: Color(0xFFFFE8B7), fontWeight: FontWeight.w900, fontSize: 12)),
                      Text(message, style: const TextStyle(color: Colors.white70, fontSize: 9)),
                      TextButton(
                        onPressed: () { handNo++; newHand(); },
                        child: const Text('YENİ EL'),
                      ),
                    ] else ...[
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(myTurn ? Icons.touch_app_rounded : Icons.hourglass_top_rounded,
                          color: gold, size: 12),
                        const SizedBox(width: 5),
                        Flexible(child: Text(
                          myTurn ? 'SIRA SENDE' : 'SIRA: ${turn + 1}. OYUNCUDA',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFFFE8B7), fontSize: 10,
                            fontWeight: FontWeight.w900, letterSpacing: .8,
                          ),
                        )),
                      ]),
                      const SizedBox(height: 5),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        stockPile(),
                        discardStack(),
                        indicatorTile(),
                      ]),
                      if (is101 && round101!.tableMelds.isNotEmpty)
                        Expanded(child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.only(top: 3),
                          children: [
                            for (var i = 0; i < round101!.tableMelds.length; i++)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 3),
                                child: ChoiceChip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text('PER ${i + 1} · ${round101!.tableMelds[i].tiles.map(tileLabel).join(' ')}'),
                                  selected: selectedTableMeldIndex == i,
                                  onSelected: round101!.openedSeats.contains(0)
                                      ? (_) => setState(() => selectedTableMeldIndex = i) : null,
                                  selectedColor: gold.withValues(alpha: .28),
                                  backgroundColor: const Color(0x663A5948),
                                  labelStyle: const TextStyle(color: Colors.white70, fontSize: 8),
                                ),
                              ),
                          ],
                        ))
                      else
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(message, textAlign: TextAlign.center,
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70, fontSize: 8)),
                        ),
                    ],
                  ]),
                ),
              ),
            ),
            if (busy)
              const Positioned(right: 12, top: 10,
                child: SizedBox(width: 14, height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: gold))),
          ]),
        ),
      );
    }),
  );

  Widget _verticalTableButton(String label, IconData icon, VoidCallback onTap) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 43,
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF173F5B), Color(0xFF071C30)]),
        border: Border.all(color: const Color(0xFF4B8CA3), width: 1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, color: const Color(0xFFFFE2A4), size: 16),
        const SizedBox(height: 5),
        RotatedBox(quarterTurns: 3, child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: .7))),
      ]),
    ),
  );

  String tileLabel(OkeyTile tile) {
    if (tile.isFalseJoker) return '★';
    final color = switch (tile.color) { TileColor.red => 'K', TileColor.blue => 'M', TileColor.black => 'S', TileColor.yellow => 'A', null => '?' };
    return '$color${tile.number ?? ''}';
  }
  void reorderRack(int from, int to) {
    final ids = sortedHand.map((tile) => tile.id).toList();
    if (from < 0 || to < 0 || from >= ids.length || to >= ids.length) return;
    final moved = ids.removeAt(from);
    ids.insert(to, moved);
    setState(() => rackOrder = ids);
  }

  Widget rack() => SizedBox(
    height: is101 ? 132 : 112,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 5),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          image: const DecorationImage(
            image: AssetImage('assets/online_okey/board_wood.png'),
            repeat: ImageRepeat.repeat,
          ),
          border: Border.all(color: const Color(0xFFE8CB91), width: 1.35),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: .62), blurRadius: 16, offset: const Offset(0, 7)),
            BoxShadow(color: gold.withValues(alpha: .18), blurRadius: 12, spreadRadius: 1),
            const BoxShadow(color: Color(0x66FFF0C8), blurRadius: 1, spreadRadius: -1, offset: Offset(0, 1)),
          ],
        ),        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
            child: Row(children: [              const Icon(Icons.person, color: Color(0xFFFFD98E), size: 13),
              const SizedBox(width: 4),
              const Text('SENİN ISTAKAN', style: TextStyle(color: Color(0xFFFFE2A8), fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
              const SizedBox(width: 7),
              Text('${hand.length} TAŞ', style: const TextStyle(color: Colors.white70, fontSize: 8)),
              const Spacer(),
              if (is101) Text(round101!.openedSeats.contains(0) ? 'AÇTIN' : 'AÇILIŞ 101', style: const TextStyle(color: Color(0xFFFFE2A8), fontSize: 8, fontWeight: FontWeight.w800)),
            ]),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 1, 6, 4),
              child: LayoutBuilder(builder: (context, box) {
                final tiles = sortedHand;
                // Keep the 101 hand in exactly two rows, including the
                // temporary 23rd tile after drawing. Split the rows evenly.
                final tilesPerRow = is101
                    ? (tiles.length > 22 ? (tiles.length / 2).ceil() : 11)
                    : 14;
                // Fit every tile in the available landscape width.
                final tileWidth = ((box.maxWidth - 10) / tilesPerRow)
                    .clamp(is101 ? 25.0 : 21.0, is101 ? 43.0 : 42.0)
                    .toDouble();
                final tileHeight = is101
                    ? 43.0
                    : (tileWidth * 1.58).clamp(36.0, 58.0).toDouble();
                return OkeyTwoRowRack<OkeyTile>(
                  items: tiles,
                  itemKey: (tile) => tile.id.toString(),
                  maxPerRow: tilesPerRow,
                  tileWidth: tileWidth,
                  rowHeight: is101 ? 50 : tileHeight + 8,
                  rowGap: 1,
                  onReorder: reorderRack,
                  itemBuilder: (context, tile, index) => TweenAnimationBuilder<double>(
                    key: ValueKey(tile.id),
                    tween: Tween(begin: .96, end: 1),
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutBack,
                    builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
                    child: face(
                      tile,
                      width: tileWidth,
                      height: tileHeight,
                      selected: selected.contains(tile.id) || draftedTileIds.contains(tile.id),
                    ),
                  ),
                );
              }),
            ),
          ),
        ]),
      ),
    ),
  );

  Widget face(OkeyTile tile, {double width = 38, double? height, bool compact = false, bool selected = false}) {
    return OkeyTileFace(
      number: tile.number,
      color: tileColor(tile),
      isFalseJoker: tile.isFalseJoker,
      selected: selected,
      width: compact ? 36 : width,
      height: compact ? 52 : height ?? 58,
      onTap: () => tapTile(tile),
    );
  }

  Widget actions() {
    final canOpen = is101 && drafts.isNotEmpty &&
        round101!.phase == Okey101TurnPhase.action;
    final canLayoff = is101 && round101!.openedSeats.contains(0) &&
        selectedTableMeldIndex != null && selected.isNotEmpty && canDiscard;
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF102A22), Color(0xFF06140F)],
        ),
        border: Border(top: BorderSide(color: gold.withValues(alpha: .28))),
      ),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (is101) ...[
          actionButton('PER EKLE', Icons.add_circle_outline,
            round101!.phase == Okey101TurnPhase.action && selected.length >= 3 ? addMeld : null,
            soft: true),
          const SizedBox(width: 5),
          actionButton('101 AÇ', Icons.auto_awesome, canOpen ? openMelds : null),
          if (round101!.openedSeats.contains(0)) ...[
            const SizedBox(width: 5),
            actionButton('PERE EKLE', Icons.playlist_add,
              canLayoff ? extendSelectedMeld : null, soft: true),
          ],
        ],
        const SizedBox(width: 5),
        actionButton('TAŞI AT', Icons.north_east_rounded,
          canDiscard && selected.length == 1 ? discardSelectedTile : null),
        const SizedBox(width: 5),
        actionButton('SIRALA', Icons.sort_rounded,
          busy || finished ? null : () => setState(() {
            rackOrder.clear();
            message = 'Taşlar renge ve sayıya göre sıralandı.';
          }), soft: true),
      ]),
    );
  }

  Widget actionButton(String label, IconData icon, VoidCallback? onPressed, {bool soft = false}) => SizedBox(
    height: 33,
    child: FilledButton.tonal(
      onPressed: busy || finished ? null : onPressed,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        backgroundColor: soft ? Colors.white.withValues(alpha: .07) : gold,
        foregroundColor: soft ? Colors.white70 : bg,
        disabledBackgroundColor: Colors.white.withValues(alpha: .035),
        disabledForegroundColor: Colors.white24,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: soft ? Colors.white12 : gold),
        ),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13), const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 8, letterSpacing: .3, fontWeight: FontWeight.w900)),
      ]),
    ),
  );

  Widget pill(String label, IconData icon) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .045), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white12)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 11, color: gold), const SizedBox(width: 4), Text(label, style: const TextStyle(color: Colors.white70, fontSize: 8, fontWeight: FontWeight.w800, letterSpacing: .6))]));
}
class _ReferenceBoardGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ring = Paint()
      ..color = const Color(0xFFB5E4C8).withValues(alpha: .075)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final factor in [.48, .68, .88]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: center,
          width: size.width * factor,
          height: size.height * factor,
        ),
        ring,
      );
    }
    final dots = Paint()..color = const Color(0xFFB5E4C8).withValues(alpha: .12);
    for (double x = 18; x < size.width; x += 30) {
      for (double y = 14; y < size.height; y += 26) {
        canvas.drawCircle(Offset(x, y), .7, dots);
      }
    }
    final watermark = TextPainter(
      text: const TextSpan(
        text: '101',
        style: TextStyle(
          color: Color(0x16D7F2DF),
          fontSize: 42,
          fontWeight: FontWeight.w900,
          letterSpacing: 8,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    watermark.paint(canvas, Offset(
      (size.width - watermark.width) / 2,
      (size.height - watermark.height) / 2,
    ));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
