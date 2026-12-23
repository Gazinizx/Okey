import 'package:flutter/foundation.dart' show listEquals;
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'rules.dart';
import 'rack_melds.dart';
import 'turn.dart';

import 'art.dart';
import 'entry.dart';
import 'account.dart';
import 'drag.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final prefs = await SharedPreferences.getInstance();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: gold,
          brightness: Brightness.dark,
        ),
      ),
      home: Entry(
          service: AccountService(),
          lobby: (player, profile) =>
              Game(prefs, player: player, profile: profile)),
    ),
  );
}

class Game extends StatefulWidget {
  final SharedPreferences prefs;
  final Player player;
  final VoidCallback? profile;
  final Future<TurnResult> Function(TurnJob) runTurn;
  const Game(this.prefs,
      {super.key,
      this.player = const Player.guest(),
      this.profile,
      this.runTurn = backgroundTurn});
  @override
  State<Game> createState() => _GameState();
}

class _GameState extends State<Game> {
  final rng = Random.secure();
  final code = TextEditingController();
  final http = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  final selected = <int>{};
  static const columns = columnCount;
  final rackRevision = ValueNotifier(0);
  final slots = List<int?>.filled(columns * 2, null);
  late int coins = widget.prefs.getInt(widget.player.pref('coins')) ?? 1000;
  StateMap? local, board;
  bool online = false, classic = false, busy = false;
  int p = 0, count = 0, epoch = 0;
  String status = '', room = '', token = '';
  Timer? timer;
  StateMap get s => board!;
  Rules get rules => Rules(s);
  List<int> get hand => List<int>.from(s['hands'][p]);
  bool get turn => s['turn'] == p && s['winner'] == null;
  @override
  void dispose() {
    timer?.cancel();
    http.close(force: true);
    rackRevision.dispose();
    code.dispose();
    super.dispose();
  }

  void leave() {
    timer?.cancel();

    latest = null;
    drafts.clear();
    slotViews.clear();
    epoch++;
    setState(() {
      local = board = null;
      room = token = status = '';
      p = count = 0;
      busy = false;
      selected.clear();
      slots.fillRange(0, slots.length, null);
    });
  }

  void update(StateMap next) {
    final previous = board;
    board = next;
    final h = hand;
    if (previous != null &&
        s['turn'] == p &&
        s['drawn'] &&
        previous['drawn'] == false) {
      latest = h.where((t) => !slots.contains(t)).firstOrNull;
      HapticFeedback.selectionClick();
    } else if (!s['drawn']) latest = null;
    for (int i = 0; i < slots.length; i++) {
      if (!h.contains(slots[i])) slots[i] = null;
    }
    for (final t in h) {
      if (!slots.contains(t)) slots[slots.indexOf(null)] = t;
    }
    drafts.removeWhere((g) => !g.every(h.contains));
    selected.removeWhere((t) => !h.contains(t));
    if (s['winner'] != null) {
      timer?.cancel();
      final winner = s['winner'];
      final paid =
          online && widget.prefs.getString(widget.player.pref('paid')) == token;
      if (previous?['winner'] == null && winner != -1 && !paid) {
        if (online) widget.prefs.setString(widget.player.pref('paid'), token);
        coins = max(0, coins + (winner == p ? 75 : -25));
        widget.prefs.setInt(widget.player.pref('coins'), coins);
      }
      status = winner == -1
          ? 'Taşlar bitti • Berabere'
          : winner == p
              ? 'Kazandın  +75 jeton'
              : '${name(winner)} kazandı  −25 jeton';
    } else if (previous?['rev'] != s['rev'] ||
        status.contains('bağlanılamadı') ||
        status.contains('güncel')) {
      status = turn ? 'Sıra sende' : '';
    }
  }

  String name(int seat) => seat == p
      ? 'Sen'
      : online
          ? 'Oyuncu ${seat + 1}'
          : ['Sen', 'Efe', 'Ada', 'Can'][seat];
  void start() {
    if (busy) return;
    if (online) {
      request('create');
      return;
    }
    setState(() {
      local = deal(classic, rng);
      update(view(local!, 0));
    });
  }

