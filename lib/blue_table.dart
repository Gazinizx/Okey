part of 'main.dart';

class _Lines extends CustomPainter {
  final int columns, rows, section;
  const _Lines(this.columns, this.rows, this.section);
  @override
  bool shouldRepaint(_Lines old) =>
      columns != old.columns || rows != old.rows || section != old.section;
  @override
  void paint(Canvas c, Size s) {
    final pen = Paint()..strokeWidth = .8;
    for (int i = 1; i < columns; i++) {
      pen.color = i % section == 0 ? Colors.white54 : Colors.white12;
      final x = s.width * i / columns;
      c.drawLine(Offset(x, 0), Offset(x, s.height), pen);
    }
    pen.color = Colors.white12;
    for (int i = 1; i < rows; i++) {
      final y = s.height * i / rows;
      c.drawLine(Offset(0, y), Offset(s.width, y), pen);
    }
  }
}

extension Sapphire on _GameState {
  Widget at(double x, double y, double w, double h, Widget child) =>
      Positioned(left: x, top: y, width: w, height: h, child: child);
  BoxDecoration panel({bool active = false, bool keycap = false}) =>
      BoxDecoration(
          borderRadius: BorderRadius.circular(keycap ? 10 : 6),
          border: Border.all(
              color: active ? const Color(0xffc5f138) : Colors.white24,
              width: active ? 2 : 1),
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: active
                  ? const [Color(0xff586728), Color(0xff232f1d)]
                  : keycap
                      ? const [
                          Color(0xff496aa9),
                          Color(0xff263761),
                          Color(0xff101c3e)
                        ]
                      : const [Color(0xff101527), Color(0xff242c40)]),
          boxShadow: const [
            BoxShadow(
                color: Colors.black54, offset: Offset(0, 2), blurRadius: 3)
          ]);
  Widget plate(int offset) {
    final seat = (p + offset) % 4;
    final me = offset == 0;
    return RotatedBox(
        quarterTurns: offset.isOdd ? 1 : 0,
        child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            decoration: panel(active: s['turn'] == seat && s['winner'] == null),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(children: [
              face(
                  me
                      ? widget.player.avatar
                      : online && avatars.length > seat
                          ? avatars[seat]
                          : (seat + 3) % 4,
                  30),
              const SizedBox(width: 6),
              Expanded(
                  child: Align(
                      alignment: Alignment.centerLeft,
                      child: fit(me ? widget.player.name : name(seat), 16))),
              if (!me) fit('${s['hands'][seat]}', 13, Colors.white70)
            ])));
  }

  Widget corner(int offset) {
    final pile = s['piles'][(p + offset) % 4] as List;
    final lit =
        offset == 0 && acting || offset == 3 && canDraw && pile.isNotEmpty;
    final well = Center(
        child: Container(
            width: 48,
            height: 61,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: Colors.black12,
                borderRadius: BorderRadius.circular(6),
                border:
                    Border.all(color: lit ? gold : Colors.black38, width: 1.7)),
            child: pile.isNotEmpty
                ? tile(pile.last, w: 43)
                : offset == 0
                    ? fit('At', 16, lit ? gold : Colors.white54)
                    : null));
    if (offset == 0)
      return GestureDetector(
          key: discardKey,
          behavior: HitTestBehavior.opaque,
          onTap: () => move('at'),
          child: well);
    return offset == 3 && pile.isNotEmpty ? source('sol', well) : well;
  }

  void orderRack(bool pairs) {
    // This is a user-triggered stable sort. No joker substitution or meld search.
    final rule = rules;
    final ordered = slots.nonNulls.toList();
    int rank(int id) => pairs ? rule.n(id) * 4 + rule.c(id) : rule.face(id);
    ordered.sort((a, b) {
      final d = rank(a) - rank(b);
      return d == 0 ? a - b : d;
    });
    repaint(() {
      slots.fillRange(0, slots.length, null);
      slots.setRange(0, ordered.length, ordered);
      selected.clear();
      latest = null;
      saveRack();
    });
    click();
  }

  Widget sorting(bool pairs) => Semantics(
      button: true,
      label: pairs ? 'Çift diz' : 'Seri diz',
      child: GestureDetector(
          onTap: () => orderRack(pairs),
          child: Container(
              decoration: panel(keycap: true),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    SizedBox(
                        height: 32,
                        child: Stack(alignment: Alignment.center, children: [
                          for (final i in pairs ? [0, 1] : [0, 1, 2])
                            Transform.translate(
                                offset:
                                    Offset((i - (pairs ? 0.5 : 1.0)) * 15, 0),
                                child: Transform.rotate(
                                    angle: (i - (pairs ? 0.5 : 1.0)) * .23,
                                    child: porcelain(pairs ? '5' : '${i + 1}',
                                        const Color(0xffbc1b28), 20)))
                        ])),
                    for (final word in [pairs ? 'ÇİFT' : 'SERİ', 'DİZ'])
                      SizedBox(
                          height: 38,
                          width: 40,
                          child: FittedBox(
                              fit: BoxFit.fill, child: label(word, 24)))
                  ]))));

  // Align a run to its starting number, filling missing positions with jokers.
  (int, List<int>) orderedGroup(List<int> ids) {
    final rule = rules;
    final fixed = ids.where((id) => !rule.joker(id)).toList();
    if (fixed.isEmpty) return (0, ids);
    final number = rule.n(fixed.first);
    if (fixed.every((id) => rule.n(id) == number))
      return ((number - 1).clamp(0, 13 - ids.length), ids);
    final start = (rule.score(ids) ~/ ids.length) - (ids.length - 1) ~/ 2;
    final wild = ids.where(rule.joker).toList();
    final byNumber = {for (final id in fixed) rule.n(id): id};
    return (
      start - 1,
      [
        for (int i = 0; i < ids.length; i++)
          byNumber[start + i] ?? wild.removeLast()
      ]
    );
  }

  Widget matrix(List groups, bool pairs) {
    final list = [
      for (final g in groups)
        if ((g.length == 2) == pairs) List<int>.from(g)
    ];
    final columns = pairs ? 6 : 26, sections = pairs ? 3 : 2;
    final rows = max(13, (list.length / sections).ceil());
    return GestureDetector(
        key: ValueKey(pairs ? 'pair-grid' : 'run-grid'),
        onTap: groups.isEmpty ? null : zoom,
        child: ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: ColoredBox(
                color: const Color(0xeb0c263a),
                child: LayoutBuilder(builder: (_, box) {
                  final w = box.maxWidth / columns, h = box.maxHeight / rows;
                  final pieces = <Widget>[];
                  for (final (i, g) in list.indexed) {
                    final (start, ids) = pairs ? (0, g) : orderedGroup(g);
                    final x = (i ~/ rows * (pairs ? 2 : 13) + start) * w;
                    for (final (j, id) in ids.indexed) {
                      pieces.add(at(x + j * w, i % rows * h, w, h,
                          FittedBox(fit: BoxFit.fill, child: tile(id, w: 24))));
                    }
                  }
                  return Stack(fit: StackFit.expand, children: [
                    if (!pairs)
                      Row(children: [
                        for (int i = 0; i < 2; i++)
                          Expanded(
                              child: Opacity(
                                  opacity: .09,
                                  child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                            Icons.workspace_premium_outlined,
                                            color: Colors.white,
                                            size: 48),
                                        fit('EFSANE 101', 27)
                                      ])))
                      ]),
                    CustomPaint(painter: _Lines(columns, rows, pairs ? 2 : 13)),
                    ...pieces
                  ]);
                }))));
  }

  Widget blueTable(List groups, String notice, int count, bool pairs,
      int points, bool ready, Widget actions) {
    final club = online && wallet['v'] == 2;
    final options = club ? wallet['options'] : null;
    final over = s['winner'] != null;
    final mode = s['opened'][p];
    final rule = rules;
    final remaining = hand.fold<int>(
            0, (sum, id) => sum + (rule.joker(id) ? 101 : rule.n(id))) *
        (mode == 2 ? 2 : 1);
    final badges = [
      options?['teams'] == true ? 'Eşli' : 'Tek',
      '101 Okey',
      s['progressive'] == true ? 'Katlamalı' : 'Katlamasız',
      '${options?["rounds"] ?? 1} El'
    ];
    Widget tool(String hint, IconData icon, VoidCallback tap) => Container(
        width: 48,
        height: 36,
        margin: const EdgeInsets.only(left: 6),
        decoration: panel(keycap: true),
        child: IconButton(
            padding: EdgeInsets.zero,
            tooltip: hint,
            onPressed: tap,
            icon: Icon(icon, size: 23, color: Colors.white)));
    return Stack(children: [
      at(
          28,
          1,
          350,
          39,
          Row(children: [
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: balance)),
            tool('Nasıl oynanır?', Icons.help_outline, help),
            tool('Masa rengi', Icons.palette_outlined,
                () => changeStyle((style + 1) % 3)),
            if (club) countdown(wallet['deadline'])
          ])),
      at(417, 0, 190, 38, plate(2)),
      at(
          628,
          1,
          392,
          39,
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (club)
              TextButton(
                  onPressed: scoresSheet,
                  child:
                      fit('${wallet["round"]}/${options["rounds"]}', 16, gold)),
            if (club && options['chat'] == true)
              tool(
                  'Sohbet',
                  (wallet['messages'] as List).isEmpty
                      ? Icons.chat_outlined
                      : Icons.mark_chat_unread,
                  chatSheet),
            if (online)
              GestureDetector(
                  onTap: shop,
                  child: Container(
                      height: 34,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: panel(active: true),
                      child: fit('ÇİP AL', 16))),
            tool(sounds ? 'Sesi kapat' : 'Sesi aç',
                sounds ? Icons.volume_up_outlined : Icons.volume_off_outlined,
                () {
              repaint(() => sounds = !sounds);
              widget.prefs.setBool(widget.player.pref('sounds'), sounds);
              click();
            }),
            const SizedBox(width: 6),
            GestureDetector(
                onTap: leave,
                child: Container(
                    width: 66,
                    height: 36,
                    decoration: panel(keycap: true),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(child: fit('Çık', 16)),
                          const Icon(Icons.expand_more, color: Colors.white)
                        ])))
          ])),
      at(2, 132, 38, 190, plate(3)),
      at(984, 132, 38, 190, plate(1)),
      at(9, 47, 70, 70, corner(2)),
      at(944, 47, 70, 70, corner(1)),
      at(9, 348, 70, 72, corner(3)),
      at(944, 348, 70, 72, corner(0)),
      at(131, 44, 537, 338,
          KeyedSubtree(key: meldKey, child: matrix(groups, false))),
      at(757, 44, 124, 338, matrix(groups, true)),
      for (final (i, badge) in badges.indexed)
        at(
            677,
            44 + i * 35,
            72,
            31,
            Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                    color: i == 1 ? const Color(0xcc036a54) : Colors.black45,
                    borderRadius: BorderRadius.circular(6)),
                child: fit(badge, 15))),
      at(
          679,
          193,
          68,
          84,
          Tooltip(
              message: 'Gösterge',
              child: Center(child: tile(s['indicator'], w: 49)))),
      at(
          677,
          279,
          72,
          88,
          source(
              'çek',
              Stack(alignment: Alignment.center, children: [
                for (int i = 2; i >= 0; i--)
                  Transform.translate(
                      offset: Offset(i * 1.4, i * -2.0),
                      child: porcelain('', Colors.black, 48)),
                at(
                    18,
                    40,
                    36,
                    29,
                    Container(
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                            shape: BoxShape.circle, color: Color(0xffdedddd)),
                        child: fit('${s['deck']}', 20, ink)))
              ]))),
      at(415, 387, 192, 38, plate(0)),
      at(616, 390, 56, 31,
          Center(child: fit('$count ${pairs ? "çift" : "per"}', 16))),
      at(
          678,
          389,
          88,
          33,
          Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.all(4),
              decoration: panel(keycap: ready && mode == 0).copyWith(
                  gradient: ready && mode == 0
                      ? null
                      : const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xffb84943), Color(0xff5a1222)])),
              child: fit(
                  mode != 0
                      ? '$remaining puan'
                      : pairs
                          ? '$count / ${s["pairsMin"] ?? 5}'
                          : '$points puan',
                  19))),
      if (groups.isNotEmpty)
        at(
            775,
            385,
            119,
            39,
            GestureDetector(
                onTap: zoom, child: Center(child: fit('AÇILAN PERLER', 14)))),
      if (notice.isNotEmpty && notice != 'Sıra sende' || over)
        at(
            132,
            52,
            532,
            41,
            Center(
                child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: panel(),
                    child: fit(notice, 18, gold)))),
      if (drafts.isNotEmpty)
        at(
            133,
            295,
            533,
            84,
            Container(
                decoration: panel(),
                child: SingleChildScrollView(
                    child: Wrap(alignment: WrapAlignment.center, children: [
                  for (final g in drafts)
                    GestureDetector(
                        onTap: () => repaint(() => drafts.remove(g)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          group(g, 21),
                          const Icon(Icons.close, size: 16, color: gold)
                        ]))
                ])))),
      at(83, 382, 327, 44, actions),
      at(79, 426, 866, 148, RepaintBoundary(key: rackKey, child: rack())),
      at(8, 428, 62, 135, sorting(true)),
      at(954, 428, 62, 135, sorting(false))
    ]);
  }
}
