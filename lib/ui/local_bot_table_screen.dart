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
  final List<List<OkeyTile>> drafts = [];
  bool busy = false, finished = false;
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
    selected.clear(); drafts.clear(); finished = false; busy = false;
    message = 'Sen dağıtıcısın. İlk taşı at.';
    setState(() {});
  }

  Future<void> draw({bool fromDiscard = false}) async {
    if (!canDraw || busy) return;
    setState(() { busy = true; message = fromDiscard ? 'Yerden taş aldın.' : 'Ortadan taş çektin.'; });
    await Future<void>.delayed(const Duration(milliseconds: 180));
    if (is101) {
      round101 = fromDiscard ? round101!.drawFromDiscard() : round101!.drawFromWall();
    } else {
      classic = fromDiscard ? classic!.drawFromDiscard() : classic!.drawFromWall();
    }
    if (mounted) setState(() => busy = false);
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

  Future<void> botsPlay() async {
    for (var seat = 1; seat < 4 && !finished; seat++) {
      if (turn != seat) break;
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      final takeDiscard = discards.isNotEmpty && rng.nextInt(4) == 0;
      if (is101) {
        round101 = takeDiscard ? round101!.drawFromDiscard() : round101!.drawFromWall();
        final tiles = round101!.hands[seat];
        round101 = round101!.discard(tiles[rng.nextInt(tiles.length)]);
        finished = round101!.phase == Okey101TurnPhase.finished;
      } else {
        classic = takeDiscard ? classic!.drawFromDiscard() : classic!.drawFromWall();
        final tiles = classic!.hands[seat];
        classic = classic!.discard(tiles[rng.nextInt(tiles.length)], joker: joker);
        finished = classic!.phase == ClassicTurnPhase.finished;
      }
      if (mounted) setState(() => message = finished ? 'Robot ' + seat.toString() + ' eli bitirdi.' : 'Robot ' + seat.toString() + ' hamlesini yaptı.');
    }
    if (!finished && mounted) setState(() => message = 'Sıra sende. Taş çek.');
  }

  void tapTile(OkeyTile tile) {
    if (!myTurn || busy) return;
    if (!is101 && canDiscard) { throwTile(tile); return; }
    setState(() { if (!selected.add(tile.id)) selected.remove(tile.id); });
  }

  void addMeld() {
    final tiles = hand.where((t) => selected.contains(t.id)).toList();
    if (tiles.length < 3) { setState(() => message = 'Per için en az 3 taş seç.'); return; }
    setState(() { drafts.add(tiles); selected.clear(); message = 'Per hazırlandı. Diğer perleri de ekleyebilirsin.'; });
  }

  void openMelds() {
    try {
      round101 = round101!.layMelds(melds: drafts.map((tiles) => Okey101Meld(tiles: tiles)).toList(), joker: joker);
      setState(() { drafts.clear(); selected.clear(); message = 'Perlerin açıldı. Şimdi bir taş at.'; });
    } catch (e) { setState(() => message = e.toString().replaceFirst('ArgumentError: ', '')); }
  }

  List<OkeyTile> get sortedHand {
    final tiles = hand.toList();
    tiles.sort((a, b) {
      if (a.isFalseJoker != b.isFalseJoker) return a.isFalseJoker ? 1 : -1;
      final c = (a.color?.index ?? 4).compareTo(b.color?.index ?? 4);
      return c != 0 ? c : (a.number ?? 0).compareTo(b.number ?? 0);
    });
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
      child: Column(children: [header(), opponents(), Expanded(child: table()), rack(), actions()]),
    )));
  }

  Widget header() => SizedBox(height: 35, child: Row(children: [
    IconButton(visualDensity: VisualDensity.compact, onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, size: 18, color: muted)),
    Text(is101 ? '101 OKEY' : 'KLASİK OKEY', style: const TextStyle(color: gold, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 2)),
    const Spacer(), pill('ROBOT MASASI', Icons.smart_toy_outlined), const SizedBox(width: 8), pill('EL ' + handNo.toString(), Icons.layers_outlined), const SizedBox(width: 10),
  ]));

  Widget opponents() => const SizedBox(height: 0);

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
    padding: const EdgeInsets.fromLTRB(13, 0, 13, 5),
    child: Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(150),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFE7D09D), Color(0xFF8C653A), Color(0xFF39291B)]),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: .58), blurRadius: 26, offset: const Offset(0, 12)),
          BoxShadow(color: gold.withValues(alpha: .15), blurRadius: 22, spreadRadius: 1),
        ],
      ),
      padding: const EdgeInsets.all(5),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(145),
          border: Border.all(color: const Color(0xFFFFE9B7).withValues(alpha: .72)),
          gradient: const RadialGradient(center: Alignment(-.15, -.35), radius: 1.1, colors: [Color(0xFF237A58), Color(0xFF10513B), Color(0xFF082E23)]),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .38), blurRadius: 14, spreadRadius: 2, offset: const Offset(0, 4))],
        ),
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(9),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(140),
                  border: Border.all(color: gold.withValues(alpha: .22)),
                ),
              ),
            ),
          ),
          Positioned(top: 12, left: 28, child: _tableMark()),
          Positioned(top: 12, right: 28, child: _tableMark()),
          Positioned(bottom: 12, left: 28, child: _tableMark()),
          Positioned(bottom: 12, right: 28, child: _tableMark()),
          Positioned(top: 3, left: 0, right: 0, child: Center(child: seat('MERT', 1))),
          Positioned(left: 3, top: 0, bottom: 0, child: Center(child: seat('SENA', 2))),
          Positioned(right: 3, top: 0, bottom: 0, child: Center(child: seat('EMRE', 3))),
          Positioned(bottom: 3, left: 0, right: 0, child: Center(child: seat('SEN', 0))),
          Column(mainAxisSize: MainAxisSize.min, children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: SlideTransition(position: Tween<Offset>(begin: const Offset(0, .15), end: Offset.zero).animate(animation), child: child)),
              child: Container(
                key: ValueKey(message),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: .22), borderRadius: BorderRadius.circular(22), border: Border.all(color: Colors.white.withValues(alpha: .13))),
                child: Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 9),
            Row(mainAxisSize: MainAxisSize.min, children: [
              _centerStack('GÖSTERGE', face(deal!.indicator, compact: true)),
              const SizedBox(width: 13),
              _centerStack('SON TAŞ', Container(width: 42, height: 58, decoration: BoxDecoration(color: const Color(0xFF082D23), borderRadius: BorderRadius.circular(8), border: Border.all(color: gold.withValues(alpha: .55)), boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 7, offset: Offset(0, 3))]), child: Center(child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: FadeTransition(opacity: animation, child: child)),
                child: discards.isEmpty
                    ? const Icon(Icons.layers_rounded, color: Colors.white30, key: ValueKey('empty-discard'))
                    : KeyedSubtree(key: ValueKey(discards.last.id), child: face(discards.last, compact: true)),
              )))),
              const SizedBox(width: 13),
              _centerStack(
                'KALAN',
                Container(
                  width: 42, height: 58,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF345E4A), Color(0xFF102D21)]),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white24),
                    boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 7, offset: Offset(0, 3))],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.style_rounded, color: gold, size: 17),
                      Text(wall.toString(), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 7),
            Text('✦  ' + joker.color.name.toUpperCase() + ' ' + joker.number.toString() + '  •  OKEY  ✦', style: const TextStyle(color: Color(0xFFF0D99B), fontSize: 8, letterSpacing: 1.4, fontWeight: FontWeight.w900)),
            if (is101 && round101!.tableMelds.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text('MASADA ' + round101!.tableMelds.length.toString() + ' PER', style: const TextStyle(color: Colors.white70, fontSize: 7, letterSpacing: 1))),
          ]),
          if (busy) const Positioned(right: 25, top: 15, child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: gold))),
          if (finished) Center(child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF263B2D), Color(0xFF0B1711)]), borderRadius: BorderRadius.circular(17), border: Border.all(color: gold), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .55), blurRadius: 18)]),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.emoji_events_rounded, color: gold, size: 27),
              const SizedBox(height: 3),
              Text((is101 ? round101!.winnerSeat : classic!.winnerSeat) == 0 ? 'EL SENİN!' : 'ROBOT KAZANDI', style: const TextStyle(color: gold, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
              const SizedBox(height: 7),
              FilledButton(onPressed: () { handNo++; newHand(); }, child: const Text('YENİ EL')),
            ]),
          )),
        ]),
      ),
    ),
  );

  Widget _tableMark() => Container(width: 5, height: 5, decoration: BoxDecoration(color: gold.withValues(alpha: .55), shape: BoxShape.circle, boxShadow: [BoxShadow(color: gold.withValues(alpha: .25), blurRadius: 4)]));

  Widget _centerStack(String label, Widget child) => Column(mainAxisSize: MainAxisSize.min, children: [
    Text(label, style: const TextStyle(color: Colors.white54, fontSize: 7, letterSpacing: 1.2, fontWeight: FontWeight.w900)),
    const SizedBox(height: 4),
    child,
  ]);
  Widget rack() => SizedBox(
    height: 106,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 5),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF9A7044), Color(0xFF5A3822), Color(0xFF2D1B13)],
          ),
          border: Border.all(color: const Color(0xFFD7B77B), width: 1.2),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: .55), blurRadius: 9, offset: const Offset(0, 4)),
            BoxShadow(color: gold.withValues(alpha: .12), blurRadius: 8, spreadRadius: 1),
          ],
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
              child: Row(children: [
                const Icon(Icons.person, color: Color(0xFFFFD98E), size: 13),
                const SizedBox(width: 4),
                const Text('SENİN ISTAKAN', style: TextStyle(color: Color(0xFFFFE2A8), fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
                const SizedBox(width: 7),
                Text(hand.length.toString() + ' TAŞ', style: const TextStyle(color: Colors.white70, fontSize: 8)),
                const Spacer(),
                if (is101) Text(round101!.openedSeats.contains(0) ? 'AÇTIN' : 'AÇILIŞ 101', style: const TextStyle(color: Color(0xFFFFE2A8), fontSize: 8, fontWeight: FontWeight.w800)),
              ]),
            ),
            Expanded(
              child: LayoutBuilder(builder: (context, box) {
                final count = sortedHand.length;
                final available = box.maxWidth - 20;
                final tileWidth = ((available - (count - 1) * 2) / count).clamp(27.0, 47.0).toDouble();
                return Container(
                  margin: const EdgeInsets.fromLTRB(7, 1, 7, 5),
                  padding: const EdgeInsets.fromLTRB(5, 3, 5, 3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF321F16), Color(0xFF704B2E), Color(0xFF3B2519)],
                    ),
                    border: Border.all(color: const Color(0xFFC69A5C).withValues(alpha: .8)),
                    boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 2))],
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: sortedHand.map((tile) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey(tile.id),
                          tween: Tween(begin: .78, end: 1),
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutBack,
                          builder: (context, scale, child) => Transform.translate(
                            offset: Offset(0, (1 - scale) * 16),
                            child: Opacity(opacity: scale.clamp(0.0, 1.0).toDouble(), child: Transform.scale(scale: scale, child: child)),
                          ),
                          child: GestureDetector(
                            onTap: () => tapTile(tile),
                            child: face(tile, width: tileWidth, selected: selected.contains(tile.id)),
                          ),
                        ),
                      )).toList(),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    ),
  );

  Widget face(OkeyTile tile, {double width = 38, bool compact = false, bool selected = false}) {
    final color = tileColor(tile);
    return AnimatedContainer(duration: const Duration(milliseconds: 140), margin: EdgeInsets.only(bottom: selected ? 7 : 0),
      width: compact ? 36 : width, height: compact ? 52 : 63,
      decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFFEF8), Color(0xFFE9E1CF)]), borderRadius: BorderRadius.circular(7), border: Border.all(color: selected ? gold : const Color(0xFFB7AA8F), width: selected ? 2 : 1), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 4, offset: const Offset(0, 2)), if (selected) const BoxShadow(color: gold, blurRadius: 8)]),
      child: Center(child: Text(tile.isFalseJoker ? '★' : tile.number.toString(), style: TextStyle(color: color, fontSize: compact ? 19 : 21, fontWeight: FontWeight.w900))),
    );
  }

  Widget actions() => Container(height: 42, padding: const EdgeInsets.fromLTRB(10, 2, 10, 5), decoration: BoxDecoration(color: Colors.black.withValues(alpha: .24), border: const Border(top: BorderSide(color: Colors.white10))), child: Row(children: [
    actionButton('ORTADAN ÇEK', Icons.layers, canDraw && wall > 0 ? () => draw() : null),
    const SizedBox(width: 5), actionButton('YERDEN ÇEK', Icons.file_download, canDraw && discards.isNotEmpty ? () => draw(fromDiscard: true) : null, soft: true),
    if (is101) ...[
      const SizedBox(width: 5), actionButton('PER EKLE', Icons.add_circle_outline, round101!.phase == Okey101TurnPhase.action && selected.length >= 3 ? addMeld : null, soft: true),
      const SizedBox(width: 5), actionButton('101 AÇ', Icons.auto_awesome, drafts.isNotEmpty && round101!.phase == Okey101TurnPhase.action ? openMelds : null),
      const SizedBox(width: 5), actionButton('SEÇİLİ TAŞI AT', Icons.north_east, canDiscard && selected.length == 1 ? () => throwTile(hand.firstWhere((t) => t.id == selected.first)) : null, soft: true),
    ],
    const Spacer(), if (is101 && drafts.isNotEmpty) Text(drafts.length.toString() + ' PER HAZIR', style: const TextStyle(color: gold, fontSize: 8, fontWeight: FontWeight.w900)),
    if (busy) const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))),
  ]));

  Widget actionButton(String label, IconData icon, VoidCallback? onPressed, {bool soft = false}) => SizedBox(height: 33, child: FilledButton.tonal(
    onPressed: busy || finished ? null : onPressed,
    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10), backgroundColor: soft ? Colors.white.withValues(alpha: .07) : gold, foregroundColor: soft ? Colors.white70 : bg, disabledBackgroundColor: Colors.white.withValues(alpha: .035), disabledForegroundColor: Colors.white24, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: soft ? Colors.white12 : gold))),
    child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 13), const SizedBox(width: 4), Text(label, style: const TextStyle(fontSize: 8, letterSpacing: .3, fontWeight: FontWeight.w900))]),
  ));

  Widget pill(String label, IconData icon) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .045), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white12)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 11, color: gold), const SizedBox(width: 4), Text(label, style: const TextStyle(color: Colors.white70, fontSize: 8, fontWeight: FontWeight.w800, letterSpacing: .6))]));
}