  Future<void> request(String op, [String? action, List<int>? ids]) async {
    if (busy) return;
    final e = epoch;
    final key = op == 'create'
        ? (10000000 + rng.nextInt(90000000)).toString()
        : op == 'join'
            ? code.text
            : room;
    if (key.length != 8) {
      setState(() => status = '8 haneli masa kodu gir');
      return;
    }
    final resume = op == 'join' &&
            widget.prefs.getString(widget.player.pref('room')) == key
        ? widget.prefs.getString(widget.player.pref('token'))
        : null;
    final showBusy = room.isEmpty;
    if (showBusy) {
      setState(() => busy = true);
    } else {
      busy = true;
    }
    try {
      final req = await http
          .postUrl(Uri.https('okey-gazinizx-v1.y7923934.workers.dev', '/$key'))
          .timeout(const Duration(seconds: 8));
      final bytes = utf8.encode(
        jsonEncode({
          'op': resume == null ? op : 'poll',
          'token': resume ?? token,
          'classic': classic,
          'action': action,
          'ids': ids,
          'rev': board?['rev'],
        }),
      );
      req.headers.contentType = ContentType.json;
      req.contentLength = bytes.length;
      req.add(bytes);
      final res = await req.close().timeout(const Duration(seconds: 8));
      final body = await utf8.decoder
          .bind(res)
          .join()
          .timeout(const Duration(seconds: 6));
      if (!mounted || epoch != e) return;
      if (res.statusCode != 200) {
        if (resume != null && [403, 404].contains(res.statusCode))
          widget.prefs.remove(widget.player.pref('room'));
        if (op == 'poll' && res.statusCode == 404) timer?.cancel();
        setState(
          () => status = res.statusCode == 409
              ? 'Masa dolu veya hamle güncel değil'
              : 'Masaya erişilemedi',
        );
        return;
      }
      final b = jsonDecode(body);
      if (op == 'poll' &&
          b['count'] == count &&
          b['state']?['rev'] == board?['rev'] &&
          !status.contains('bağlanılamadı') &&
          !status.contains('güncel')) return;
      setState(() {
        room = key;
        token = b['token'];
        count = b['count'];
        p = b['p'];
        classic = b['classic'];
        if (b['state'] != null) update(b['state']);
        if (b['error'] != null) {
          status = b['error'];
        } else if (op == 'move') {
          selected.clear();
        }
        if ((op == 'join' || op == 'create') && board?['winner'] == null) {
          widget.prefs.setString(widget.player.pref('token'), token);
          widget.prefs.setString(widget.player.pref('room'), room);
          timer = Timer.periodic(
            const Duration(seconds: 3),
            (_) {
              if (board == null ||
                  !turn ||
                  status.contains('bağlanılamadı') ||
                  status.contains('güncel')) request('poll');
            },
          );
        }
      });
    } catch (_) {
      if (mounted && e == epoch)
        setState(() => status = 'Sunucuya bağlanılamadı');
    } finally {
      if (mounted && e == epoch) {
        if (showBusy) {
          setState(() => busy = false);
        } else {
          busy = false;
        }
      }
    }
  }

  Future<void> move(String action, [int? t, List<int>? exact]) async {
    if (!turn || busy) return;

    final ids = exact ??
        (t != null
            ? [t]
            : ['sol', 'çek', 'iade'].contains(action)
                ? <int>[]
                : selected.toList());
    if (online) {
      await request('move', action, ids);
      return;
    }
    final e = epoch;
    String? err;
    if (classic && action == 'at' && ids.length == 1) {
      busy = true;
      try {
        final result =
            await widget.runTurn((state: local!, discard: ids.single));
        if (!mounted || epoch != e) return;
        local = result.state;
        err = result.error;
      } finally {
        if (epoch == e) busy = false;
      }
    } else {
      err = Rules(local!).play(0, action, ids);
    }
    if (err != null) {
      setState(() => status = err!);
      return;
    }
    setState(() {
      selected.clear();
      update(view(local!, 0));
    });
    while (!turn && s['winner'] == null) {
      final delay = Future<void>.delayed(const Duration(milliseconds: 320));
      final next = await widget.runTurn((state: local!, discard: null));
      await delay;
      if (!mounted || epoch != e) return;
      setState(() {
        local = next.state;
        update(view(local!, 0));
      });
    }
  }

