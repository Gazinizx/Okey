part of 'main.dart';

// One-shot motion only. The table and its hit targets stay in place.
class _Arrival extends StatelessWidget {
  const _Arrival(this.child, {super.key, this.dx = 0, this.dy = 16});
  final Widget child;
  final double dx, dy;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 390),
        curve: Curves.easeOutCubic,
        tween: Tween(begin: 0, end: 1),
        child: RepaintBoundary(child: child),
        builder: (_, v, child) => Transform.translate(
            offset: Offset(dx, dy) * (1 - v),
            child: Opacity(opacity: v, child: child)));
  }
}

class _Orbit extends CustomPainter {
  const _Orbit();
  @override
  bool shouldRepaint(_Orbit old) => false;
  @override
  void paint(Canvas c, Size size) {
    c.translate(size.width / 2, size.height / 2);
    final p = Paint()..style = PaintingStyle.stroke;
    for (final radius in [103.0, 112.0, 137.0]) {
      c.drawCircle(Offset.zero, radius,
          p..color = gold.withAlpha(radius == 112 ? 105 : 44));
    }
    for (int i = 0; i < 72; i++) {
      c.rotate(pi / 36);
      c.drawLine(const Offset(0, 116), Offset(0, i % 6 == 0 ? 130 : 120),
          p..color = gold.withAlpha(i % 6 == 0 ? 160 : 65));
    }
    for (final x in [-137.0, 137.0]) {
      c.drawPath(
          Path()
            ..moveTo(x - 7, 0)
            ..lineTo(x, -12)
            ..lineTo(x + 7, 0)
            ..lineTo(x, 12)
            ..close(),
          p
            ..style = PaintingStyle.fill
            ..color = gold);
    }
  }
}

class _Gleam extends CustomPainter {
  final double t;
  const _Gleam(this.t);
  @override
  bool shouldRepaint(_Gleam old) => t != old.t;
  @override
  void paint(Canvas c, Size s) {
    final x = (s.width + 160) * t - 80;
    final r = Rect.fromLTWH(x - 40, 0, 80, s.height);
    c.skew(-.36, 0);
    c.drawRect(
        r,
        Paint()
          ..shader = const LinearGradient(colors: [
            Colors.transparent,
            Color(0x92ffffff),
            Colors.transparent
          ]).createShader(r));
  }
}

extension Lounge on _GameState {
  Widget loungeBrand() => _Arrival(
      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        SizedBox(
            height: 48,
            child: Center(
                child: GestureDetector(
                    onTap: widget.profile,
                    child: Container(
                        padding: const EdgeInsets.fromLTRB(5, 4, 14, 4),
                        decoration: well(radius: 25),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          face(widget.player.avatar, 34),
                          const SizedBox(width: 9),
                          ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 178),
                              child: fit(widget.player.name, 16)),
                          if (widget.profile != null) ...[
                            const SizedBox(width: 12),
                            const Icon(Icons.settings_outlined,
                                color: gold, size: 18)
                          ]
                        ]))))),
        SizedBox(
            height: 244,
            child: Stack(alignment: Alignment.center, children: [
              const Positioned(
                  top: 0,
                  width: 320,
                  height: 204,
                  child:
                      RepaintBoundary(child: CustomPaint(painter: _Orbit()))),
              const Positioned(
                  top: 6,
                  width: 316,
                  height: 228,
                  child: FittedBox(child: Brand()))
            ])),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (int i = 0; i < 3; i++)
            Tooltip(
                message: themeNames[i],
                child: GestureDetector(
                    onTap: () => changeStyle(i),
                    behavior: HitTestBehavior.opaque,
                    child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: i == style ? 61 : 38,
                        height: 34,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                            gradient: LinearGradient(
                                colors: themes[i].take(2).toList()),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                                color: i == style ? gold : Colors.white30,
                                width: 1.5)),
                        child: i == style
                            ? const Icon(Icons.check_rounded,
                                color: gold, size: 21)
                            : null)))
        ]),
        const SizedBox(height: 6),
        fit('${themeNames[style]} masa', 14, Colors.white70)
      ]),
      dx: -24,
      dy: 0);

  Widget playButton(String title) => Semantics(
      button: true,
      child: GestureDetector(
          onTap: start,
          child: Container(
              height: 58,
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(17),
                  border:
                      Border.all(color: const Color(0xffffedb2), width: 1.6),
                  gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xffffebaa),
                        Color(0xffffc760),
                        Color(0xffef9f32)
                      ]),
                  boxShadow: const [
                    BoxShadow(offset: Offset(0, 4), color: Color(0xff9c581a)),
                    BoxShadow(blurRadius: 18, color: Color(0x38ffb540))
                  ]),
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(alignment: Alignment.center, children: [
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.play_circle_fill_rounded,
                          color: Color(0xff402510), size: 32),
                      const SizedBox(width: 10),
                      Flexible(child: fit(title, 23, const Color(0xff402510)))
                    ]),
                    if (!MediaQuery.disableAnimationsOf(context))
                      Positioned.fill(
                          child: IgnorePointer(
                              child: RepaintBoundary(
                                  child: TweenAnimationBuilder<double>(
                                      duration:
                                          const Duration(milliseconds: 1050),
                                      curve: const Interval(.35, 1,
                                          curve: Curves.easeInOut),
                                      tween: Tween(begin: 0, end: 1),
                                      builder: (_, v, __) =>
                                          CustomPaint(painter: _Gleam(v))))))
                  ])))));

  Widget modes() => Container(
      height: 46,
      padding: const EdgeInsets.all(3),
      decoration: well(radius: 14),
      child: Row(children: [
        for (final m in [
          ('Botlarla oyna', !online, false, false),
          ('Çok oyunculu', online && randomTable, true, true),
          (
            unread > 0 ? 'Arkadaşlarla  •  $unread' : 'Arkadaşlarla',
            online && !randomTable,
            true,
            false
          )
        ])
          Expanded(
              child: GestureDetector(
                  onTap: () => switchMode(m.$3, m.$4),
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(11),
                          color: m.$2
                              ? const Color(0xff22665e)
                              : Colors.transparent,
                          border: Border.all(
                              color: m.$2 ? _mint : Colors.transparent)),
                      child: fit(m.$1, 15, m.$2 ? Colors.white : _muted))))
      ]));
}

