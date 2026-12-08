import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../data/auth_service.dart';
import '../data/online_game_service.dart';
import '../data/supabase_config.dart';
import '../domain/game_mode.dart';
import 'local_bot_table_screen.dart';

const gold = Color(0xFFD8B66A);
const panel = Color(0xFF102A24);

class OkeyAppShell extends StatelessWidget {
  const OkeyAppShell({super.key});
  @override
  Widget build(BuildContext context) {
    if (!OkeySupabaseConfig.isConfigured) {
      return const Scaffold(body: Center(child: Padding(padding: EdgeInsets.all(28), child: Text('OKEY\n\nHesap ve çevrimiçi masa sistemini etkinleştirmek için Supabase Project URL ve Publishable key gerekiyor.', textAlign: TextAlign.center, style: TextStyle(fontSize: 18)))));
    }
    return StreamBuilder<AuthState>(
      stream: OkeyAuthService().authChanges,
      initialData: AuthState(AuthChangeEvent.initialSession, Supabase.instance.client.auth.currentSession),
      builder: (context, snapshot) => snapshot.data?.session == null ? const AuthScreen() : const LobbyScreen(),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}
class _AuthScreenState extends State<AuthScreen> {
  final email = TextEditingController(), password = TextEditingController(), name = TextEditingController();
  bool register = false, busy = false;
  String? error;
  String? info;
  @override
  void dispose() { email.dispose(); password.dispose(); name.dispose(); super.dispose(); }
  Future<void> submit() async {
    setState(() { busy = true; error = null; info = null; });
    try {
      if (register) {
        final response = await OkeyAuthService().signUp(
          email: email.text,
          password: password.text,
          displayName: name.text,
        );
        if (response.session == null && mounted) {
          setState(() {
            register = false;
            info = 'Hesabın oluşturuldu. E-posta adresine gönderilen doğrulama bağlantısını aç, ardından giriş yap.';
          });
        }
      } else {
        await OkeyAuthService().signIn(email: email.text, password: password.text);
      }
    } on AuthException catch (e) {
      final message = e.message;
      error = message.contains('For security purposes') ||
              message.contains('over_email_send_rate_limit')
          ? 'E-posta gönderim sınırı nedeniyle yeni doğrulama gönderilemedi. Gelen kutunu ve spam klasörünü kontrol et; hesabın daha önce oluşturulmuş olabilir.'
          : message;
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => busy = false);
  }
  @override
  Widget build(BuildContext context) => Scaffold(body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const Icon(Icons.grid_view_rounded, color: gold, size: 58),
    const SizedBox(height: 12),
    const Text('OKEY', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 4)),
    const SizedBox(height: 28),
    if (register) TextField(controller: name, decoration: const InputDecoration(labelText: 'Görünen ad', prefixIcon: Icon(Icons.person_outline))),
    if (register) const SizedBox(height: 12),
    TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'E-posta', prefixIcon: Icon(Icons.email_outlined))),
    const SizedBox(height: 12),
    TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Şifre', prefixIcon: Icon(Icons.lock_outline))),
    if (info != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(info!, style: const TextStyle(color: Colors.greenAccent))),
    if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
    const SizedBox(height: 20),
    FilledButton(onPressed: busy ? null : submit, style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: const Color(0xFF081D19), padding: const EdgeInsets.all(16)), child: busy ? const CircularProgressIndicator() : Text(register ? 'Hesap oluştur' : 'Giriş yap')),
    TextButton(onPressed: busy ? null : () => setState(() { register = !register; error = null; info = null; }), child: Text(register ? 'Giriş ekranına dön' : 'Yeni hesap oluştur')),
  ]))))));
}

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});
  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}
