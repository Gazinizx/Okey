part of 'main.dart';

const _mint = Color(0xff82e8c7);
const _muted = Color(0xffaac2c9);

// Render at the same scale as the table. Text editing happens in a separate,
// keyboard-aware dialog so the keyboard cannot shrink the entire room builder.
class _Felt extends CustomPainter {
  final int style;
  const _Felt(this.style);
  @override
  bool shouldRepaint(_Felt old) => style != old.style;
  @override
  void paint(Canvas c, Size s) {
    final r = (Offset.zero & s).deflate(4);
    final shape = RRect.fromRectAndRadius(r, Radius.circular(s.height / 2));
    c.drawShadow(Path()..addRRect(shape), Colors.black, 6, false);
    final p = Paint();
    void rail(double inset, List<Color> colors) {
      p.shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors)
          .createShader(r);
      c.drawRRect(shape.deflate(inset), p);
    }

    rail(0, const [
      Color(0xfff9cb80),
      Color(0xff936035),
      Color(0xffc18649),
      Color(0xff59341b)
    ]);
    rail(1.6, const [Color(0xff91542b), Color(0xff4b2518), Color(0xffa76131)]);
    rail(7, const [Color(0xff301b13), Color(0xfff9dc92), Color(0xff633e1d)]);
    p.shader =
        RadialGradient(radius: .73, colors: themes[style]).createShader(r);
    c.drawRRect(shape.deflate(9), p);
    p
      ..shader = null
      ..color = const Color(0x44fff0bf)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    c.drawRRect(shape.deflate(15), p);
    final rand = Random(101);
    c.save();
    c.clipRRect(shape.deflate(10));
    p
      ..style = PaintingStyle.fill
      ..color = const Color(0x14ffffff);
    for (int i = 0; i < 900; i++) {
      c.drawCircle(
          Offset(rand.nextDouble() * s.width, rand.nextDouble() * s.height),
          .55,
          p);
    }
    c.restore();
  }
}