enum _Finish { win, loss, draw, refund, held }

class _Finale extends StatefulWidget {
  const _Finale(this.kind, this.child);
  final _Finish kind;
  final Widget child;
  @override
  State<_Finale> createState() => _FinaleState();
}

class _FinaleState extends State<_Finale> with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1750));
  bool started = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      clock.value = 1;
    } else if (!started) {
      clock.forward();
    }
    started = true;
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
      color: const Color(0xff06121f),
      child: Stack(fit: StackFit.expand, children: [
        Positioned.fill(
            child: SafeArea(
                child: RepaintBoundary(
                    child: StaticArt(_Spotlight(widget.kind))))),
        SafeArea(
            child: IgnorePointer(
                child: CustomPaint(painter: _Celebration(clock, widget.kind)))),
        boardFit(RepaintBoundary(child: widget.child))
      ]));
}

class _Spotlight extends CustomPainter {
  final _Finish kind;
  const _Spotlight(this.kind);
  @override
  bool shouldRepaint(_Spotlight old) => old.kind != kind;
  @override
  void paint(Canvas c, Size s) {
    final rect = Offset.zero & s;
    final tint = kind == _Finish.win
        ? const Color(0xff865226)
        : kind == _Finish.loss
            ? const Color(0xff204c77)
            : const Color(0xff126456);
    c.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                tint,
                const Color(0xff0b2134),
                const Color(0xff030916)
              ]).createShader(rect));
    c.save();
    c.translate(s.width / 2, s.height * .35);
    final length = s.longestSide;
    final p = Paint()..color = const Color(0x09ffe7ad);
    final ray = Path()
      ..moveTo(0, 0)
      ..lineTo(-length * .045, -length)
      ..lineTo(length * .045, -length)
      ..close();
    for (int i = 0; i < 24; i++) {
      c.rotate(pi / 12);
      c.drawPath(ray, p);
    }
    for (int i = 0; i < 100; i++) {
      c.drawCircle(
          Offset(((i * 37 % 101) / 100 - .5) * s.width,
              ((i * 17 % 107) / 106 - .35) * s.height),
          s.shortestSide * (.0007 + (i % 4) * .0004),
          p..color = gold.withAlpha(30 + i % 70));
    }
    c.restore();
    final accent = kind == _Finish.win
        ? gold
        : kind == _Finish.loss
            ? const Color(0xff9fcaff)
            : kind == _Finish.held
                ? gold
                : _mint;
    final scale = min(s.width / 820, s.height / 400);
    c.translate(s.width / 2, s.height / 2);
    c.scale(scale);
    final panel = BoxDecoration(
        border: Border.all(color: accent.withAlpha(155), width: 1.5),
        borderRadius: BorderRadius.circular(32),
        gradient: RadialGradient(
            center: const Alignment(0, -.72),
            radius: 1.2,
            colors: [
              Color.lerp(const Color(0xff0c1e31), accent, .26)!,
              const Color(0xff0c2232),
              const Color(0xff06121f)
            ]),
        boxShadow: const [
          BoxShadow(
              color: Colors.black54, blurRadius: 10, offset: Offset(0, 10))
        ]).createBoxPainter();
    panel.paint(c, const Offset(-248, -175),
        const ImageConfiguration(size: Size(496, 350)));
    panel.dispose();
  }
}