  Widget label(String text, [double size = 15, Color color = Colors.white]) =>
      Text(
        text,
        style: TextStyle(
          fontSize: size,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      );
  late int style = (widget.prefs.getInt(widget.player.pref('felt')) ?? 0) % 3;
  void changeStyle(int value) {
    setState(() => style = value);
    widget.prefs.setInt(widget.player.pref('felt'), style);
  }

  Widget button(String text, VoidCallback tap, [bool active = false]) {
    final icons = {
      'Temizle': Icons.undo,
      'Per aç': Icons.view_week_outlined,
      'Çift aç': Icons.copy_rounded,
      'İşle': Icons.add_circle_outline,
      'Çık': Icons.exit_to_app,
      'Oyuna başla': Icons.play_arrow_rounded,
      'Masa kur': Icons.add
    };
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: DecoratedBox(
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: active
                        ? const [Color(0xffffe2a1), Color(0xffdea052)]
                        : const [Color(0xff304150), Color(0xff162431)]),
                border: Border.all(color: active ? gold : Colors.white24),
                boxShadow: const [
                  BoxShadow(
                      offset: Offset(0, 3),
                      color: Colors.black38,
                      blurRadius: 2)
                ]),
            child: TextButton(
                style: TextButton.styleFrom(
                    foregroundColor: active ? ink : Colors.white,
                    minimumSize: const Size(44, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11))),
                onPressed: tap,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icons.containsKey(text)) ...[
                    Icon(icons[text], size: 17),
                    const SizedBox(width: 5)
                  ],
                  Text(text,
                      style: const TextStyle(fontWeight: FontWeight.w700))
                ]))));
  }

  Widget get balance => Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 13, 4),
      decoration: BoxDecoration(
          color: Colors.black38,
          border: Border.all(color: const Color(0x55e4b783)),
          borderRadius: BorderRadius.circular(24)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.monetization_on_rounded, color: gold, size: 22),
        label('  $coins', 15, gold)
      ]));
  Widget choice(bool type) {
    final active = type == classic;
    return GestureDetector(
        onTap: () => setState(() => classic = type),
        child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 178,
            height: 116,
            margin: const EdgeInsets.all(5),
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [themes[style][active ? 0 : 1], themes[style][2]]),
                border: Border.all(
                    color: active ? gold : Colors.white24,
                    width: active ? 2 : 1),
                borderRadius: BorderRadius.circular(15)),
            child: Stack(children: [
              Positioned(
                  right: 7,
                  top: 7,
                  child: Icon(
                      active ? Icons.check_circle : Icons.circle_outlined,
                      color: active ? gold : Colors.white38,
                      size: 17)),
              Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  for (int i = 0; i < 3; i++)
                    Transform.translate(
                        offset: Offset(0, i == 1 ? -4 : 0),
                        child: Transform.rotate(
                            angle: (i - 1) * .14,
                            child: ivory(
                                type ? '7' : '${10 + i}',
                                type
                                    ? [
                                        Colors.red.shade800,
                                        Colors.blue.shade800,
                                        ink
                                      ][i]
                                    : Colors.red.shade800,
                                32)))
                ]),
                const SizedBox(height: 14),
                label(type ? 'Klasik Okey' : '101 Okey', 18,
                    active ? gold : Colors.white)
              ]))
            ])));
  }

  Widget lobby() => AbsorbPointer(
      absorbing: busy && room.isEmpty,
      child: Row(children: [
        Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (widget.profile != null)
            Material(
                color: Colors.black38,
                borderRadius: BorderRadius.circular(30),
                child: InkWell(
                    onTap: widget.profile,
                    borderRadius: BorderRadius.circular(30),
                    child: Padding(
                        padding: const EdgeInsets.fromLTRB(4, 4, 14, 4),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          CustomPaint(
                              painter: Mascot(widget.player.avatar),
                              size: const Size.square(41)),
                          const SizedBox(width: 9),
                          ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 214),
                              child: fit(widget.player.name, 17)),
                          const SizedBox(width: 10),
                          const Icon(Icons.settings_outlined,
                              color: gold, size: 19)
                        ])))),
          const SizedBox(height: 216, child: FittedBox(child: Brand())),
          Row(mainAxisSize: MainAxisSize.min, children: [
            for (int i = 0; i < 3; i++)
              Tooltip(
                  message: themeNames[i],
                  child: GestureDetector(
                      onTap: () => changeStyle(i),
                      child: Container(
                          width: 34,
                          height: 34,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: themes[i][0],
                              border: Border.all(
                                  color: i == style ? gold : Colors.white24,
                                  width: 2)),
                          child: i == style
                              ? const Icon(Icons.check, size: 20, color: gold)
                              : null)))
          ]),
          const SizedBox(height: 7),
          label('${themeNames[style]} masa', 13, Colors.white70),
          const SizedBox(height: 24)
        ])),
        Container(
            width: 430,
            height: 365,
            margin: const EdgeInsets.only(right: 24),
            padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 12),
            decoration: BoxDecoration(
                color: const Color(0xf20b1924),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0x80edc181)),
                boxShadow: const [
                  BoxShadow(
                      color: Colors.black38,
                      blurRadius: 20,
                      offset: Offset(0, 8))
                ]),
            child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        label(room.isEmpty ? 'Masa seç' : 'Özel masa', 21),
                        balance
                      ]),
                  if (room.isNotEmpty) ...[
                    label('Masa kodu   $room', 22, gold),
                    label('$count / 4 oyuncu • Arkadaşların bekleniyor'),
                    button('Kodu kopyala', () async {
                      await Clipboard.setData(ClipboardData(text: room));
                      if (mounted)
                        setState(() => status = 'Masa kodu kopyalandı');
                    }, true),
                    button('Masadan ayrıl', leave)
                  ] else ...[
                    Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [choice(false), choice(true)]),
                    FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          button('Botlarla oyna',
                              () => setState(() => online = false), !online),
                          button('Arkadaşlarla',
                              () => setState(() => online = true), online)
                        ])),
                    if (online)
                      Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                                width: 160,
                                height: 40,
                                child: TextField(
                                    controller: code,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(8)
                                    ],
                                    decoration: const InputDecoration(
                                        hintText: 'Masa kodu', isDense: true))),
                            button('Katıl', () => request('join'))
                          ]),
                    button(online ? 'Masa kur' : 'Oyuna başla', start, true),
                  ],
                  if (status.isNotEmpty || busy && room.isEmpty)
                    fit(busy && room.isEmpty ? 'Bağlanıyor…' : status, 13,
                        Colors.white70)
                ]))
      ]));
  Widget tile(int t, {double w = 46}) => ivory(
      t >= 104 ? '★' : '${rules.n(t)}',
      const [
        Color(0xff172332),
        Color(0xffc52925),
        Color(0xff1555ad),
        Color(0xffd67700)
      ][rules.c(t)],
      w,
      selected: selected.contains(t) ||
          drafts.any((g) => g.contains(t)) ||
          t == latest && hand.contains(t));
  final rackKey = GlobalKey(), discardKey = GlobalKey(), meldKey = GlobalKey();
  Future<void> drop(Object data, Object zone) async {
    if (data is String && zone is int) {
      if (!canDraw || busy) return;
      final e = epoch;
      final rev = s['rev'];
      await move(data);
      if (!mounted || epoch != e || latest == null || s['rev'] == rev) return;
      data = latest!;
    }
    if (data is! int) return;
    final j = slots.indexOf(data);
    if (j < 0) return;
    final tileId = data;
    if (zone is int) {
      if (zone != j) {
        slots[j] = slots[zone];
        slots[zone] = tileId;
        final next = rackMelds(rules, slots, columns, drafts);
        if (next.length != adjacent.length ||
            next.indexed
                .any((entry) => !listEquals(entry.$2, adjacent[entry.$1]))) {
          setState(() {
            selected.removeAll(adjacent.expand((g) => g));
            adjacent = next;
          });
        } else {
          rackRevision.value++;
        }
      }
    } else if (zone == DropZone.discard && acting) {
      await move('at', tileId);
    } else if (zone == DropZone.meld && !classic) {
      setState(() => pick(tileId, toggle: false));
    }
  }

  Widget slot(int t) {
    return SizedBox(
        width: slotWidth,
        height: 60,
        child: DragPiece<int>(
            data: t,
            face: () => tile(t),
            onTap: () => setState(() {
                  final group = [...drafts, ...adjacent]
                      .where((g) => g.contains(t))
                      .firstOrNull;
                  if (group != null) {
                    final deselect = group.every(selected.contains);
                    selected.clear();
                    if (!deselect) selected.addAll(group);
                  } else {
                    if (classic && !selected.contains(t)) selected.clear();
                    pick(t);
                  }
                }),
            child: Center(
                child: AnimatedSlide(
                    duration: const Duration(milliseconds: 110),
                    curve: Curves.easeOut,
                    offset: Offset(
                        0,
                        selected.contains(t)
                            ? -.14
                            : t == latest
                                ? -.075
                                : 0),
                    child: RepaintBoundary(child: tile(t))))));
  }

  // Opponent updates and taps should leave unaffected rack tiles mounted.
  final slotViews = <int, ((int, bool, bool, bool), Widget)>{};
  Widget rack() {
    final tiles = <int, Widget>{};
    slotViews.removeWhere((id, _) => !slots.contains(id));
    for (final id in slots.nonNulls) {
      final appearance = (
        rules.face(id),
        selected.contains(id),
        latest == id,
        drafts.any((group) => group.contains(id))
      );
      final cached = slotViews[id];
      if (cached == null || cached.$1 != appearance) {
        slotViews[id] = (appearance, slot(id));
      }
      tiles[id] = slotViews[id]!.$2;
    }
    return ValueListenableBuilder<int>(
      valueListenable: rackRevision,
      builder: (_, __, ___) => rackLayout(tiles),
    );
  }

  Widget rackLayout(Map<int, Widget> tiles) {
    final marks = [...drafts, ...adjacent];
    return Container(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            boxShadow: const [
              BoxShadow(
                  color: Colors.black54, blurRadius: 12, offset: Offset(0, 6))
            ]),
        child: Stack(children: [
          const Positioned.fill(
              child: RepaintBoundary(child: StaticArt(Timber()))),
          const SizedBox(
              width: columns * slotWidth + 34, height: rowHeight * 2 + 4),
          for (int i = 0; i < slots.length; i++)
            if (slots[i] != null)
              Positioned(
                  key: ValueKey(slots[i]),
                  left: rackPadding.left + (i % columns) * slotWidth,
                  top: rackPadding.top + (i ~/ columns) * rowHeight,
                  child: tiles[slots[i]]!),
          for (int n = 0; n < marks.length; n++)
            for (int i = 0; i < slots.length; i++)
              if (marks[n].contains(slots[i]))
                Positioned(
                    left: 17 +
                        (i % columns) * slotWidth +
                        (i % columns == 0 || !marks[n].contains(slots[i - 1])
                            ? 5
                            : 0),
                    top: 64 + (i ~/ columns) * rowHeight,
                    width: slotWidth -
                        (i % columns == 0 || !marks[n].contains(slots[i - 1])
                            ? 5
                            : 0) -
                        (i % columns == columns - 1 ||
                                !marks[n].contains(slots[i + 1])
                            ? 5
                            : 0),
                    height: 3,
                    child: IgnorePointer(
                        child: ColoredBox(
                            color: [
                      const Color(0xff60ebbd),
                      gold,
                      const Color(0xff8fcdff)
                    ][n % 3])))
        ]));
  }

  Widget opponent(int offset) {
    final seat = (p + offset) % 4;
    final pile = s['piles'][seat];
    final active = s['turn'] == seat && s['winner'] == null;
    final chip = AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: offset == 1 && pile.isNotEmpty ? 111 : 148,
        height: 45,
        padding: const EdgeInsets.only(left: 3, right: 8),
        decoration: BoxDecoration(
            color: const Color(0xd5101b25),
            borderRadius: BorderRadius.circular(25),
            border:
                Border.all(color: active ? gold : Colors.white24, width: 1.5),
            boxShadow: [
              if (active)
                const BoxShadow(color: Color(0x88ffca66), blurRadius: 9)
            ]),
        child: Row(children: [
          CustomPaint(
              size: const Size.square(38), painter: Mascot((seat + 3) % 4)),
          const SizedBox(width: 6),
          Expanded(
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: label(name(seat), 15, active ? gold : Colors.white)),
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: label('${s['hands'][seat]} taş', 11, Colors.white70))
              ]))
        ]));
    if (offset == 3 || pile.isEmpty) return chip;
    return Row(
        mainAxisSize: MainAxisSize.min,
        children: [chip, const SizedBox(width: 6), tile(pile.last, w: 32)]);
  }

  void help() {
    showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text(classic ? 'Klasik Okey' : '101 Okey'),
              scrollable: true,
              content: Text([
                'Gösterge taşının aynı renkteki bir büyüğü okeydir. 13’ten sonra 1 gelir. Okey her taşın yerine geçer. Yıldızlı sahte okey yalnızca okeyin kendi sayı ve rengini alır.',
                'Seri aynı renkten en az üç ardışık taşla kurulur. Grup aynı sayının üç veya dört farklı renginden oluşur.',
                classic
                    ? '14 taşını perlere veya yedi çifte tamamla. 12-13-1 serisi geçerlidir. Fazla taşı attığında el otomatik denetlenir.'
                    : 'Perlerini tek tek oluştur. Toplam 101 puana ulaştığında Per aç düğmesine bas. Alternatif olarak en az beş çift aç. 13’ten 1’e dönülmez. Açmadan soldan aldığın taşı açılışta kullan veya iade et. İşle düğmesi tek taşı ilk uygun pere ekler. Deste biterse en düşük puan kazanır. Açmayan 202, açan elindeki sayıların toplamını alır. Elde kalan okey 101 puan, çift açanın cezası iki kattır.',
                'Aynı sırada yan yana dizdiğin perlerin altı çizilir. Bir taşa dokunarak perin tamamını seçebilir, taşı sürükleyerek ayırabilirsin. Atmak için taşı sağdaki alana bırak. Kapalı taşı veya soldaki son taşı rafa sürükleyebilirsin.',
                if (!classic)
                  'Yan yana olmayan bir perin taşlarını seçip Per yap veya Çift yap düğmesine dokun. Her grubu ayrı oluştur. Özel gruba dokunarak grubu kaldırabilirsin. Hazır olduğunda Per aç veya Çift aç ile onayla.',
              ].join('\n\n')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Masaya dön'))
              ],
            ));
  }

  int? latest;
  bool get canDraw => turn && !s['drawn'];
  bool get acting => turn && s['drawn'] && s['winner'] == null;
  Widget fit(String t, [double size = 14, Color color = Colors.white]) =>
      FittedBox(fit: BoxFit.scaleDown, child: label(t, size, color));
  BoxDecoration well({bool lit = false, double radius = 13}) =>
      BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
              color: lit ? gold : const Color(0x50f9dfaa),
              width: lit ? 1.6 : 1),
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: lit
                  ? const [Color(0xff634832), Color(0xff33261e)]
                  : const [Color(0x9003121c), Color(0x48102025)]),
          boxShadow: [
            if (lit) const BoxShadow(color: Color(0x4affbc5a), blurRadius: 10)
          ]);
  Widget source(String action, Widget child) {
    if (!canDraw) return child;
    return DragPiece<String>(
        data: action,
        onTap: () => move(action),
        face: () => action == 'çek'
            ? stockBack(style)
            : tile(s['piles'][(p + 3) % 4].last),
        child: child);
  }

  Widget drawStack() => source(
      'çek',
      AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: 144,
          height: 69,
          decoration: well(lit: canDraw),
          child:
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            SizedBox(
                width: 52,
                height: 59,
                child: Stack(children: [
                  for (int i = 0; i < 5; i++)
                    Positioned(
                        top: 9 - i * 2.0,
                        left: 2 + i * 1.45,
                        child: stockBack(style))
                ])),
            SizedBox(
                width: 67,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  fit('Çek  •  ${s['deck']}', 16, gold),
                ]))
          ])));
  Widget markers() => SizedBox(
      width: 144,
      height: 70,
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        Column(mainAxisSize: MainAxisSize.min, children: [
          tile(s['indicator'], w: 35),
          const SizedBox(height: 6),
          fit('GÖSTERGE', 10, Colors.white70)
        ])
      ]));
  Widget discard(bool left) {
    final pile = s['piles'][left ? (p + 3) % 4 : p];
    final lit = left ? canDraw && pile.isNotEmpty : acting;
    Widget area(bool hover) => AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 144,
        height: 62,
        decoration: well(lit: lit || hover),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          if (pile.isNotEmpty)
            tile(pile.last, w: 37)
          else
            Container(
                width: 37,
                height: 47,
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: lit ? gold : Colors.white24)),
                child: Icon(left ? Icons.south_east : Icons.north_east,
                    color: lit ? gold : Colors.white38, size: 21)),
          SizedBox(
              width: 72,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                fit(left ? 'Soldan al' : 'At', 16, lit ? gold : Colors.white),
              ]))
        ]));
    if (left)
      return pile.isEmpty
          ? const SizedBox(height: 62)
          : source('sol', area(false));
    return GestureDetector(
        key: discardKey, onTap: () => move('at'), child: area(false));
  }

  Widget group(List<int> ids, double w) => Container(
      padding: const EdgeInsets.fromLTRB(4, 3, 4, 5),
      decoration: BoxDecoration(
          color: Colors.black26, borderRadius: BorderRadius.circular(6)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final t in ids)
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: .55),
              child: tile(t, w: w))
      ]));
  Widget spread(List groups, double w) => SingleChildScrollView(
      padding: const EdgeInsets.all(3),
      child: Wrap(
          spacing: 5,
          runSpacing: 3,
          children: [for (final g in groups) group(List<int>.from(g), w)]));
  void zoom() {
    final groups = s['groups'] as List;
    showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
            backgroundColor: themes[style][2],
            insetPadding: const EdgeInsets.all(14),
            child: Column(children: [
              ListTile(
                  title: Text('Açılan perler  •  ${groups.length}'),
                  trailing: IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close))),
              Expanded(
                  child: groups.isEmpty
                      ? const Center(child: Text('Henüz per açılmadı'))
                      : LayoutBuilder(
                          builder: (_, b) =>
                              spread(groups, min(33, (b.maxWidth - 40) / 13))))
            ])));
  }

  List<List<int>> adjacent = [];
  final drafts = <List<int>>[];
  void pick(int t, {bool toggle = true}) {
    if ([...drafts, ...adjacent].any((g) => g.every(selected.contains))) {
      selected.clear();
    }
    drafts.removeWhere((g) => g.contains(t));
    if (!selected.add(t) && toggle) selected.remove(t);
    if (turn) status = 'Sıra sende';
  }

  void saveGroup() {
    final g = selected.toList();
    if (drafts.any((part) => part.any(g.contains)) || rules.score(g) < 0) {
      setState(() => status = 'Geçersiz per');
      return;
    }
    if (drafts.isNotEmpty && (drafts.first.length == 2) != (g.length == 2)) {
      setState(() => status = 'Çift ve seri ayrı açılır');
      return;
    }
    setState(() {
      drafts.add(g);
      selected.clear();

      status = '';
    });
    HapticFeedback.selectionClick();
  }

  void openGroups(List<List<int>> parts) {
    if (parts.isEmpty) return;
    final command = parts.first.length == 2 ? 'çift' : 'aç';
    move('$command:${parts.map((g) => g.length).join(",")}', null,
        parts.expand((g) => g).toList());
  }

  Widget centre() {
    final groups = s['groups'] as List;
    final ids = selected;
    final mode = s['opened'][p];
    final parts = drafts.isNotEmpty && drafts.first.length == 2
        ? drafts
        : [...drafts, ...adjacent];
    final whole =
        parts.any((g) => g.length == ids.length && g.every(ids.contains));
    final isPair = parts.isNotEmpty && parts.first.length == 2;
    final pts = parts.fold<int>(0, (sum, g) => sum + rules.score(g));
    final tiles = parts.expand((g) => g).toList();
    final ready = parts.isNotEmpty &&
        tiles.length < hand.length &&
        (s['taken'] == null || tiles.contains(s['taken'])) &&
        (isPair
            ? (mode == 0
                ? parts.length >= 5
                : mode == 2 || s['opened'].contains(2))
            : mode != 2 && (mode != 0 || pts >= 101));
    final privateGroups = !classic && drafts.isNotEmpty;
    final notice = status == 'Sıra sende' && privateGroups ? '' : status;
    return Column(children: [
      SizedBox(
          height: 32,
          child: Row(children: [
            if (groups.isNotEmpty)
              GestureDetector(
                  onTap: zoom,
                  child: Row(children: [
                    const Icon(Icons.zoom_out_map, size: 17, color: gold),
                    const SizedBox(width: 5),
                    fit('AÇILAN PERLER', 11, gold),
                    label('  ${groups.length}', 12, gold)
                  ])),
            Expanded(child: Center(child: fit(notice, 14))),
            if (!classic || parts.isNotEmpty)
              Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: well(radius: 8),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (privateGroups)
                      const Padding(
                          padding: EdgeInsets.only(right: 5),
                          child:
                              Icon(Icons.lock_outline, size: 13, color: gold)),
                    label(
                        '${parts.length} ${isPair ? "çift" : "per"}', 13, gold),
                    if (!classic && !isPair) ...[
                      const SizedBox(width: 9),
                      label('$pts puan', 13,
                          ready ? const Color(0xff89ffd2) : Colors.white)
                    ]
                  ]))
          ])),
      Expanded(
          child: Builder(
              key: meldKey,
              builder: (_) {
                if (classic)
                  return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [markers(), drawStack()]);
                return Container(
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    decoration: BoxDecoration(
                        color: Colors.black12,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white12)),
                    child: Column(children: [
                      if (groups.isNotEmpty)
                        Expanded(
                            child: spread(groups, privateGroups ? 19 : 24)),
                      if (privateGroups)
                        Expanded(
                            child: Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                    color: Colors.black12,
                                    borderRadius: BorderRadius.circular(10)),
                                child: Center(
                                    child: SingleChildScrollView(
                                        child: Wrap(
                                            alignment: WrapAlignment.center,
                                            spacing: 5,
                                            runSpacing: 4,
                                            children: [
                                      for (final g in drafts)
                                        GestureDetector(
                                            onTap: () => setState(() {
                                                  drafts.remove(g);
                                                }),
                                            child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 3),
                                                decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            7),
                                                    border: Border.all(
                                                        color: drafts
                                                                .contains(g)
                                                            ? gold
                                                            : Colors.white24)),
                                                child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      group(
                                                          g,
                                                          groups.isEmpty
                                                              ? 24
                                                              : 19),
                                                      if (!isPair)
                                                        label(
                                                            ' ${rules.score(g)} ',
                                                            12,
                                                            gold),
                                                      const Icon(Icons.close,
                                                          size: 14,
                                                          color: Colors.white70)
                                                    ])))
                                    ])))))
                    ]));
              })),
      SizedBox(
          height: 49,
          child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (s['winner'] != null) ...[
                  if (s['scores'] != null)
                    button(
                        'Puanlar',
                        () => showDialog<void>(
                            context: context,
                            builder: (ctx) => SimpleDialog(
                                    title: const Text('El puanları'),
                                    children: [
                                      for (int seat = 0; seat < 4; seat++)
                                        ListTile(
                                            title: Text(name(seat)),
                                            trailing: Text(
                                                s['scores'][seat].toString()))
                                    ]))),
                  button('Lobi', leave, true)
                ] else ...[
                  if (turn && s['taken'] != null)
                    button('İade', () => move('iade')),
                  if (!classic) ...[
                    if (ids.isNotEmpty || drafts.isNotEmpty)
                      button(
                          'Temizle',
                          () => setState(() {
                                selected.clear();
                                drafts.clear();

                                status = '';
                              })),
                    if (ids.length >= 2 && !whole)
                      button(
                          ids.length == 2 ? 'Çift yap' : 'Per yap', saveGroup),
                    if (acting && parts.isNotEmpty && (ids.isEmpty || whole))
                      button(isPair ? 'Çift aç' : 'Per aç',
                          () => openGroups(parts), ready),
                    if (acting && mode != 0 && ids.length == 1)
                      button('İşle', () => move('işle'), true),
                  ],
                ]
              ])))
    ]);
  }

  Widget table() {
    adjacent = rackMelds(rules, slots, columns, drafts);
    return Column(children: [
      Container(
          height: 51,
          padding: const EdgeInsets.symmetric(horizontal: 7),
          decoration: const BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xff203340), Color(0xff0c1720)]),
              border: Border(
                  bottom: BorderSide(color: Color(0xffaa8150), width: 2))),
          child: Stack(alignment: Alignment.center, children: [
            Row(children: [
              button('Çık', leave),
              IconButton(
                  tooltip: 'Nasıl oynanır?',
                  onPressed: help,
                  icon: const Icon(Icons.help_outline, color: gold)),
              label(classic ? 'KLASİK' : '101 OKEY', 17, gold),
              const Spacer(),
              if (online) label(room),
              IconButton(
                  tooltip: 'Masa rengi',
                  onPressed: () => changeStyle((style + 1) % 3),
                  icon: const Icon(Icons.palette_outlined, color: gold)),
              balance
            ]),
            opponent(2)
          ])),
      Expanded(
          child: Row(children: [
        SizedBox(
            width: 166,
            child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  opponent(3),
                  if (!classic) markers(),
                  discard(true)
                ])),
        Expanded(child: centre()),
        SizedBox(
            width: 166,
            child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  opponent(1),
                  if (!classic) drawStack(),
                  discard(false)
                ]))
      ])),
      RepaintBoundary(key: rackKey, child: rack()),
      const SizedBox(height: 6)
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      resizeToAvoidBottomInset: false,
      body: board == null
          ? Stack(children: [
              Positioned.fill(
                  child: RepaintBoundary(
                      child: CustomPaint(painter: SurfaceArt(style, true)))),
              boardFit(lobby())
            ])
          : DragBoard(
              key: ValueKey(epoch),
              background:
                  RepaintBoundary(child: StaticArt(SurfaceArt(style, false))),
              rack: rackKey,
              discard: discardKey,
              meld: meldKey,
              onDrop: drop,
              canDiscard: acting,
              canMeld: !classic,
              child: RepaintBoundary(child: table())));
}