extension RoomDesign on _GameState {
  Widget felt(Widget child) => RepaintBoundary(
      child: CustomPaint(painter: _Felt(style), child: Center(child: child)));
  Widget roomFrame(BuildContext ctx, String title, Widget body, Widget footer,
      {Widget? info}) {
    return boardFit(Material(
        type: MaterialType.transparency,
        child: Container(
            margin: const EdgeInsets.all(9),
            padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 11),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xffab8854), width: 1.4),
                gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xff163947),
                      Color(0xff0c2230),
                      Color(0xff081721)
                    ]),
                boxShadow: const [
                  BoxShadow(
                      color: Colors.black54,
                      blurRadius: 18,
                      offset: Offset(0, 8))
                ]),
            child: Column(children: [
              SizedBox(
                  height: 43,
                  child: Row(children: [
                    const Icon(Icons.table_restaurant_rounded,
                        color: gold, size: 22),
                    const SizedBox(width: 9),
                    Expanded(
                        child: Align(
                            alignment: Alignment.centerLeft,
                            child: fit(title, 22))),
                    if (info != null) info,
                    const SizedBox(width: 16),
                    SizedBox(
                        width: 138,
                        child:
                            FittedBox(fit: BoxFit.scaleDown, child: balance)),
                    IconButton(
                        tooltip: 'Vazgeç',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(ctx))
                  ])),
              const Divider(color: Colors.white12, height: 16),
              Expanded(child: body),
              const Divider(color: Colors.white12, height: 17),
              SizedBox(height: 46, child: footer)
            ]))));
  }

  Widget roomCard(Widget child) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: const Color(0xff091e28),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white12)),
      child: child);

  Widget amountCell(String caption, String value, {bool bright = false}) =>
      Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        fit(caption, 12, _muted),
        const SizedBox(height: 1),
        fit(value, bright ? 17 : 15, bright ? gold : Colors.white)
      ]));

  Widget feeBar(dynamic d, Widget action) {
    final cost = d['config']['entry'] as int;
    final pot = cost * 4, fee = pot * (d['config']['table'] as int) ~/ 100;
    final win = (pot - fee) * (d['config']['winner'] as int) ~/ 100;
    return Row(children: [
      amountCell('Kişi başı', '$cost çip'),
      amountCell('Havuz', '$pot'),
      amountCell('Masa kesintisi', '−$fee'),
      amountCell('Kazanan kesintisi', '−$win'),
      amountCell('Net ödül', '${pot - fee - win} çip', bright: true),
      const SizedBox(width: 15),
      SizedBox(width: 166, child: action)
    ]);
  }

  Widget primary(String text, VoidCallback? onTap,
          {IconData icon = Icons.arrow_forward_rounded}) =>
      SizedBox(
          height: 44,
          child: FilledButton(
              style: FilledButton.styleFrom(
                  foregroundColor: ink,
                  backgroundColor: gold,
                  disabledBackgroundColor: Colors.white12,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13))),
              onPressed: onTap,
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(
                    child: fit(text, 16, onTap == null ? Colors.white60 : ink)),
                const SizedBox(width: 7),
                Icon(icon, size: 18)
              ])));

  Widget editSetting(
          String name, String value, IconData icon, VoidCallback tap) =>
      Material(
          color: const Color(0xff173744),
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
              onTap: tap,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  child: Row(children: [
                    Icon(icon, size: 18, color: gold),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Align(
                            alignment: Alignment.centerLeft,
                            child: fit(value.isEmpty ? name : value, 15,
                                value.isEmpty ? _muted : Colors.white))),
                    const Icon(Icons.edit_outlined, size: 16, color: _muted)
                  ]))));

  Future<String?> roomInput(String label,
      {bool secret = false, bool pin = false, String initial = ''}) async {
    var input = initial;
    bool hidden = secret;
    return showDialog<String>(
        context: context,
        builder: (ctx) => StatefulBuilder(builder: (ctx, change) {
              final valid =
                  pin ? input.length == 8 : !secret || input.length >= 4;
              return AlertDialog(
                  scrollable: true,
                  backgroundColor: const Color(0xff102a38),
                  insetPadding: const EdgeInsets.all(12),
                  title: Text(label, style: const TextStyle(color: gold)),
                  content: SizedBox(
                      width: 350,
                      child: TextFormField(
                          autofocus: true,
                          initialValue: initial,
                          maxLength: pin || secret ? 8 : 24,
                          obscureText: hidden,
                          keyboardType: pin || secret
                              ? TextInputType.number
                              : TextInputType.text,
                          inputFormatters: pin || secret
                              ? [FilteringTextInputFormatter.digitsOnly]
                              : [],
                          onChanged: (s) => change(() => input = s),
                          onFieldSubmitted: (_) {
                            if (valid) Navigator.pop(ctx, input.trim());
                          },
                          decoration: InputDecoration(
                              border: const OutlineInputBorder(),
                              hintText: pin
                                  ? '8 haneli kod'
                                  : secret
                                      ? '4–8 rakam'
                                      : 'İsteğe bağlı',
                              suffixIcon: secret
                                  ? IconButton(
                                      onPressed: () =>
                                          change(() => hidden = !hidden),
                                      icon: Icon(hidden
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined))
                                  : null))),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Vazgeç')),
                    FilledButton(
                        onPressed: valid
                            ? () => Navigator.pop(ctx, input.trim())
                            : null,
                        child: const Text('Tamam'))
                  ]);
            }));
  }

  Future<void> createSheet({bool private = false}) async {
    if (busy) return;
    if (entry == 0 || directory['active'] != null) {
      message('Önce salon seç veya aktif masana dön.');
      return;
    }
    String title = '', pass = '', access = private ? 'password' : 'public';
    int rounds = 1, seconds = 30;
    bool team = false, progressive = false, chat = true, kind = classic;
    final halls = List.of(directory['halls']);
    var config = wallet['config'];
    final yes = await showDialog<bool>(
        context: context,
        useSafeArea: false,
        barrierColor: Colors.black87,
        builder: (ctx) => StatefulBuilder(builder: (ctx, change) {
              Widget choices<T>(String name, IconData icon, T selected,
                      Map<T, String> values, void Function(T) select) =>
                  SizedBox(
                      height: 35,
                      child: Row(children: [
                        Icon(icon, color: _muted, size: 17),
                        const SizedBox(width: 7),
                        SizedBox(
                            width: 83,
                            child: Align(
                                alignment: Alignment.centerLeft,
                                child: fit(name, 14, _muted))),
                        for (final item in values.entries)
                          Expanded(
                              child: Padding(
                                  padding: const EdgeInsets.only(left: 4),
                                  child: Material(
                                      color: selected == item.key
                                          ? const Color(0xff20675c)
                                          : const Color(0xff142f3d),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          side: BorderSide(
                                              color: selected == item.key
                                                  ? _mint
                                                  : Colors.white10)),
                                      child: InkWell(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          onTap: () =>
                                              change(() => select(item.key)),
                                          child: Center(
                                              child: Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                          horizontal: 4),
                                                  child: fit(
                                                      item.value, 14, selected == item.key ? Colors.white : const Color(0xffc3d7dc))))))))
                      ]));
              Widget toggle(String name, bool value, VoidCallback tap) =>
                  Expanded(
                      child: InkWell(
                          onTap: tap,
                          child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                    value
                                        ? Icons.check_box_rounded
                                        : Icons.check_box_outline_blank_rounded,
                                    size: 21,
                                    color: value ? _mint : _muted),
                                const SizedBox(width: 7),
                                Flexible(child: fit(name, 14))
                              ])));
              final enough = chips >= config['entry'],
                  needsPass = access == 'password' && pass.isEmpty;
              Future<void> editPass() async {
                final s = await roomInput('Masa şifresi',
                    secret: true, initial: pass);
                if (ctx.mounted && s != null) change(() => pass = s);
              }

              return roomFrame(
                  ctx,
                  'Masa kur',
                  Row(children: [
                    Expanded(
                        flex: 40,
                        child: roomCard(Column(children: [
                          Expanded(
                              child: felt(Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                Row(mainAxisSize: MainAxisSize.min, children: [
                                  for (int i = 0; i < 3; i++)
                                    Transform.rotate(
                                        angle: (i - 1) * .10,
                                        child: ivory(
                                            kind ? '7' : '${10 + i}',
                                            kind
                                                ? [
                                                    Colors.red.shade800,
                                                    Colors.blue.shade800,
                                                    ink
                                                  ][i]
                                                : Colors.red.shade800,
                                            32))
                                ]),
                                const SizedBox(height: 7),
                                fit('${kind ? "Klasik" : "101"}  ·  ${team ? "Eşli" : "Tekli"}  ·  $rounds el',
                                    14, gold)
                              ]))),
                          const SizedBox(height: 8),
                          editSetting('Masa adı', title, Icons.edit_note,
                              () async {
                            final s =
                                await roomInput('Masa adı', initial: title);
                            if (s != null && ctx.mounted)
                              change(() => title = s);
                          }),
                          const SizedBox(height: 8),
                          if (access == 'password')
                            editSetting('Şifre belirle', '•' * pass.length,
                                Icons.lock_outline, editPass)
                          else
                            SizedBox(
                                height: 36,
                                child: Center(
                                    child: fit(
                                        access == 'invite'
                                            ? 'Yalnızca davet ettiklerin katılır'
                                            : 'Herkes katılabilir',
                                        14,
                                        _muted)))
                        ]))),
                    const SizedBox(width: 20),
                    Expanded(
                        flex: 60,
                        child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              choices('Oyun', Icons.style_outlined, kind, {
                                false: '101 Okey',
                                true: 'Klasik Okey'
                              }, (v) {
                                kind = v;
                                if (v) progressive = false;
                              }),
                              choices(
                                  'Oyuncular',
                                  Icons.people_outline,
                                  team,
                                  {false: 'Tekli', true: 'Eşli'},
                                  (v) => team = v),
                              choices(
                                  'El sayısı',
                                  Icons.layers_outlined,
                                  rounds,
                                  {
                                    for (final n in [1, 3, 5, 7, 11]) n: '$n'
                                  },
                                  (v) => rounds = v),
                              choices(
                                  'Süre',
                                  Icons.timer_outlined,
                                  seconds,
                                  {
                                    for (final n in [15, 30, 45]) n: '$n sn'
                                  },
                                  (v) => seconds = v),
                              choices('Erişim', Icons.lock_outline, access, {
                                'public': 'Açık',
                                'password': 'Şifreli',
                                'invite': 'Davetli'
                              }, (v) {
                                access = v;
                                if (v != 'password') pass = '';
                              }),
                              SizedBox(
                                  height: 35,
                                  child: Row(children: [
                                    if (!kind)
                                      toggle(
                                          'Katlamalı',
                                          progressive,
                                          () => change(() =>
                                              progressive = !progressive)),
                                    toggle('Sohbet', chat,
                                        () => change(() => chat = !chat))
                                  ]))
                            ]))
                  ]),
                  feeBar(
                      {'config': config},
                      primary(
                          !enough
                              ? 'Çip al'
                              : needsPass
                                  ? 'Şifre belirle'
                                  : 'Masayı aç',
                          !enough
                              ? () => Navigator.pop(ctx, false)
                              : needsPass
                                  ? editPass
                                  : () => Navigator.pop(ctx, true))),
                  info: PopupMenuButton<int>(
                      tooltip: 'Salon değiştir',
                      color: const Color(0xff12303b),
                      onSelected: (id) => change(() =>
                          config = halls.firstWhere((h) => h['id'] == id)),
                      itemBuilder: (_) => [
                            for (final h in halls)
                              PopupMenuItem(
                                  value: h['id'] as int,
                                  child:
                                      Text('${h["name"]} · ${h["entry"]} çip'))
                          ],
                      child: SizedBox(
                          width: 215,
                          child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                const Icon(Icons.diamond_outlined,
                                    color: gold, size: 18),
                                const SizedBox(width: 7),
                                Flexible(child: fit(config['name'], 16, gold)),
                                const Icon(Icons.expand_more, color: gold)
                              ]))));
            }));
    if (!mounted) return;
    if (yes == false) {
      await shop();
      return;
    }
    if (yes == true)
      await clubAction('create', {
        'title': title,
        'hall': config['id'],
        'version': config['version'],
        'classic': kind,
        'passcode': access == 'password' ? pass : '',
        'options': {
          'access': access,
          'teams': team,
          'progressive': !kind && progressive,
          'chat': chat,
          'rounds': rounds,
          'seconds': seconds
        }
      });
  }

  Widget seatMap(dynamic d, {bool live = false}) {
    final ids = d['players'] as List, ready = d['ready'] as List;
    final owner = d['owner'] == widget.player.id;
    Widget seat(int i) {
      final empty = ids[i] == '', mine = ids[i] == widget.player.id;
      final canKick = live && owner && !empty && !mine;
      final isOwner = ids[i] == d['owner'];
      final line = empty
          ? 'Boş koltuk'
          : ready[i]
              ? 'Hazır'
              : 'Bekliyor';
      return Material(
          color: const Color(0xff0a202c),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
              side: BorderSide(
                  color: empty
                      ? Colors.white24
                      : ready[i]
                          ? _mint
                          : mine
                              ? gold
                              : Colors.white38,
                  width: 1.3)),
          child: InkWell(
              borderRadius: BorderRadius.circular(26),
              onTap:
                  live && empty ? () => clubAction('seat', {'place': i}) : null,
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
                  child: Row(children: [
                    if (empty)
                      Icon(
                          live
                              ? Icons.add_circle_outline
                              : Icons.person_outline,
                          color: live ? gold : _muted,
                          size: 30)
                    else
                      face(d['avatars'][i], 34),
                    const SizedBox(width: 5),
                    Expanded(
                        child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Flexible(
                              child: fit(
                                  empty
                                      ? (live ? 'Otur' : line)
                                      : d['names'][i],
                                  14,
                                  mine || isOwner ? gold : Colors.white)),
                          Flexible(
                              child: fit(
                                  '${d["options"]["teams"] ? i.isEven ? "A" : "B" : i + 1} · ${empty ? "Koltuk" : line}',
                                  11,
                                  ready[i] ? _mint : _muted))
                        ])),
                    if (canKick)
                      InkWell(
                          onTap: () => clubAction(
                              'kick', {'place': i, 'target': ids[i]}),
                          child: const Tooltip(
                              message: 'Çıkar',
                              child: Padding(
                                  padding: EdgeInsets.all(5),
                                  child: Icon(Icons.person_remove_outlined,
                                      size: 17, color: Colors.orangeAccent))))
                    else if (isOwner)
                      const Icon(Icons.star_rounded, color: gold, size: 16)
                  ]))));
    }

    return Stack(children: [
      Positioned.fill(
          left: 48,
          right: 48,
          top: 21,
          bottom: 21,
          child: felt(
              Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            fit('${d["count"]} / 4 oyuncu', 15, Colors.white),
            if (live && d['startAt'] > 0)
              countdown(d['startAt'])
            else
              fit('${ready.where((x) => x == true).length} hazır', 19, gold)
          ]))),
      for (int i = 0; i < 4; i++)
        Align(
            alignment: const [
              Alignment.bottomCenter,
              Alignment.centerRight,
              Alignment.topCenter,
              Alignment.centerLeft
            ][i],
            child: SizedBox(width: 151, height: 50, child: seat(i)))
    ]);
  }

  Widget roomBody(dynamic d, {bool live = false, Widget? input}) {
    final o = d['options'];
    Widget line(IconData icon, String text) => Row(children: [
          Icon(icon, color: gold, size: 17),
          const SizedBox(width: 8),
          Expanded(
              child:
                  Align(alignment: Alignment.centerLeft, child: fit(text, 14)))
        ]);
    return Row(children: [
      Expanded(child: seatMap(d, live: live)),
      const SizedBox(width: 16),
      SizedBox(
          width: 252,
          child: roomCard(Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                fit(d['config']['name'], 19, gold),
                line(Icons.style_outlined,
                    '${d["classic"] ? "Klasik Okey" : "101 Okey"} · ${o["teams"] ? "Eşli" : "Tekli"}${o["progressive"] ? " · Katlamalı" : ""}'),
                line(Icons.timer_outlined,
                    '${o["rounds"]} el  ·  ${o["seconds"]} sn'),
                line(
                    o['access'] == 'public' ? Icons.public : Icons.lock_outline,
                    '${o["access"] == "public" ? "Açık" : o["access"] == "password" ? "Şifreli" : "Davetli"} · Sohbet ${o["chat"] ? "açık" : "kapalı"}'),
                if (input != null)
                  input
                else if (live && d['owner'] == widget.player.id)
                  button('Davet et', () => social())
                else
                  fit('Masa kodu  ${d["code"]}', 14, _mint)
              ])))
    ]);
  }

  Widget waitingRoom() {
    final ready = wallet['ready'][p] == true;
    return Column(children: [
      SizedBox(
          height: 36,
          child: Row(children: [
            Expanded(
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: fit(wallet['title'], 20, gold))),
            const SizedBox(width: 8),
            pill('Kod  $room'),
            const SizedBox(width: 9),
            button('Masadan ayrıl', () => clubAction('cancel'))
          ])),
      const SizedBox(height: 5),
      Expanded(child: roomBody(wallet, live: true)),
      const SizedBox(height: 6),
      SizedBox(
          height: 45,
          child: feeBar(
              wallet,
              primary(ready ? 'Hazır değilim' : 'Hazırım',
                  busy ? null : () => clubAction('ready', {'ready': !ready}),
                  icon: ready ? Icons.undo : Icons.check_circle_outline)))
    ]);
  }

  Future<void> joinSheet(String? pin) async {
    if (busy || directory['active'] != null) {
      message('Önce aktif masana dön.');
      return;
    }
    pin ??= await roomInput('Masa kodu', pin: true);
    if (pin == null || !mounted) return;
    final session = epoch;
    try {
      final d = await query('preview', {'code': pin});
      if (!mounted || epoch != session || game.isNotEmpty) return;
      final locked =
          d['options']['access'] == 'password' && d['invited'] != true;
      String pass = '';
      final yes = await showDialog<bool>(
          useSafeArea: false,
          barrierColor: Colors.black87,
          context: context,
          builder: (ctx) => StatefulBuilder(builder: (ctx, change) {
                Future<void> edit() async {
                  final v = await roomInput('Masa şifresi',
                      secret: true, initial: pass);
                  if (ctx.mounted && v != null) change(() => pass = v);
                }

                final enough = chips >= d['config']['entry'];
                final ask = locked && pass.isEmpty;
                return roomFrame(
                    ctx,
                    d['title'],
                    roomBody(d,
                        input: locked
                            ? editSetting('Masa şifresi', '•' * pass.length,
                                Icons.lock_outline, edit)
                            : null),
                    feeBar(
                        d,
                        primary(
                            !enough
                                ? 'Çip al'
                                : ask
                                    ? 'Şifre gir'
                                    : 'Katıl',
                            !enough
                                ? () => Navigator.pop(ctx, false)
                                : ask
                                    ? edit
                                    : () => Navigator.pop(ctx, true))));
              }));
      if (!mounted || session != epoch) return;
      if (yes == false) {
        await shop();
        return;
      }
      if (yes == true)
        await clubAction('join', {
          'code': pin,
          'passcode': pass,
          'game': d['game'],
          'version': d['config']['version'],
          'hall': d['config']['id'],
          'classic': d['classic']
        });
    } catch (e) {
      if (mounted) message(err(e));
    }
  }
}
