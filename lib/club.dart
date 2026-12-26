part of 'main.dart';

extension ClubScreens on _GameState {
  Future<void> clubAction(String op, [StateMap options = const {}]) =>
      request(op, null, null, false, null, options);
  Future<StateMap> query(String op, [StateMap data = const {}]) =>
      arena.send({'v': 2, 'op': op, 'key': widget.player.secret, ...data});
  void message(String value) {
    if (mounted)
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(value), duration: const Duration(seconds: 2)));
  }

  String err(Object e) => e is ArenaError ? e.message : 'Bağlantı kurulamadı';
  Widget countdown(int? deadline) =>
      _Clock(deadline: deadline ?? 0, offset: clockOffset);
  Widget face(int avatar, [double size = 40]) =>
      CustomPaint(size: Size.square(size), painter: Mascot(avatar));
  Widget pill(String value) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
          color: Colors.black26, borderRadius: BorderRadius.circular(10)),
      child: fit(value, 13, gold));
  Future<void> progressSheet() async {
    final me = directory['me'] ?? {};
    final games = me['games'] ?? 0, wins = me['wins'] ?? 0;
    final xp = me['xp'] ?? 0;
    final tier = xp >= 2000
        ? 'Elmas'
        : xp >= 800
            ? 'Altın'
            : xp >= 250
                ? 'Gümüş'
                : 'Bronz';
    final claim = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                scrollable: true,
                title: Row(children: [
                  face(widget.player.avatar),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(widget.player.name,
                          overflow: TextOverflow.ellipsis)),
                  pill(tier)
                ]),
                content: SizedBox(
                    width: 420,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                  color: const Color(0xff0b2335),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.white12)),
                              child: Row(children: [
                                for (final (label, value) in [
                                  ('Maç', '$games'),
                                  ('Galibiyet', '$wins'),
                                  (
                                    'Başarı',
                                    '%${games == 0 ? 0 : (wins * 100 / games).round()}'
                                  )
                                ])
                                  Expanded(
                                      child: Column(children: [
                                    fit(value, 22, gold),
                                    fit(label, 13)
                                  ]))
                              ])),
                          const SizedBox(height: 12),
                          Text('Seviye ${xp ~/ 100 + 1}   ·   $xp XP',
                              style: const TextStyle(color: gold)),
                          LinearProgressIndicator(
                              value: (xp % 100) / 100, color: gold),
                          const SizedBox(height: 16),
                          Text(
                              'Günlük görev   ·   ${min(3, (me["played"] ?? 0) as int)}/3 maç   ·   +30 XP'),
                          Text(
                              'Haftalık kupa   ·   ${me["cup"]?["games"] ?? 0}/5 maç   ·   ${me["cup"]?["wins"] ?? 0} galibiyet'),
                          const Divider(),
                          const Text('Son maçların',
                              style: TextStyle(color: gold)),
                          if ((me['recent'] ?? []).isEmpty)
                            const Text('Henüz sonuçlanan maçın yok.'),
                          for (final r in me['recent'] ?? [])
                            ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(r['title']),
                                subtitle: Text(
                                    '${r["classic"] ? "Klasik" : "101"}  ·  ${DateTime.fromMillisecondsSinceEpoch(r["time"]).toString().substring(0, 16)}'),
                                trailing: Text(
                                    '${r["delta"] > 0 ? "+" : ""}${r["delta"]} çip',
                                    style: TextStyle(
                                        color: r["won"]
                                            ? Colors.tealAccent
                                            : Colors.orangeAccent)))
                        ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Kapat')),
                  FilledButton(
                      onPressed: me['daily'] == true
                          ? null
                          : () => Navigator.pop(ctx, true),
                      child: Text(me['daily'] == true
                          ? 'Bugünkü ödül alındı'
                          : 'Günlük +10 XP'))
                ]));
    if (claim == true && mounted && game.isEmpty) await clubAction('daily');
  }

  Widget clubLobby() {
    final me = directory['me'] ?? {};
    final waiting = game.isNotEmpty;
    return Container(
        margin: const EdgeInsets.all(10),
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        decoration: BoxDecoration(
            color: const Color(0xf7091f2c),
            border: Border.all(color: gold.withAlpha(130)),
            borderRadius: BorderRadius.circular(22)),
        child: Column(children: [
          Row(children: [
            if (!waiting)
              IconButton(
                  tooltip: 'Lobi',
                  onPressed: () => switchMode(false, false),
                  icon: const Icon(Icons.arrow_back_rounded)),
            face(widget.player.avatar, 38),
            const SizedBox(width: 8),
            SizedBox(
                width: 125,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      fit(widget.player.name, 16),
                      fit('Seviye ${(me["xp"] ?? 0) ~/ 100 + 1}  ·  ${me["xp"] ?? 0} XP',
                          12, gold)
                    ])),
            const Spacer(),
            if (!waiting) ...[
              IconButton(
                  tooltip: 'Kariyer ve görevler',
                  onPressed: progressSheet,
                  icon: const Icon(Icons.military_tech, color: gold)),
              Flexible(
                  flex: 6, child: pill('${directory["online"]} çevrimiçi')),
              const SizedBox(width: 6),
              Flexible(flex: 4, child: pill('${directory["roomCount"]} masa')),
              const Spacer()
            ],
            if (waiting)
              button('Kodu kopyala', () async {
                await Clipboard.setData(ClipboardData(text: room));
                message('Kod kopyalandı');
              }),
            SizedBox(
                width: 132,
                child: FittedBox(fit: BoxFit.scaleDown, child: balance)),
            if (!waiting) button('Çip al', shop, true)
          ]),
          const Divider(height: 13, color: Colors.white24),
          Expanded(
              child: waiting
                  ? waitingRoom()
                  : Row(children: [
                      SizedBox(
                          width: 186,
                          child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                for (final item in [
                                  ('home', 'Hemen oyna', Icons.bolt),
                                  ('halls', 'Salon seç', Icons.living_outlined),
                                  ('tables', 'Masalar', Icons.grid_view),
                                  (
                                    'create',
                                    'Masa kur',
                                    Icons.add_circle_outline
                                  ),
                                  (
                                    'friends',
                                    'Arkadaşlar',
                                    Icons.people_outline
                                  ),
                                  (
                                    'leaders',
                                    'Sıralama',
                                    Icons.emoji_events_outlined
                                  )
                                ])
                                  Material(
                                      color: tab == item.$1
                                          ? gold
                                          : Colors.white.withAlpha(12),
                                      borderRadius: BorderRadius.circular(10),
                                      child: InkWell(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          onTap: () async {
                                            if (item.$1 == 'leaders') {
                                              await social(ranking: true);
                                              return;
                                            }
                                            if (item.$1 == 'create') {
                                              await createSheet();
                                              return;
                                            }
                                            repaint(() => tab = item.$1);
                                          },
                                          child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 12,
                                                      vertical: 8),
                                              child: Row(children: [
                                                Icon(item.$3,
                                                    size: 20,
                                                    color: tab == item.$1
                                                        ? ink
                                                        : gold),
                                                const SizedBox(width: 9),
                                                Expanded(
                                                    child: Align(
                                                        alignment: Alignment
                                                            .centerLeft,
                                                        child: fit(
                                                            item.$2,
                                                            15,
                                                            tab == item.$1
                                                                ? ink
                                                                : Colors
                                                                    .white))),
                                                if (item.$1 == 'friends' &&
                                                    (directory['unread'] ?? 0) >
                                                        0)
                                                  const Icon(Icons.circle,
                                                      color: Colors.redAccent,
                                                      size: 9)
                                              ]))))
                              ])),
                      const SizedBox(width: 16),
                      Expanded(
                          child: Column(children: [
                        if (directory['active'] != null)
                          button('Masaya dön', () => clubAction('poll'), true),
                        Expanded(
                            child: _Arrival(
                                switch (tab) {
                                  'halls' => hallsView(),
                                  'tables' => tablesView(),
                                  'friends' => friendsView(),
                                  _ => quickView(),
                                },
                                key: ValueKey(tab),
                                dx: 12,
                                dy: 0))
                      ]))
                    ])),
          SizedBox(
              height: 24,
              child: Center(
                  child: fit(
                      busy
                          ? 'Bağlanıyor…'
                          : status.isNotEmpty
                              ? status
                              : waiting
                                  ? 'Dört oyuncu hazır olduğunda 5 saniye içinde başlar.'
                                  : (wallet['reviews'] ?? 0) > 0
                                      ? '${wallet["reviews"]} maç yönetici incelemesinde. Sonuçlanınca bakiye güncellenir.'
                                      : (wallet['notice'] ?? '').isNotEmpty
                                          ? wallet['notice']
                                          : wallet['ticket'] != null
                                              ? '${wallet["ticket"]["amount"]} çip · ${wallet["ticket"]["status"]}'
                                              : 'Giriş çipleri oyun başladığında kesilir.',
                      13,
                      Colors.white70)))
        ]));
  }

  Widget quickView() =>
      Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Flexible(
              child:
                  fit(wallet['config']['name'] ?? 'Açık salon yok', 19, gold)),
          button('Değiştir', () => repaint(() => tab = 'halls'))
        ]),
        Flexible(
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(children: [choice(false), choice(true)]))),
        fit('Giriş $entry çip   ·   Masa %${wallet["config"]["table"] ?? 0}   ·   Kazanan %${wallet["config"]["winner"] ?? 0}   ·   Net ${wallet["prize"] ?? 0}',
            14),
        if (entry > 0 && directory['active'] == null)
          SizedBox(
              width: 250,
              child: primary(
                  chips < entry ? 'Yetersiz çip  •  Çip al' : 'Rastgele eşleş',
                  chips < entry ? shop : () => clubAction('match'),
                  icon: chips < entry
                      ? Icons.add_circle_outline
                      : Icons.shuffle_rounded))
      ]);
  Widget hallsView() => GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: 8,
          mainAxisSpacing: 7,
          childAspectRatio: 4.4,
          children: [
            for (final h in directory['halls'])
              InkWell(
                  onTap: () async {
                    if (busy) return;
                    await clubAction('wallet', {'hall': h['id']});
                    if (mounted && hall == h['id'])
                      repaint(() => tab = 'tables');
                  },
                  child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      decoration: well(lit: h['id'] == hall),
                      child: Row(children: [
                        Icon(
                            chips < h['entry']
                                ? Icons.lock_outline
                                : Icons.diamond_outlined,
                            color: gold),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              fit(h['name'], 16),
                              fit('${h["entry"]} çip  ·  ${(directory["rooms"] as List).where((r) => r["config"]["id"] == h["id"]).length} masa',
                                  12, Colors.white70)
                            ])),
                        const Icon(Icons.chevron_right)
                      ])))
          ]);
  String details(dynamic r) {
    final o = r['options'];
    return '${r["classic"] ? "Klasik" : "101"} · ${o["teams"] ? "Eşli" : "Tekli"} · ${o["rounds"]} el · ${o["seconds"]} sn${o["progressive"] ? " · Katlamalı" : ""}';
  }

  Widget tablesView() {
    final rooms = (directory['rooms'] as List)
        .where((r) => r['config']['id'] == hall && r['classic'] == classic)
        .toList();
    return Column(children: [
      Row(children: [
        Expanded(child: fit(wallet['config']['name'] ?? 'Salonlar', 17, gold)),
        button('101', () => repaint(() => classic = false), !classic),
        button('Klasik', () => repaint(() => classic = true), classic),
        IconButton(
            onPressed: () => clubAction('wallet'),
            icon: const Icon(Icons.refresh))
      ]),
      Expanded(
          child: rooms.isEmpty
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.table_restaurant_outlined,
                      size: 36, color: gold),
                  const SizedBox(height: 6),
                  fit('Bu türde açık masa yok.', 16),
                  const SizedBox(height: 10),
                  SizedBox(
                      width: 180,
                      child: primary('Masa kur', createSheet,
                          icon: Icons.add_circle_outline))
                ]))
              : ListView(children: [
                  for (final r in rooms)
                    Container(
                        decoration: well(),
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(9),
                        child: Row(children: [
                          Icon(
                              r['options']['access'] == 'password'
                                  ? Icons.lock_outline
                                  : Icons.group,
                              color: gold),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                fit('${r["title"]}   ${r["count"]}/4', 16),
                                fit(details(r), 12, Colors.white70)
                              ])),
                          Column(children: [
                            Row(children: [
                              for (int i = 0; i < 4; i++)
                                Icon(
                                    i < r['count']
                                        ? Icons.person
                                        : Icons.person_outline,
                                    size: 18,
                                    color:
                                        i < r['count'] ? gold : Colors.white38)
                            ]),
                            fit('${r["config"]["entry"]} çip', 13, gold)
                          ]),
                          const SizedBox(width: 12),
                          if (r['count'] == 4)
                            pill('Dolu')
                          else
                            SizedBox(
                                width: 104,
                                child: primary(
                                    chips < r['config']['entry']
                                        ? 'Çip al'
                                        : 'Katıl',
                                    chips < r['config']['entry']
                                        ? shop
                                        : () => joinSheet(r['code'])))
                        ]))
                ]))
    ]);
  }

  Widget friendsView() =>
      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        fit('Davet ve arkadaş istekleri  ·  ${directory["unread"] ?? 0}', 16,
            gold),
        const SizedBox(height: 10),
        button('Arkadaşlarım', () => social(), true),
        const SizedBox(height: 15),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          button('Kodla katıl', () => joinSheet(null)),
          button('Özel masa kur', () => createSheet(private: true))
        ])
      ]);
  Future<String?> prompt(String title, {bool digits = false}) async {
    String value = '';
    return showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
                scrollable: true,
                title: Text(title),
                content: TextField(
                    autofocus: true,
                    maxLength: digits ? 8 : 100,
                    keyboardType:
                        digits ? TextInputType.number : TextInputType.text,
                    onChanged: (v) => value = v,
                    onSubmitted: (v) => Navigator.pop(ctx, v)),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Vazgeç')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, value),
                      child: const Text('Tamam'))
                ]));
  }

  Future<void> social({bool ranking = false}) async {
    try {
      var data = await query('social');
      if (!mounted) return;
      String term = '', feedback = '';
      int period = 0;
      final pin = await showDialog<String>(
          context: context,
          builder: (ctx) => StatefulBuilder(builder: (ctx, change) {
                Future<void> run(String op, String target) async {
                  try {
                    final reason =
                        op == 'report' ? await prompt('Şikâyet nedeni') : null;
                    if (op == 'report' &&
                        (reason == null || reason.trim().isEmpty)) return;
                    final d = await query(op,
                        {'target': target, 'query': term, 'message': reason});
                    if (ctx.mounted)
                      change(() {
                        data = d;
                        feedback = op == 'social'
                            ? ''
                            : op == 'invite'
                                ? 'Davet gönderildi'
                                : 'İşlem tamamlandı';
                      });
                  } catch (e) {
                    if (ctx.mounted) change(() => feedback = err(e));
                  }
                }

                Widget player(dynamic u, String kind) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: face(u['avatar']),
                              title: Text(u['name']),
                              subtitle: Text(
                                  '${u["online"] ? "Çevrimiçi" : "Çevrimdışı"} · ${u["wins"]}/${u["games"]} galibiyet · ${u["xp"]} XP'),
                              trailing: ranking
                                  ? Text('${u["score"]} galibiyet')
                                  : PopupMenuButton<String>(
                                      onSelected: (v) => run(v, u['id']),
                                      itemBuilder: (_) => [
                                            if (kind == 'results')
                                              const PopupMenuItem(
                                                  value: 'friend',
                                                  child: Text('Arkadaş ekle')),
                                            if (kind == 'requests')
                                              const PopupMenuItem(
                                                  value: 'accept',
                                                  child: Text('Kabul et')),
                                            if (kind == 'friends' &&
                                                game.isNotEmpty)
                                              const PopupMenuItem(
                                                  value: 'invite',
                                                  child: Text('Davet et')),
                                            if (kind != 'results')
                                              const PopupMenuItem(
                                                  value: 'remove',
                                                  child: Text('Kaldır')),
                                            const PopupMenuItem(
                                                value: 'block',
                                                child: Text('Engelle')),
                                            const PopupMenuItem(
                                                value: 'report',
                                                child: Text('Şikâyet et'))
                                          ])),
                          if (u['code'] != null && game.isEmpty)
                            button('Masasına katıl',
                                () => Navigator.pop(ctx, u['code']))
                        ]);
                return AlertDialog(
                    scrollable: true,
                    title: Text(ranking ? 'Sıralama' : 'Arkadaşlar'),
                    content: SizedBox(
                        width: 500,
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          if (ranking) ...[
                            Wrap(children: [
                              for (int i = 0; i < data['ranks'].length; i++)
                                button(['Haftalık', 'Aylık', 'Kupa'][i],
                                    () => change(() => period = i), period == i)
                            ]),
                            if (period == 2)
                              const Text(
                                  'Haftanın ilk 5 maçını tamamlayanlar galibiyet sayısına göre sıralanır.'),
                            for (final u in data['ranks'][period])
                              player(u, 'rank')
                          ] else ...[
                            SelectableText('Kimliğin  ${widget.player.id}'),
                            TextField(
                                onChanged: (s) => term = s,
                                onSubmitted: (_) => run('social', ''),
                                decoration: InputDecoration(
                                    hintText: 'Ad veya oyuncu kimliği',
                                    suffixIcon: IconButton(
                                        onPressed: () => run('social', ''),
                                        icon: const Icon(Icons.search)))),
                            if (feedback.isNotEmpty)
                              Text(feedback,
                                  style: const TextStyle(color: gold)),
                            if (game.isEmpty)
                              for (final i in data['invites'])
                                TextButton(
                                    onPressed: () =>
                                        Navigator.pop(ctx, i['code']),
                                    child: Text('${i["name"]} · Davete katıl')),
                            for (final item in [
                              ('results', 'Arama sonuçları'),
                              ('requests', 'İstekler'),
                              ('friends', 'Arkadaşlarım')
                            ])
                              if (data[item.$1].isNotEmpty) ...[
                                label(item.$2, 14, gold),
                                for (final u in data[item.$1])
                                  player(u, item.$1)
                              ],
                            for (final id in data['blocked'])
                              TextButton(
                                  onPressed: () => run('unblock', id),
                                  child: Text(
                                      'Engeli kaldır · ${id.substring(0, 8)}'))
                          ]
                        ])),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Kapat'))
                    ]);
              }));
      if (pin != null && mounted) await joinSheet(pin);
    } catch (e) {
      message(err(e));
    }
  }

  Future<void> chatSheet() async {
    String msg = '';
    final send = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                scrollable: true,
                title: const Text('Masa sohbeti'),
                content: SizedBox(
                    width: 420,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      StreamBuilder(
                          stream: Stream.periodic(
                              const Duration(seconds: 1), (v) => v),
                          builder: (_, __) => Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    for (final x
                                        in (wallet['messages'] as List? ?? [])
                                            .reversed
                                            .take(8)
                                            .toList()
                                            .reversed)
                                      Text(
                                          '${name(x["p"])}  ·  ${x["message"]}')
                                  ])),
                      Wrap(children: [
                        for (final s in [
                          'İyi oyunlar',
                          'Tebrikler',
                          '👏',
                          '🙂',
                          '🍀'
                        ])
                          TextButton(
                              onPressed: () {
                                msg = s;
                                Navigator.pop(ctx, true);
                              },
                              child: Text(s))
                      ]),
                      TextField(
                          maxLength: 100,
                          onChanged: (s) => msg = s,
                          decoration:
                              const InputDecoration(hintText: 'Mesaj yaz'),
                          onSubmitted: (_) => Navigator.pop(ctx, true))
                    ])),
                actions: [
                  TextButton(
                      onPressed: () {
                        msg = '';
                        Navigator.pop(ctx, false);
                      },
                      child: const Text('Kapat')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Gönder'))
                ]));
    if (send == true && msg.trim().isNotEmpty && mounted && board != null)
      await clubAction('chat', {'message': msg});
  }

  Future<void> scoresSheet() async {
    final w = wallet;
    await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
                scrollable: true,
                title: Text('El ${w["round"]} / ${w["options"]["rounds"]}'),
                content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int i = 0; i < 4; i++)
                        Text(
                            '${w["options"]["teams"] ? i.isEven ? "A · " : "B · " : ""}${name(i)}   ${w["scores"][i]}'),
                      for (final item in (w['history'] as List).indexed)
                        Text('${item.$1 + 1}. el  ${item.$2.join(" / ")}'),
                      Text('Net ödül ${w["prize"]} çip',
                          style: const TextStyle(color: gold))
                    ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Kapat'))
                ]));
  }

  Future<void> chooseGroup(bool exchange) async {
    if (!exchange && !(s['groups'] as List).any((g) => g.length >= 3)) {
      message('Masada seri yok');
      return;
    }
    final rev = s["rev"], session = epoch;
    final id = selected.single;
    final groups = s['groups'] as List;
    final index = await showDialog<int>(
        context: context,
        builder: (ctx) => SimpleDialog(
                title: Text(
                    exchange ? 'Okeyi alacağın per' : 'Taşı işleyeceğin per'),
                children: [
                  for (int i = 0; i < groups.length; i++)
                    if (exchange
                        ? List<int>.from(groups[i]).any(rules.joker)
                        : groups[i].length >= 3)
                      SimpleDialogOption(
                          onPressed: () => Navigator.pop(ctx, i),
                          child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: group(List<int>.from(groups[i]), 28)))
                ]));
    if (mounted &&
        index != null &&
        epoch == session &&
        board?['rev'] == rev &&
        selected.contains(id))
      await move('${exchange ? "okey" : "işle"}:$index', id);
  }
}

class _Clock extends StatelessWidget {
  const _Clock({required this.deadline, required this.offset});
  final int deadline, offset;
  @override
  Widget build(BuildContext context) => StreamBuilder(
      stream: Stream.periodic(const Duration(seconds: 1), (v) => v),
      builder: (_, __) {
        final n = max(
            0,
            ((deadline + offset - DateTime.now().millisecondsSinceEpoch) / 1000)
                .ceil());
        return Text('  $n sn  ',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: n <= 5 ? Colors.orangeAccent : gold));
      });
}