class _LobbyScreenState extends State<LobbyScreen> {
  bool busy = false;
  String? error;
  late Future<int> walletFuture;
  @override
  void initState() {
    super.initState();
    walletFuture = loadCoins();
  }
  Future<int> loadCoins() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return 0;
    final row = await Supabase.instance.client
        .from('wallets')
        .select('coins')
        .eq('user_id', userId)
        .maybeSingle();
    return (row?['coins'] as num?)?.toInt() ?? 0;
  }
  Future<void> enterBots(GameMode mode) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => LocalBotTableScreen(mode: mode)),
    );
  }

  Future<void> enter(GameMode mode) async {
    final controller = TextEditingController();
    final room = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Çevrimiçi masa'),
      content: TextField(controller: controller, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Masa kodu', hintText: 'Boş bırak: masa oluştur')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Devam'))],
    ));
    controller.dispose();
    if (room == null || !mounted) return;
    final roomId = room.isEmpty ? 'OK${Random.secure().nextInt(900000) + 100000}' : room.toUpperCase();
    setState(() { busy = true; error = null; });
    try {
      final authSession = Supabase.instance.client.auth.currentSession;
      if (authSession == null) throw StateError('Oturum süresi dolmuş. Yeniden giriş yap.');
      final session = await OnlineGameService().joinRoom(
        roomId: roomId,
        accessToken: authSession.accessToken,
        mode: mode,
      );
      if (mounted) await Navigator.push(context, MaterialPageRoute(builder: (_) => RoomScreen(session: session, mode: mode)));
    } catch (e) { error = e.toString(); }
    if (mounted) setState(() => busy = false);
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('OKEY', style: TextStyle(letterSpacing: 3, fontWeight: FontWeight.w900)), actions: [IconButton(onPressed: () => OkeyAuthService().signOut(), icon: const Icon(Icons.logout), tooltip: 'Çıkış yap')]),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF17483B), Color(0xFF0D2C25)]), borderRadius: BorderRadius.circular(24), border: Border.all(color: gold.withValues(alpha: .35))), child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('MASA SENİ BEKLİYOR', style: TextStyle(color: gold, fontWeight: FontWeight.w800, letterSpacing: 2)),
        SizedBox(height: 12), Text('Ustalığını\nmasaya taşı.', style: TextStyle(fontSize: 30, height: 1.1, fontWeight: FontWeight.w900)),
        SizedBox(height: 10), Text('Dört kişilik çevrimiçi oyun. Sanal çiplerle rekabet.', style: TextStyle(color: Colors.white70)),
      ])),
      const SizedBox(height: 28),
      const Text('OYUN MODUNU SEÇ', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
      const SizedBox(height: 14),
      modeTile('Klasik Okey', 'Geleneksel 4 kişilik masa', Icons.style_rounded, () => enter(GameMode.classic)),
      const SizedBox(height: 7),
      modeTile('Robotlarla dene', 'Klasik Okey • 3 robot • yatay masa', Icons.smart_toy_rounded, () => enterBots(GameMode.classic)),
      const SizedBox(height: 12),
      modeTile('101 Okey', 'Per aç, taş işle, 101 oyna', Icons.stacked_bar_chart_rounded, () => enter(GameMode.okey101)),
      const SizedBox(height: 7),
      modeTile('Robotlarla dene', '101 Okey • 3 robot • yatay masa', Icons.smart_toy_rounded, () => enterBots(GameMode.okey101)),
      if (busy) const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator())),
      if (error != null) Text(error!, style: const TextStyle(color: Colors.redAccent)),
      const SizedBox(height: 18),
      FutureBuilder<int>(
        future: walletFuture,
        builder: (context, snapshot) => Card(
          color: panel,
          child: ListTile(
            leading: const Icon(Icons.monetization_on_outlined, color: gold),
            title: const Text('Sanal çip bakiyesi'),
            subtitle: Text(snapshot.hasError ? 'Bakiye alınamadı' : snapshot.hasData ? '${snapshot.data} çip' : 'Bakiye yükleniyor…'),
            trailing: IconButton(
              tooltip: 'Yenile',
              onPressed: () => setState(() => walletFuture = loadCoins()),
              icon: const Icon(Icons.refresh, color: gold),
            ),
          ),
        ),
      ),
    ]),
  );
  Widget modeTile(String title, String subtitle, IconData icon, VoidCallback action) => Card(color: panel, child: ListTile(enabled: !busy, onTap: action, leading: Icon(icon, color: gold, size: 30), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)), subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right, color: gold)));
}