class _Medal extends StatelessWidget {
  final Widget child;
  final _Finish kind;
  const _Medal(this.kind, this.child);
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 690),
        tween: Tween(begin: 0, end: 1),
        child: RepaintBoundary(child: child),
        builder: (_, t, child) {
          final k =
              (kind == _Finish.win ? Curves.easeOutBack : Curves.easeOutCubic)
                  .transform(t);
          return Transform.translate(
              offset: Offset(0, (1 - k) * (kind == _Finish.loss ? -40 : 16)),
              child: Transform.rotate(
                  angle: (1 - k) * (kind == _Finish.win ? -.42 : .16),
                  child: Transform.scale(scale: .35 + .65 * k, child: child)));
        });
  }
}

class _Celebration extends CustomPainter {
  final Animation<double> clock;
  final _Finish kind;
  _Celebration(this.clock, this.kind) : super(repaint: clock);
  @override
  bool shouldRepaint(_Celebration old) =>
      old.kind != kind || old.clock != clock;
  @override
  void paint(Canvas c, Size s) {
    final t = clock.value;
    final win = kind == _Finish.win;
    final tint = win
        ? gold
        : kind == _Finish.loss
            ? const Color(0xff90bfff)
            : _mint;
    final scale = s.shortestSide / 400;
    final p = Paint();
    final gap = min(s.width / 820, s.height / 400) * 248;
    c.translate(s.width / 2, s.height * .35);
    if (t >= 1) return;
    const palette = [
      gold,
      Color(0xffefac45),
      _mint,
      Color(0xffff8577),
      Colors.white
    ];
    for (int i = 0; i < (win ? 76 : 28); i++) {
      final life = (t - (i % 9) * .023) / .81;
      if (life <= 0 || life >= 1) continue;
      final dx = (i.isEven ? 1 : -1) *
          (s.width * (.19 + (i * 31 % 47) / 100) * sin(life * 1.93));
      if (dx.abs() < gap + scale * 7) continue;
      final y = win
          ? s.height * (1.42 * life * life - (.6 + (i * 13 % 83) / 100) * life)
          : s.height * (.65 - life) * (i % 3 == 1 ? 1.0 : .7);
      c.save();
      c.translate(dx, y);
      c.rotate(i + life * 7);
      p.color = (win ? palette[i % palette.length] : tint)
          .withAlpha((sin(life * pi) * 225).round());
      if (win) {
        c.drawRect(
            Rect.fromCenter(
                center: Offset.zero,
                width: scale * (2 + 4 * cos(life * 13 + i).abs()),
                height: scale * 10),
            p);
      } else {
        c.drawCircle(Offset.zero, scale * (1 + i % 3), p);
      }
      c.restore();
    }
  }
}

class _Laurel extends CustomPainter {
  final Color accent;
  const _Laurel(this.accent);
  @override
  bool shouldRepaint(_Laurel old) => old.accent != accent;
  @override
  void paint(Canvas c, Size s) {
    c.translate(s.width / 2, s.height / 2);
    for (final d in [-1.0, 1.0]) {
      c.save();
      c.scale(d, 1);
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..color = accent
        ..strokeWidth = 1.5;
      c.drawPath(
          Path()
            ..moveTo(23, 48)
            ..quadraticBezierTo(89, 33, 67, -32),
          p);
      for (int i = 0; i < 8; i++) {
        final t = i / 8;
        c.save();
        c.translate(23 + 132 * t - 88 * t * t, 48 - 30 * t - 50 * t * t);
        c.rotate(.8 - t * 1.15);
        p.style = PaintingStyle.fill;
        for (final a in [-.6, .6]) {
          c.save();
          c.rotate(a);
          c.drawPath(
              Path()
                ..moveTo(0, 0)
                ..quadraticBezierTo(-7, -8, 0, -17)
                ..quadraticBezierTo(6, -9, 0, 0),
              p);
          c.restore();
        }
        c.restore();
      }
      c.restore();
    }
  }
}

extension MatchResult on _GameState {
  void replayOffline() {
    if (online || board?['winner'] == null || busy) return;
    epoch++;
    resetRack();
    board = null;
    start();
  }

  void showResults() {
    if (online && wallet['v'] == 2) {
      scoresSheet();
      return;
    }
    showDialog<void>(
        context: context,
        builder: (ctx) =>
            SimpleDialog(title: const Text('El puanları'), children: [
              for (int seat = 0; seat < 4; seat++)
                ListTile(
                    title: Text(name(seat)),
                    trailing: Text(s['scores'][seat].toString()))
            ]));
  }

