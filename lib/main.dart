import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'rules.dart';

const gold = Color(0xfff4cd85);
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
      home: Game(prefs),
    ),
  );
}

class Game extends StatefulWidget {
  final SharedPreferences prefs;
  const Game(this.prefs, {super.key});
  @override
  State<Game> createState() => _GameState();
}

class _GameState extends State<Game> {
  final rng = Random.secure();
  final code = TextEditingController();
  final http = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  final selected = <int>{};
  final slots = List<int?>.filled(24, null);
  late int coins = widget.prefs.getInt('coins') ?? 1000;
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
    code.dispose();
    super.dispose();
  }

  void leave() {
    timer?.cancel();
    epoch++;
    setState(() {
      local = board = null;
      room = token = status = '';
      p = count = 0;
      busy = false;
      selected.clear();
      slots.fillRange(0, 24, null);
    });
  }

  void update(StateMap next) {
    final previous = board;
    board = next;
    final h = hand;
    for (int i = 0; i < 24; i++) {
      if (!h.contains(slots[i])) slots[i] = null;
    }
    for (final t in h) {
      if (!slots.contains(t)) slots[slots.indexOf(null)] = t;
    }
    selected.removeWhere((t) => !h.contains(t));
    if (s['winner'] != null) {
      timer?.cancel();
      final winner = s['winner'];
      final paid = online && widget.prefs.getString('paid') == token;
      if (previous?['winner'] == null && winner != -1 && !paid) {
        if (online) widget.prefs.setString('paid', token);
        coins = max(0, coins + (winner == p ? 75 : -25));
        widget.prefs.setInt('coins', coins);
      }
      status = winner == -1
          ? 'Taşlar bitti • Berabere'
          : winner == p
              ? 'Kazandın  +75 jeton'
              : '${name(winner)} kazandı  −25 jeton';
    } else if (previous?['rev'] != s['rev']) {
      status = turn
          ? s['drawn']
              ? 'Taş seç ve sağa bırak'
              : 'Ortadan veya soldan çek'
          : '${name(s['turn'])} oynuyor';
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
    final resume = op == 'join' && widget.prefs.getString('room') == key
        ? widget.prefs.getString('token')
        : null;
    setState(() => busy = true);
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
          widget.prefs.remove('room');
        if (op == 'poll' && res.statusCode == 404) timer?.cancel();
        setState(
          () => status = res.statusCode == 409
              ? 'Masa dolu veya hamle güncel değil'
              : 'Masaya erişilemedi',
        );
        return;
      }
      final b = jsonDecode(body);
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
          widget.prefs.setString('token', token);
          widget.prefs.setString('room', room);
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
      if (mounted && e == epoch) setState(() => busy = false);
    }
  }

  Future<void> move(String action, [int? t]) async {
    if (!turn || busy) return;
    final ids = t != null
        ? [t]
        : ['sol', 'çek', 'iade'].contains(action)
            ? <int>[]
            : selected.toList();
    if (online) {
      await request('move', action, ids);
      return;
    }
    final e = epoch;
    final game = Rules(local!);
    final err = game.play(0, action, ids);
    if (err != null) {
      setState(() => status = err);
      return;
    }
    setState(() {
      selected.clear();
      update(view(local!, 0));
    });
    while (!turn && s['winner'] == null) {
      await Future.delayed(const Duration(milliseconds: 550));
      if (!mounted || e != epoch) return;
      setState(() {
        game.bot();
        update(view(local!, 0));
      });
    }
  }

  void sort(bool byNumber) {
    final a = hand;
    int key(int t) => byNumber ? rules.n(t) * 5 + rules.c(t) : rules.face(t);
    a.sort((x, y) => key(x).compareTo(key(y)));
    setState(() {
      slots.fillRange(0, 24, null);
      slots.setAll(0, a);
    });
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
  Widget button(String text, VoidCallback tap, [bool active = false]) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: TextButton(
          style: TextButton.styleFrom(
            backgroundColor: active ? gold : Colors.white10,
            foregroundColor: active ? const Color(0xff22201a) : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: tap,
          child: Text(text),
        ),
      );
  Widget get balance => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.monetization_on, color: gold, size: 20),
          label(' $coins', 16, gold),
        ],
      );
  Widget lobby() => AbsorbPointer(
      absorbing: busy && room.isEmpty,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.spa_outlined, color: gold, size: 44),
          label('S E D İ R', 35, gold),
          label('O K E Y     •     D Ö R T   K İ Ş İ', 12),
          const SizedBox(height: 18),
          if (room.isNotEmpty) ...[
            label('Masa kodu   $room', 26, gold),
            label('$count / 4 oyuncu • Arkadaşların bekleniyor'),
            button('Kodu kopyala', () async {
              await Clipboard.setData(ClipboardData(text: room));
              if (mounted) setState(() => status = 'Masa kodu kopyalandı');
            }),
            button('Masadan ayrıl', leave),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                button(
                  'Botlarla oyna',
                  () => setState(() => online = false),
                  !online,
                ),
                button('Arkadaşlarla', () => setState(() => online = true),
                    online),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                button('101 Okey', () => setState(() => classic = false),
                    !classic),
                button(
                  'Klasik Okey',
                  () => setState(() => classic = true),
                  classic,
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                button(online ? 'Masa kur' : 'Oyuna başla', start, true),
                if (online) ...[
                  SizedBox(
                    width: 145,
                    child: TextField(
                      controller: code,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(8),
                      ],
                      decoration: const InputDecoration(hintText: 'Masa kodu'),
                    ),
                  ),
                  button('Katıl', () => request('join')),
                ],
              ],
            ),
            balance,
            label(
              'Galibiyet +75   •   Yenilgi −25   •   Sanal jeton',
              12,
              Colors.white70,
            ),
          ],
          label(busy ? 'Bağlanıyor…' : status, 14, gold),
        ],
      ));
  Widget tile(int t, {double w = 42}) {
    final color = [
      const Color(0xff20242b),
      const Color(0xffc03228),
      const Color(0xff135399),
      const Color(0xffce7200),
    ][rules.c(t)];
    return Container(
      width: w,
      height: w * 1.26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(w * .13),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, Color(0xfff9edcf), Color(0xffdfc698)],
        ),
        border: Border.all(
          color: selected.contains(t) ? Colors.amber : const Color(0xfffff4da),
          width: selected.contains(t) ? 3 : 1,
        ),
        boxShadow: const [
          BoxShadow(offset: Offset(0, 3), color: Color(0xff987851)),
          BoxShadow(offset: Offset(1, 5), blurRadius: 4, color: Colors.black45),
        ],
      ),
      child: FittedBox(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              t >= 104 ? '★' : '${rules.n(t)}',
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w900,
                fontSize: w * .73,
                height: 1.06,
              ),
            ),
            Icon(
              rules.joker(t) ? Icons.diamond : Icons.circle,
              color: color,
              size: w * .19,
            ),
          ],
        ),
      ),
    );
  }

  Widget slot(int i) {
    final t = slots[i];
    return DragTarget<int>(
      onAcceptWithDetails: (d) {
        final j = slots.indexOf(d.data);
        if (j >= 0)
          setState(() {
            slots[j] = t;
            slots[i] = d.data;
          });
      },
      builder: (_, a, b) => Container(
        width: 53,
        height: 60,
        color: a.isEmpty ? Colors.transparent : Colors.white24,
        alignment: Alignment.center,
        child: t == null
            ? null
            : Draggable<int>(
                data: t,
                feedback: Material(
                  type: MaterialType.transparency,
                  child: tile(t),
                ),
                childWhenDragging: Opacity(opacity: .25, child: tile(t)),
                child: GestureDetector(
                  onTap: () => setState(
                    () => selected.add(t) ? null : selected.remove(t),
                  ),
                  child: Transform.translate(
                    offset: Offset(0, selected.contains(t) ? -6 : 0),
                    child: tile(t),
                  ),
                ),
              ),
      ),
    );
  }

  Widget rack() => Container(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xffb07849), width: 3),
          gradient: const LinearGradient(
            colors: [
              Color(0xff87502e),
              Color(0xff462517),
              Color(0xff804124),
              Color(0xff452417),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 12)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int r = 0; r < 2; r++)
              Container(
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Color(0xffdfaa68), width: 5),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [for (int i = 0; i < 12; i++) slot(r * 12 + i)],
                ),
              ),
          ],
        ),
      );
  Widget opponent(int offset) {
    final seat = (p + offset) % 4;
    final pile = s['piles'][seat];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    color: s['turn'] == seat ? gold : Colors.white12)),
            child: SizedBox(
                width: 130,
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: label(
                      '${name(seat)}   ·   ${s['hands'][seat]}',
                      15,
                      s['turn'] == seat ? gold : Colors.white70,
                    )))),
        if (pile.isNotEmpty)
          GestureDetector(
            onTap: offset == 3 ? () => move('sol') : null,
            child: tile(pile.last, w: 27),
          ),
      ],
    );
  }

  void help() {
    showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text(classic ? 'Klasik Okey' : '101 Okey'),
              scrollable: true,
              content: Text([
                'Gösterge taşının aynı renkteki bir büyüğü okeydir. 13’ten sonra 1 gelir. Elmas işaretli okey her taşın yerine geçer. Yıldızlı sahte okey yalnızca okeyin kendi sayı ve rengini alır.',
                'Seri aynı renkten en az üç ardışık taşla kurulur. Grup aynı sayının üç veya dört farklı renginden oluşur.',
                classic
                    ? '14 taşını perlere veya yedi çifte tamamla. 12-13-1 serisi geçerlidir. Fazla taşı attığında el otomatik denetlenir.'
                    : 'Toplamı en az 101 olan perlerin hepsini seç ve Per aç düğmesine bas. Alternatif olarak en az beş çift aç. 13’ten 1’e dönülmez. Açmadan soldan aldığın taşı açılışta kullan veya iade et. İşle düğmesi tek taşı ilk uygun pere ekler. Deste biterse en düşük puan kazanır. Açmayan 202, açan elindeki sayıların toplamını alır. Elde kalan okey 101 puan, çift açanın cezası iki kattır.',
                'Taşları sürükleyerek diz. Sol oyuncunun son taşına dokunarak onu alabilir veya ortadan çekebilirsin. Atmak için taşı sağdaki kutuya bırak.',
              ].join('\n\n')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Masaya dön'))
              ],
            ));
  }

  Widget table() => Column(
        children: [
          Row(
            children: [
              button('Çık', leave),
              IconButton(
                  onPressed: help,
                  tooltip: 'Nasıl oynanır?',
                  icon: const Icon(Icons.help_outline, color: gold)),
              label(classic ? 'KLASİK' : '101 OKEY', 18, gold),
              const Spacer(),
              Flexible(flex: 8, child: FittedBox(child: label(status))),
              const Spacer(),
              if (online) label('$room   '),
              balance,
              const SizedBox(width: 16),
            ],
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                opponent(3),
                SizedBox(
                  width: 440,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      opponent(2),
                      Flexible(
                        child: SingleChildScrollView(
                          child: Wrap(
                            spacing: 10,
                            runSpacing: 6,
                            children: [
                              for (final g in s['groups'])
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [for (final t in g) tile(t, w: 21)],
                                ),
                            ],
                          ),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (s['scores'] != null)
                            button(
                                'Puanlar',
                                () => showDialog<void>(
                                    context: context,
                                    builder: (ctx) => SimpleDialog(
                                            title: const Text('El puanları'),
                                            children: [
                                              for (int seat = 0;
                                                  seat < 4;
                                                  seat++)
                                                ListTile(
                                                    title: Text(name(seat)),
                                                    trailing: Text(s['scores']
                                                            [seat]
                                                        .toString()))
                                            ])))
                          else
                            tile(s['indicator'], w: 32),
                          button(
                            'Çek  •  ${s['deck']}',
                            () => move('çek'),
                            turn && !s['drawn'],
                          ),
                          if (s['taken'] != null)
                            button('İade', () => move('iade')),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    opponent(1),
                    DragTarget<int>(
                      onAcceptWithDetails: (d) => move('at', d.data),
                      builder: (_, a, b) => Container(
                        width: 82,
                        height: 56,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: a.isEmpty ? Colors.black26 : Colors.white30,
                          border: Border.all(color: gold),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: s['piles'][p].isEmpty
                            ? label('At →', 16, gold)
                            : tile(s['piles'][p].last, w: 32),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected.isNotEmpty)
                    button('${selected.length} seçili ×',
                        () => setState(selected.clear)),
                  button('Seri diz', () => sort(false)),
                  button('Çift diz', () => sort(true)),
                  if (!classic) ...[
                    button('Per aç', () => move('aç')),
                    button('Çift aç', () => move('çift')),
                    button('İşle', () => move('işle')),
                  ],
                  if (s['winner'] == null)
                    button('Taş at', () => move('at'), turn && s['drawn'])
                  else
                    button('Lobi', leave, true),
                ],
              )),
          rack(),
          const SizedBox(height: 6),
        ],
      );
  @override
  Widget build(BuildContext context) => Scaffold(
        resizeToAvoidBottomInset: false,
        body: Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              radius: .85,
              colors: [Color(0xff17635a), Color(0xff082e30), Color(0xff061c22)],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: FittedBox(
                child: SizedBox(
                  width: 820,
                  height: 400,
                  child: board == null ? lobby() : table(),
                ),
              ),
            ),
          ),
        ),
      );
}