class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key, required this.session, required this.mode});
  final OnlineRoomSession session;
  final GameMode mode;
  @override
  State<RoomScreen> createState() => _RoomScreenState();
}
class _RoomScreenState extends State<RoomScreen> {
  final service = OnlineGameService();
  WebSocketChannel? channel;
  StreamSubscription<dynamic>? subscription;
  Timer? reconnectTimer;
  bool disposed = false;
  bool connecting = false;
  Map<String, dynamic> state = {'status': 'waiting', 'players': []};
  List<dynamic> hand = [];
  bool busy = false;
  String? error;
  final Set<String> selectedTileIds = {};
  final List<List<String>> draftMelds = [];
  final Map<String, Map<String, dynamic>> jokerAssignments = {};
  int? selectedMeldIndex;
  @override
  void initState() { super.initState(); connect(); }
  Future<void> connect() async {
    if (disposed || connecting) return;
    connecting = true;
    try {
      await subscription?.cancel();
      channel?.sink.close();
      channel = service.connect(widget.session);
      subscription = channel!.stream.listen((event) {
        final data = Map<String, dynamic>.from(jsonDecode(event as String) as Map);
        if (!mounted) return;
        setState(() {
          state = Map<String, dynamic>.from(data['state'] as Map? ?? state);
          hand = List<dynamic>.from(data['hand'] as List? ?? hand);
          error = null;
        });
      }, onError: (Object e) {
        if (mounted) setState(() => error = 'Bağlantı kesildi, yeniden bağlanılıyor…');
        scheduleReconnect();
      }, onDone: scheduleReconnect);
      final result = await service.getRoom(widget.session.roomId);
      if (mounted) setState(() => state = Map<String, dynamic>.from(result['state'] as Map? ?? state));
    } catch (e) {
      if (mounted) setState(() => error = 'Bağlantı kurulamadı, yeniden deneniyor…');
      scheduleReconnect();
    } finally {
      connecting = false;
    }
  }
  void scheduleReconnect() {
    if (disposed || reconnectTimer?.isActive == true) return;
    reconnectTimer = Timer(const Duration(seconds: 2), () {
      reconnectTimer = null;
      connect();
    });
  }
  Future<void> act(String type, [Map<String, dynamic> payload = const {}]) async {
    setState(() { busy = true; error = null; });
    try {
      final result = await service.sendAction(widget.session, type: type, payload: payload);
      if (mounted) setState(() { state = Map<String, dynamic>.from(result['state'] as Map? ?? state); hand = List<dynamic>.from(result['hand'] as List? ?? hand); selectedTileIds.clear(); if (type == 'open') draftMelds.clear(); });
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    if (mounted) setState(() => busy = false);
  }
  Future<void> assignSelectedJoker() async {
    if (selectedTileIds.length != 1) return;
    final tileId = selectedTileIds.first;
    final rawTile = hand.cast<Map>().firstWhere(
      (tile) => tile['id'].toString() == tileId,
      orElse: () => <String, dynamic>{},
    );
    final joker = Map<String, dynamic>.from(state['joker'] as Map? ?? {});
    if (rawTile.isEmpty || rawTile['falseJoker'] == true ||
        rawTile['color'] != joker['color'] ||
        rawTile['number'] != joker['number']) {
      setState(() => error = 'Yalnızca gerçek okey taşına yüz atanabilir.');
      return;
    }
    var color = 'red';
    var number = 1;
    final assignment = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Okey taşının temsil edeceği yüz'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              value: color,
              decoration: const InputDecoration(labelText: 'Renk'),
              items: const ['red', 'blue', 'black', 'yellow']
                  .map((value) => DropdownMenuItem(value: value, child: Text(value)))
                  .toList(),
              onChanged: (value) {
                if (value != null) setDialogState(() => color = value);
              },
            ),
            DropdownButtonFormField<int>(
              value: number,
              decoration: const InputDecoration(labelText: 'Sayı'),
              items: List.generate(13, (index) => index + 1)
                  .map((value) => DropdownMenuItem(value: value, child: Text('$value')))
                  .toList(),
              onChanged: (value) {
                if (value != null) setDialogState(() => number = value);
              },
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, {'color': color, 'number': number}), child: const Text('Ata')),
          ],
        ),
      ),
    );
    if (assignment != null && mounted) {
      setState(() => jokerAssignments[tileId] = assignment);
    }
  }

  Future<void> start() async {
    setState(() { busy = true; error = null; });
    try {
      final result = await service.startGame(widget.session);
      if (mounted) setState(() { state = Map<String, dynamic>.from(result['state'] as Map); hand = List<dynamic>.from(result['hand'] as List); });
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    if (mounted) setState(() => busy = false);
  }
  @override
  void dispose() {
    disposed = true;
    reconnectTimer?.cancel();
    subscription?.cancel();
    channel?.sink.close();
    service.close();
    super.dispose();
  }
  String tileLabel(Map tile) {
    if (tile['falseJoker'] == true) return '★';
    const names = {'red': 'K', 'blue': 'M', 'black': 'S', 'yellow': 'A'};
    return '${names[tile['color']] ?? '?'}${tile['number'] ?? ''}';
  }
  @override
  Widget build(BuildContext context) {
    final players = List<dynamic>.from(state['players'] as List? ?? []);
    final status = state['status']?.toString() ?? 'waiting';
    final myTurn = state['turn'] == widget.session.seat;
    return Scaffold(appBar: AppBar(
      title: Text('Masa ${widget.session.roomId}'),
      actions: [
        IconButton(
          tooltip: 'Masa kodunu kopyala',
          icon: const Icon(Icons.copy),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: widget.session.roomId));
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Masa kodu kopyalandı')),
            );
          },
        ),
      ],
    ), body: ListView(padding: const EdgeInsets.all(16), children: [
      Card(color: panel, child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.mode == GameMode.classic ? 'KLASİK OKEY' : '101 OKEY', style: const TextStyle(color: gold, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        Text(status == 'waiting' ? 'Oyuncular bekleniyor' : status == 'finished' ? 'El tamamlandı' : 'Oyun devam ediyor', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        Text('Masa: ${widget.session.roomId}  •  Koltuk: ${widget.session.seat + 1}', style: const TextStyle(color: Colors.white60)),
        const SizedBox(height: 12),
        Wrap(spacing: 6, children: List.generate(4, (i) {
          final matches = players.where((p) => p['seat'] == i);
          final occupied = matches.isNotEmpty;
          return Chip(avatar: Icon(occupied ? Icons.person : Icons.person_outline, size: 17), label: Text(occupied ? 'Oyuncu ${i + 1}' : 'Boş koltuk ${i + 1}'));
        })),
        if (status == 'waiting') ...[
          const SizedBox(height: 10),
          FilledButton(onPressed: busy || players.length != 4 ? null : start, child: Text(busy ? 'Bekle…' : 'Oyunu başlat (4/4)')),
          const Text('Masa kodunu paylaş. Başlamak için dört oyuncu gerekir.', style: TextStyle(color: Colors.white54, fontSize: 11)),
        ],
      ]))),
      if (status == 'playing') ...[
        Card(color: const Color(0xFF17483B), child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [
          Text(myTurn ? 'SIRA SENDE' : 'Sıra: Koltuk ${(state['turn'] as int? ?? -1) + 1}', style: TextStyle(color: myTurn ? gold : Colors.white70, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text('Gösterge: ${state['indicator'] == null ? '-' : tileLabel(Map.from(state['indicator'] as Map))}   •   Orta: ${state['wallCount'] ?? 0}'),
          Wrap(spacing: 8, children: [
            OutlinedButton(onPressed: busy || !myTurn || state['phase'] != 'draw' ? null : () => act('draw'), child: const Text('Ortadan çek')),
            OutlinedButton(onPressed: busy || !myTurn || state['phase'] != 'draw' ? null : () => act('draw', {'source': 'discard'}), child: const Text('Yerden çek')),
          ]),
        ]))),
        const Text('ELİNDEKİ TAŞLAR', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white70)),
        const SizedBox(height: 10),
        Wrap(spacing: 5, runSpacing: 7, children: hand.map((raw) {
          final tile = Map<String, dynamic>.from(raw as Map);
          final tileColor = switch (tile['color']) {'red' => Colors.redAccent, 'blue' => Colors.lightBlueAccent, 'black' => Colors.black, 'yellow' => Colors.amber, _ => gold};
          final selected = selectedTileIds.contains(tile['id'].toString());
          return InkWell(
            onTap: busy || !myTurn || state['phase'] != 'discard' ? null : () {
              if (widget.mode == GameMode.okey101) {
                setState(() { if (selected) { selectedTileIds.remove(tile['id'].toString()); } else { selectedTileIds.add(tile['id'].toString()); } });
              } else {
                act('discard', {'tileId': tile['id']});
              }
            },
            child: Container(width: 42, height: 58, alignment: Alignment.center,
              decoration: BoxDecoration(color: selected ? gold : const Color(0xFFF4EBD5), borderRadius: BorderRadius.circular(7), border: Border.all(color: selected ? Colors.white : gold, width: selected ? 2 : 1)),
              child: Text(tileLabel(tile), style: TextStyle(color: selected ? Colors.black : tileColor, fontWeight: FontWeight.w900, fontSize: 15))));

        }).toList()),
        if (widget.mode == GameMode.okey101) ...[
          const SizedBox(height: 16),
          Card(color: panel, child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('101 PER İŞLEMLERİ', style: TextStyle(color: gold, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text('Seçili taş: ${selectedTileIds.length}', style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton(onPressed: busy || selectedTileIds.length < 3 ? null : () => setState(() { draftMelds.add(selectedTileIds.toList()); selectedTileIds.clear(); }), child: const Text('Peri listeye ekle')),
              FilledButton.tonal(onPressed: busy || !myTurn || (draftMelds.isEmpty && selectedTileIds.length < 3) ? null : () {
                final groups = [...draftMelds, if (selectedTileIds.isNotEmpty) selectedTileIds.toList()];
                act('open', {'melds': groups.map((ids) => {
                  'tileIds': ids,
                  'jokerAssignments': {for (final id in ids) if (jokerAssignments.containsKey(id)) id: jokerAssignments[id]},
                }).toList()});
              }, child: Text('Açılışı gönder (${draftMelds.length + (selectedTileIds.isNotEmpty ? 1 : 0)} per)')),
              OutlinedButton(onPressed: busy || selectedTileIds.length != 1 ? null : assignSelectedJoker, child: const Text('Okey taşına yüz ata')),
              OutlinedButton(onPressed: busy || !myTurn || selectedTileIds.isEmpty || selectedMeldIndex == null ? null : () => act('extend', {'meldIndex': selectedMeldIndex, 'tileIds': selectedTileIds.toList(), 'jokerAssignments': {for (final id in selectedTileIds) if (jokerAssignments.containsKey(id)) id: jokerAssignments[id]}}), child: const Text('Seçili pere taş işle')),
              OutlinedButton(onPressed: busy || !myTurn || selectedTileIds.length != 1 ? null : () => act('discard', {'tileId': selectedTileIds.first}), child: const Text('Seçili taşı at')),
              TextButton(onPressed: () => setState(() { selectedTileIds.clear(); draftMelds.clear(); selectedMeldIndex = null; }), child: const Text('Seçimi temizle')),
              if (draftMelds.isNotEmpty) Text('Hazırlanan perler: ${draftMelds.length}', style: const TextStyle(color: gold, fontSize: 12)),
            ]),
            const Divider(color: Colors.white24),
            const Text('MASADAKİ PERLER', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            if ((state['melds'] as List? ?? []).isEmpty)
              const Text('Henüz açılmış per yok.', style: TextStyle(color: Colors.white54))
            else
              ...List.generate((state['melds'] as List).length, (index) {
                final meld = Map<String, dynamic>.from((state['melds'] as List)[index] as Map);
                final tiles = List<dynamic>.from(meld['tiles'] as List? ?? []);
                final isSelected = selectedMeldIndex == index;
                return ListTile(
                  dense: true,
                  selected: isSelected,
                  selectedTileColor: gold.withValues(alpha: .14),
                  onTap: () => setState(() => selectedMeldIndex = index),
                  leading: Icon(isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: gold),
                  title: Text('Per ${index + 1}: ${tiles.map((t) => tileLabel(Map.from(t as Map))).join('  ')}'),
                  subtitle: Text('Oyuncu ${(meld['owner'] as int? ?? 0) + 1}'),
                );
              }),
            const Text('İlk açılışta seçtiğin per en az 101 puan olmalı. Jokerli per açma/işleme için joker yüzü ataması sonraki adımda eklenecek.', style: TextStyle(color: Colors.white54, fontSize: 11)),
          ]))),
        ] else
          const Text('Taşa dokunarak at. Sıra sende değilse hamle yapamazsın.', style: TextStyle(color: Colors.white54, fontSize: 11)),
      ],
      if (status == 'finished') Card(color: panel, child: ListTile(leading: const Icon(Icons.emoji_events, color: gold), title: const Text('El sona erdi'), subtitle: Text('Puan: ${state['scores'] ?? {}}'))),
      if (error != null) Text(error!, style: const TextStyle(color: Colors.redAccent)),
    ]));
  }
}