  Widget finale() {
    final int winner = s['winner'];
    final club = online && wallet['v'] == 2;
    final won = online && wallet['winners'] != null
        ? wallet['winners'].contains(p)
        : winner == p;
    final kind = online && wallet['held'] == true
        ? _Finish.held
        : winner < 0
            ? online
                ? _Finish.refund
                : _Finish.draw
            : won
                ? _Finish.win
                : _Finish.loss;
    final (title, icon, accent, detail) = switch (kind) {
      _Finish.win => (
          'Kazandın',
          Icons.emoji_events_rounded,
          gold,
          online
              ? '+${wallet["payout"] ?? wallet["prize"] ?? 0} çip'
              : '+75 jeton'
        ),
      _Finish.loss => (
          'Kaybettin',
          Icons.shield_rounded,
          const Color(0xff9fcaff),
          online ? '−$entry çip' : '−$lostCoins jeton'
        ),
      _Finish.draw => (
          'Berabere',
          Icons.handshake_rounded,
          _mint,
          'Jetonlar değişmedi'
        ),
      _Finish.refund => (
          'Çipler iade edildi',
          Icons.currency_exchange_rounded,
          _mint,
          'Giriş bedeli hesabına döndü'
        ),
      _Finish.held => (
          'Sonuç incelemede',
          Icons.hourglass_top_rounded,
          gold,
          'Ödül yönetici onayını bekliyor'
        )
    };
    final scores = club ? wallet['scores'] : s['scores'];
    final team = club && wallet['options']?['teams'] == true;
    final caption = kind == _Finish.loss
        ? (team ? 'Rakip takım kazandı' : '${name(winner)} kazandı')
        : kind == _Finish.win && team
            ? 'Takımın kazandı'
            : classic
                ? 'Klasik Okey'
                : '101 Okey';
    final hasPoints = club || s['scores'] != null;
    return _Finale(
        kind,
        Center(
            child: Container(
                width: 496,
                height: 350,
                child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 13),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          SizedBox(
                              height: 108,
                              width: 200,
                              child: _Medal(
                                  kind,
                                  CustomPaint(
                                      painter: _Laurel(accent),
                                      child: Center(
                                          child: Container(
                                              width: 96,
                                              height: 96,
                                              decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                      color: accent, width: 2),
                                                  gradient: LinearGradient(
                                                      begin:
                                                          Alignment.topCenter,
                                                      end: Alignment
                                                          .bottomCenter,
                                                      colors: [
                                                        accent.withAlpha(96),
                                                        ink
                                                      ]),
                                                  boxShadow: [
                                                    BoxShadow(
                                                        color: accent
                                                            .withAlpha(50),
                                                        blurRadius: 10)
                                                  ]),
                                              child: Icon(icon,
                                                  size: 67,
                                                  color: accent,
                                                  shadows: const [
                                                    Shadow(
                                                        color: Colors.black54,
                                                        offset: Offset(0, 3))
                                                  ])))))),
                          SizedBox(
                              height: 20,
                              child: fit(caption, 16, Colors.white70)),
                          SizedBox(
                              height: 49,
                              child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(title,
                                      style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 42,
                                          height: 1.1,
                                          letterSpacing: -.9,
                                          color: accent)))),
                          SizedBox(
                            height: 40,
                            child: _Arrival(FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Container(
                                    decoration: well(radius: 22),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 18, vertical: 6),
                                    child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.monetization_on_rounded,
                                              size: 22, color: accent),
                                          const SizedBox(width: 6),
                                          fit(detail, 19),
                                          if (scores != null &&
                                              winner >= 0 &&
                                              kind != _Finish.held) ...[
                                            const SizedBox(width: 14),
                                            fit('·   ${scores[p]} puan', 16,
                                                Colors.white70)
                                          ]
                                        ])))),
                          ),
                          if (resultError.isNotEmpty)
                            SizedBox(
                                height: 19, child: fit(resultError, 13, gold)),
                          const Divider(color: Colors.white12, height: 10),
                          SizedBox(
                              height: 50,
                              child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Expanded(
                                        child: TextButton(
                                            onPressed: leave,
                                            child: fit('Lobi', 17))),
                                    if (hasPoints)
                                      Expanded(
                                          child: TextButton(
                                              onPressed: showResults,
                                              child: fit(
                                                  club ? 'Sonuçlar' : 'Puanlar',
                                                  16))),
                                    if (!online || club)
                                      Expanded(
                                          flex: 2,
                                          child: primary(
                                              'Tekrar oyna',
                                              online
                                                  ? () => clubAction('again')
                                                  : replayOffline,
                                              icon: Icons.replay_rounded))
                                  ]))
                        ])))));
  }
}
