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
  final email = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  bool register = false, busy = false, obscure = true;
  String? error, info;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    name.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (email.text.trim().isEmpty || password.text.isEmpty ||
        (register && name.text.trim().isEmpty)) {
      setState(() => error = 'Lütfen tüm alanları doldur.');
      return;
    }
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
            info = 'Hesabın oluşturuldu. E-postandaki doğrulama bağlantısını açıp giriş yap.';
          });
        }
      } else {
        await OkeyAuthService().signIn(email: email.text, password: password.text);
      }
    } on AuthException catch (e) {
      final message = e.message;
      error = message.contains('For security purposes') ||
              message.contains('over_email_send_rate_limit')
          ? 'E-posta gönderim sınırına ulaşıldı. Gelen kutunu ve spam klasörünü kontrol et.'
          : message;
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => busy = false);
  }

  void switchMode(bool value) => setState(() {
    register = value;
    error = null;
    info = null;
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      body: Stack(children: [
        const Positioned.fill(child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF0B2C23), Color(0xFF061713), Color(0xFF081D19)]),
          ),
        )),
        Positioned(top: -90, right: -70, child: _glow(250, const Color(0xFF287957).withValues(alpha: .16))),
        Positioned(bottom: -110, left: -90, child: _glow(270, gold.withValues(alpha: .08))),
        SafeArea(child: Center(child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 470),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SizedBox(height: 8),
              Center(child: TweenAnimationBuilder<double>(
                tween: Tween(begin: .82, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.elasticOut,
                builder: (context, value, child) => Transform.scale(scale: value, child: child),
                child: const _OkeyEmblem(),
              )),
              const SizedBox(height: 19),
              const Text('OKEY', textAlign: TextAlign.center,
                style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 8, color: Color(0xFFFFE6B0))),
              const SizedBox(height: 7),
              const Text('Dostlarınla aynı masada.', textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 14, letterSpacing: .3)),
              const SizedBox(height: 26),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xE6102923),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: gold.withValues(alpha: .28)),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .28), blurRadius: 28, offset: const Offset(0, 15))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: .2), borderRadius: BorderRadius.circular(14)),
                    child: Row(children: [
                      _authTab('GİRİŞ YAP', !register, () => switchMode(false)),
                      _authTab('KAYIT OL', register, () => switchMode(true)),
                    ]),
                  ),
                  const SizedBox(height: 22),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(position: Tween<Offset>(begin: const Offset(.04, 0), end: Offset.zero).animate(animation), child: child),
                    ),
                    child: Column(key: ValueKey(register), crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(register ? 'Aramıza katıl' : 'Tekrar hoş geldin',
                        style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: Colors.white)),
                      const SizedBox(height: 5),
                      Text(register ? 'Hesabını oluştur, masanı seç.' : 'Masana dönmek için giriş yap.',
                        style: const TextStyle(color: Colors.white60, fontSize: 12)),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  if (register) ...[
                    _authField(controller: name, label: 'Oyuncu adı', icon: Icons.person_outline_rounded),
                    const SizedBox(height: 12),
                  ],
                  _authField(controller: email, label: 'E-posta adresi', icon: Icons.alternate_email_rounded,
                    keyboardType: TextInputType.emailAddress),
                  const SizedBox(height: 12),
                  TextField(
                    controller: password,
                    obscureText: obscure,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Şifre',
                      prefixIcon: const Icon(Icons.lock_outline_rounded, color: gold),
                      suffixIcon: IconButton(onPressed: () => setState(() => obscure = !obscure),
                        icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: Colors.white54)),
                    ),
                  ),
                  if (info != null) _authNotice(info!, success: true),
                  if (error != null) _authNotice(error!),
                  const SizedBox(height: 18),
                  SizedBox(height: 54, child: FilledButton(
                    onPressed: busy ? null : submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: gold, foregroundColor: const Color(0xFF10251E),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      elevation: 4,
                    ),
                    child: AnimatedSwitcher(duration: const Duration(milliseconds: 180), child: busy
                      ? const SizedBox(key: ValueKey('loading'), width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF10251E)))
                      : Row(key: ValueKey(register), mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text(register ? 'HESABIMI OLUŞTUR' : 'MASAYA GİRİŞ YAP',
                            style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: .8)),
                          const SizedBox(width: 9), const Icon(Icons.arrow_forward_rounded, size: 18),
                        ]),
                    ),
                  )),
                  const SizedBox(height: 12),
                  const Row(children: [
                    Expanded(child: Divider(color: Colors.white12)),
                    Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Text('OKEY KEYFİ', style: TextStyle(color: Colors.white30, fontSize: 9, letterSpacing: 1.5, fontWeight: FontWeight.w800))),
                    Expanded(child: Divider(color: Colors.white12)),
                  ]),
                  const SizedBox(height: 5),
                  const Text('Klasik Okey  •  101 Okey  •  Arkadaşlarınla oyun',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 10)),
                ]),
              ),
              const SizedBox(height: 18),
              const Text('ÜCRETSİZ OYNA  ·  SANAL ÇİPLER  ·  DOSTLUK MASASI',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white30, fontSize: 9, letterSpacing: 1)),
              if (size.height < 680) const SizedBox(height: 6),
            ]),
          ),
        ))),
      ]),
    );
  }

  Widget _glow(double size, Color color) => Container(width: size, height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: color, blurRadius: 90, spreadRadius: 35)]));

  Widget _authTab(String label, bool active, VoidCallback onTap) => Expanded(child: GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(duration: const Duration(milliseconds: 220), padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(color: active ? const Color(0xFF24533F) : Colors.transparent, borderRadius: BorderRadius.circular(11),
        border: active ? Border.all(color: gold.withValues(alpha: .45)) : null),
      child: Text(label, textAlign: TextAlign.center,
        style: TextStyle(color: active ? const Color(0xFFFFE4AC) : Colors.white54, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: .7)),
    ),
  ));

  Widget _authField({required TextEditingController controller, required String label, required IconData icon,
    TextInputType keyboardType = TextInputType.text}) => TextField(
      controller: controller, keyboardType: keyboardType, style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon, color: gold)),
    );

  Widget _authNotice(String text, {bool success = false}) => Container(
    margin: const EdgeInsets.only(top: 13), padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(color: (success ? Colors.green : Colors.red).withValues(alpha: .10),
      borderRadius: BorderRadius.circular(11), border: Border.all(color: (success ? Colors.greenAccent : Colors.redAccent).withValues(alpha: .25))),
    child: Text(text, style: TextStyle(color: success ? Colors.greenAccent : Colors.redAccent, fontSize: 12)),
  );
}

class _OkeyEmblem extends StatelessWidget {
  const _OkeyEmblem();
  @override
  Widget build(BuildContext context) => SizedBox(width: 104, height: 94, child: Stack(alignment: Alignment.center, children: [
    Container(width: 90, height: 90, decoration: BoxDecoration(shape: BoxShape.circle,
      gradient: const RadialGradient(colors: [Color(0xFF1C6448), Color(0xFF0A2B20)]),
      border: Border.all(color: gold.withValues(alpha: .65), width: 1.5),
      boxShadow: [BoxShadow(color: gold.withValues(alpha: .12), blurRadius: 22, spreadRadius: 3)])),
    Transform.translate(offset: const Offset(-17, 5), child: Transform.rotate(angle: -.18, child: _miniTile(const Color(0xFFC54A4A), '7'))),
    Transform.translate(offset: const Offset(0, -5), child: _miniTile(const Color(0xFF287AC4), '11')),
    Transform.translate(offset: const Offset(17, 5), child: Transform.rotate(angle: .18, child: _miniTile(const Color(0xFFB98728), '3'))),
  ]));
  Widget _miniTile(Color color, String number) => Container(width: 27, height: 43, alignment: Alignment.center,
    decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFFEF8), Color(0xFFE9E1CF)]),
      borderRadius: BorderRadius.circular(6), border: Border.all(color: const Color(0xFFD2C3A3)),
      boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 5, offset: Offset(0, 3))]),
    child: Text(number, style: TextStyle(color: color, fontSize: 15, fontWeight: FontWeight.w900)));
}


class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});
  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  bool busy = false;
  String? error;
  int selectedTab = 0;
  late Future<int> walletFuture;

  User? get user => Supabase.instance.client.auth.currentUser;
  String get playerName => (user?.userMetadata?['display_name'] as String?)?.trim().isNotEmpty == true
      ? (user!.userMetadata!['display_name'] as String).trim()
      : (user?.email?.split('@').first ?? 'Oyuncu');

  @override
  void initState() {
    super.initState();
    walletFuture = loadCoins();
  }

  Future<int> loadCoins() async {
    final userId = user?.id;
    if (userId == null) return 0;
    final row = await Supabase.instance.client.from('wallets').select('coins')
        .eq('user_id', userId).maybeSingle();
    return (row?['coins'] as num?)?.toInt() ?? 0;
  }

  Future<void> enterBots(GameMode mode) async {
    await Navigator.push(context, _premiumRoute(LocalBotTableScreen(mode: mode)));
  }

  Future<void> enter(GameMode mode) async {
    final controller = TextEditingController();
    bool teamGame = false;
    final choice = await showDialog<Map<String, Object?>>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        backgroundColor: const Color(0xFF102A24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: gold.withValues(alpha: .35))),
        title: Row(children: [const Icon(Icons.table_restaurant_rounded, color: gold), const SizedBox(width: 9), const Text('Oyun masası')]),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: controller, textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Masa kodu', hintText: 'Boş bırak: yeni masa oluştur', prefixIcon: Icon(Icons.tag_rounded))),
          const SizedBox(height: 12),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .04), borderRadius: BorderRadius.circular(13)),
            child: SwitchListTile(contentPadding: EdgeInsets.zero, value: teamGame,
              onChanged: (value) => setDialogState(() => teamGame = value),
              title: const Text('Eşli oyun', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: const Text('Eşler karşılıklı koltuklarda oynar.', style: TextStyle(fontSize: 11)),
              activeThumbColor: gold,
            )),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('VAZGEÇ')),
          FilledButton(onPressed: () => Navigator.pop(ctx, {'room': controller.text.trim(), 'teamGame': teamGame}),
            child: const Text('DEVAM ET')),
        ],
      ),
    ));
    controller.dispose();
    if (choice == null || !mounted) return;
    final room = choice['room'] as String;
    final roomId = room.isEmpty ? 'OK\${Random.secure().nextInt(900000) + 100000}' : room.toUpperCase();
    teamGame = choice['teamGame'] == true;
    setState(() { busy = true; error = null; });
    try {
      final authSession = Supabase.instance.client.auth.currentSession;
      if (authSession == null) throw StateError('Oturum süresi dolmuş. Yeniden giriş yap.');
      final online = OnlineGameService();
      try {
        if (room.isNotEmpty) {
          final existing = await online.getRoom(roomId);
          final existingState = Map<String, dynamic>.from(existing['state'] as Map? ?? {});
          final existingPlayers = List<dynamic>.from(existing['players'] as List? ?? []);
          if (existingPlayers.isNotEmpty) teamGame = existingState['teamGame'] == true;
        }
        final session = await online.joinRoom(roomId: roomId, accessToken: authSession.accessToken, mode: mode, teamGame: teamGame);
        if (mounted) await Navigator.push(context, _premiumRoute(RoomScreen(session: session, mode: mode)));
      } finally {
        online.close();
      }
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBody: true,
    appBar: AppBar(
      toolbarHeight: 72,
      titleSpacing: 18,
      title: Row(children: [
        Container(width: 42, height: 42, decoration: BoxDecoration(
          shape: BoxShape.circle, gradient: const LinearGradient(colors: [Color(0xFF286548), Color(0xFF0E2B21)]),
          border: Border.all(color: gold.withValues(alpha: .55))),
          child: const Icon(Icons.grid_view_rounded, color: gold, size: 21)),
        const SizedBox(width: 10),
        const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('OKEY', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 2.6)),
          Text('OYUN LOBİSİ', style: TextStyle(fontSize: 8, color: Colors.white54, letterSpacing: 1.8, fontWeight: FontWeight.w800)),
        ]),
      ]),
      actions: [
        Padding(padding: const EdgeInsets.only(right: 16), child: InkWell(
          borderRadius: BorderRadius.circular(30), onTap: () => setState(() => selectedTab = 1),
          child: CircleAvatar(radius: 19, backgroundColor: const Color(0xFF24543E),
            child: Text(playerName.characters.first.toUpperCase(), style: const TextStyle(color: gold, fontWeight: FontWeight.w900))),
        )),
      ],
    ),
    body: AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      transitionBuilder: (child, animation) => FadeTransition(opacity: animation,
        child: SlideTransition(position: Tween<Offset>(begin: const Offset(.025, 0), end: Offset.zero).animate(animation), child: child)),
      child: selectedTab == 0 ? _homeContent(key: const ValueKey('home')) : _profileContent(key: const ValueKey('profile')),
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: selectedTab,
      onDestinationSelected: (value) => setState(() => selectedTab = value),
      height: 68,
      backgroundColor: const Color(0xFF0B211B),
      indicatorColor: gold.withValues(alpha: .16),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded, color: gold), label: 'Ana Sayfa'),
        NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded, color: gold), label: 'Profil'),
      ],
    ),
  );

  Widget _homeContent({Key? key}) => ListView(key: key, padding: const EdgeInsets.fromLTRB(18, 8, 18, 100), children: [
    _welcomeBanner(),
    const SizedBox(height: 15),
    _walletCard(),
    const SizedBox(height: 25),
    Row(children: [
      const Expanded(child: Text('MASANI SEÇ', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 1.2))),
      Text('2 OYUN MODU', style: TextStyle(color: gold.withValues(alpha: .8), fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1)),
    ]),
    const SizedBox(height: 12),
    _gameModeCard(
      title: 'Klasik Okey', subtitle: 'Geleneksel masa keyfi',
      detail: '4 oyuncu  ·  106 taş', icon: Icons.style_rounded, accent: const Color(0xFF56B58A),
      onPlay: () => enter(GameMode.classic), onPractice: () => enterBots(GameMode.classic),
    ),
    const SizedBox(height: 12),
    _gameModeCard(
      title: '101 Okey', subtitle: 'Perlerini aç, oyunu yönet',
      detail: '101 açılış  ·  Strateji', icon: Icons.stacked_bar_chart_rounded, accent: const Color(0xFFD9B66B),
      onPlay: () => enter(GameMode.okey101), onPractice: () => enterBots(GameMode.okey101),
    ),
    if (busy) const Padding(padding: EdgeInsets.only(top: 18), child: Center(child: CircularProgressIndicator(color: gold))),
    if (error != null) _messageCard(error!, isError: true),
    const SizedBox(height: 15),
    _quickJoinCard(),
    const SizedBox(height: 15),
    _infoStrip(),
  ]);

  Widget _welcomeBanner() => Container(
    height: 190, padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(25),
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [Color(0xFF1D6045), Color(0xFF103A2C), Color(0xFF0B261F)]),
      border: Border.all(color: gold.withValues(alpha: .38)),
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 18, offset: const Offset(0, 9))],
    ),
    child: Stack(children: [
      Positioned(right: -12, top: -17, child: Opacity(opacity: .13, child: Icon(Icons.style_rounded, size: 150, color: gold))),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('HOŞ GELDİN, \${playerName.toUpperCase()}', maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Color(0xFFFFE1A0), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        const Spacer(),
        const Text('Masa hazır.\\nYerini al.', style: TextStyle(fontSize: 29, height: 1.08, fontWeight: FontWeight.w900, color: Colors.white)),
        const SizedBox(height: 8),
        const Text('Arkadaşlarınla oyna, ustalığını göster.', style: TextStyle(color: Colors.white70, fontSize: 11)),
        const Spacer(),
        Row(children: [
          const Icon(Icons.circle, color: Color(0xFF7DE0A6), size: 7),
          const SizedBox(width: 6),
          const Text('MASALAR SENİ BEKLİYOR', style: TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: .8)),
          const Spacer(),
          const Icon(Icons.arrow_forward_rounded, color: Color(0xFFFFE1A0), size: 18),
        ]),
      ]),
    ]),
  );

  Widget _walletCard() => FutureBuilder<int>(
    future: walletFuture,
    builder: (context, snapshot) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(color: const Color(0xFF102A24), borderRadius: BorderRadius.circular(17),
        border: Border.all(color: gold.withValues(alpha: .22))),
      child: Row(children: [
        Container(width: 38, height: 38, decoration: BoxDecoration(color: gold.withValues(alpha: .13), shape: BoxShape.circle),
          child: const Icon(Icons.monetization_on_rounded, color: gold, size: 21)),
        const SizedBox(width: 11),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('SANAL ÇİP CÜZDANI', style: TextStyle(color: Colors.white54, fontSize: 8, letterSpacing: 1, fontWeight: FontWeight.w900)),
          SizedBox(height: 3), Text('Bakiye', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        ])),
        Text(snapshot.hasError ? '—' : snapshot.hasData ? '\${snapshot.data} ÇİP' : '...',
          style: const TextStyle(color: gold, fontSize: 15, fontWeight: FontWeight.w900)),
        IconButton(visualDensity: VisualDensity.compact, tooltip: 'Yenile',
          onPressed: () => setState(() => walletFuture = loadCoins()), icon: const Icon(Icons.refresh_rounded, color: Colors.white54, size: 19)),
      ]),
    ),
  );

  Widget _gameModeCard({required String title, required String subtitle, required String detail,
    required IconData icon, required Color accent, required VoidCallback onPlay, required VoidCallback onPractice}) =>
    Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFF102A24), borderRadius: BorderRadius.circular(21),
        border: Border.all(color: accent.withValues(alpha: .25)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .14), blurRadius: 13, offset: const Offset(0, 6))],
      ),
      child: Column(children: [
        Row(children: [
          Container(width: 52, height: 52, decoration: BoxDecoration(
            gradient: LinearGradient(colors: [accent.withValues(alpha: .23), accent.withValues(alpha: .07)]),
            borderRadius: BorderRadius.circular(16), border: Border.all(color: accent.withValues(alpha: .28))),
            child: Icon(icon, color: accent, size: 27)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
            const SizedBox(height: 3), Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 11)),
            const SizedBox(height: 5), Text(detail.toUpperCase(), style: TextStyle(color: accent, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: .8)),
          ])),
          const Icon(Icons.chevron_right_rounded, color: Colors.white38),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: SizedBox(height: 43, child: FilledButton.icon(
            onPressed: busy ? null : onPlay, icon: const Icon(Icons.play_arrow_rounded, size: 19),
            label: const Text('ÇEVRİMİÇİ OYNA', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: .4)),
            style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: const Color(0xFF0B2019),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          ))),
          const SizedBox(width: 9),
          SizedBox(height: 43, child: OutlinedButton.icon(
            onPressed: busy ? null : onPractice, icon: const Icon(Icons.smart_toy_outlined, size: 16),
            label: const Text('BOTLAR', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900)),
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white70, side: const BorderSide(color: Colors.white24),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), padding: const EdgeInsets.symmetric(horizontal: 12)),
          )),
        ]),
      ]),
    );

  Widget _quickJoinCard() => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: const Color(0xFF0E241E), borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Colors.white12)),
    child: Row(children: [
      const Icon(Icons.meeting_room_outlined, color: gold, size: 24),
      const SizedBox(width: 11),
      const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Arkadaşının masasına katıl', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
        SizedBox(height: 3), Text('Masa kodunu girerek devam et.', style: TextStyle(color: Colors.white54, fontSize: 10)),
      ])),
      IconButton.filledTonal(onPressed: busy ? null : () => enter(GameMode.classic),
        icon: const Icon(Icons.arrow_forward_rounded, color: gold), tooltip: 'Masa kodu gir'),
    ]),
  );

  Widget _infoStrip() => Row(children: [
    Expanded(child: _featurePill(Icons.shield_outlined, 'GÜVENLİ OYUN')),
    const SizedBox(width: 7),
    Expanded(child: _featurePill(Icons.groups_2_outlined, '4 KİŞİLİK MASA')),
    const SizedBox(width: 7),
    Expanded(child: _featurePill(Icons.bolt_rounded, 'AKICI OYUN')),
  ]);

  Widget _featurePill(IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .035), borderRadius: BorderRadius.circular(10)),
    child: Column(children: [Icon(icon, color: gold, size: 16), const SizedBox(height: 5),
      Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54, fontSize: 7, fontWeight: FontWeight.w900, letterSpacing: .3))]),
  );

  Widget _profileContent({Key? key}) => ListView(key: key, padding: const EdgeInsets.fromLTRB(18, 12, 18, 105), children: [
    Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [Color(0xFF1B5A41), Color(0xFF0D2B22)]),
      border: Border.all(color: gold.withValues(alpha: .32))),
      child: Column(children: [
        Container(width: 76, height: 76, decoration: BoxDecoration(shape: BoxShape.circle,
          color: const Color(0xFF0B241B), border: Border.all(color: gold, width: 1.5)),
          child: Center(child: Text(playerName.characters.first.toUpperCase(),
            style: const TextStyle(color: gold, fontSize: 30, fontWeight: FontWeight.w900)))),
        const SizedBox(height: 12),
        Text(playerName, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(user?.email ?? '', style: const TextStyle(color: Colors.white60, fontSize: 11)),
        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: gold.withValues(alpha: .12), borderRadius: BorderRadius.circular(20),
            border: Border.all(color: gold.withValues(alpha: .3))),
          child: const Text('OKEY OYUNCUSU', style: TextStyle(color: gold, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1))),
      ]),
    ),
    const SizedBox(height: 16),
    _walletCard(),
    const SizedBox(height: 15),
    _profileRow(Icons.verified_user_outlined, 'Hesap durumu', 'E-posta hesabı ile giriş'),
    const SizedBox(height: 9),
    _profileRow(Icons.sports_esports_outlined, 'Oyun modları', 'Klasik Okey ve 101 Okey'),
    const SizedBox(height: 9),
    _profileRow(Icons.smart_toy_outlined, 'Antrenman', 'Robotlara karşı deneme masaları'),
    const SizedBox(height: 22),
    SizedBox(height: 50, child: OutlinedButton.icon(
      onPressed: () async {
        await OkeyAuthService().signOut();
      },
      icon: const Icon(Icons.logout_rounded),
      label: const Text('GÜVENLİ ÇIKIŞ YAP', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .6)),
      style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFFF9C91),
        side: BorderSide(color: Colors.redAccent.withValues(alpha: .4)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    )),
  ]);

  Widget _profileRow(IconData icon, String title, String subtitle) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: const Color(0xFF102A24), borderRadius: BorderRadius.circular(15),
      border: Border.all(color: Colors.white10)),
    child: Row(children: [
      Icon(icon, color: gold, size: 21), const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
        const SizedBox(height: 3), Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 10)),
      ])),
      const Icon(Icons.check_circle_rounded, color: Color(0xFF72C99A), size: 17),
    ]),
  );

  Widget _messageCard(String text, {bool isError = false}) => Container(
    margin: const EdgeInsets.only(top: 14), padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: (isError ? Colors.red : Colors.green).withValues(alpha: .1),
      borderRadius: BorderRadius.circular(12), border: Border.all(color: (isError ? Colors.redAccent : Colors.greenAccent).withValues(alpha: .3))),
    child: Text(text, style: TextStyle(color: isError ? Colors.redAccent : Colors.greenAccent, fontSize: 12)),
  );
}

Route<T> _premiumRoute<T>(Widget page) => PageRouteBuilder<T>(
  pageBuilder: (context, animation, secondaryAnimation) => page,
  transitionDuration: const Duration(milliseconds: 380),
  reverseTransitionDuration: const Duration(milliseconds: 280),
  transitionsBuilder: (context, animation, secondaryAnimation, child) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(opacity: curved, child: SlideTransition(
      position: Tween<Offset>(begin: const Offset(0, .035), end: Offset.zero).animate(curved), child: child));
  },
);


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
  final List<Map<String, dynamic>> chatMessages = [];
  final StreamController<List<Map<String, dynamic>>> chatUpdates = StreamController.broadcast();
  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    connect();
  }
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
        if (data['type'] == 'chat_history') {
          chatMessages
            ..clear()
            ..addAll(List<Map<String, dynamic>>.from((data['messages'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map))));
          chatUpdates.add(List<Map<String, dynamic>>.from(chatMessages));
          return;
        }
        if (data['type'] == 'chat') {
          chatMessages.add(Map<String, dynamic>.from(data['message'] as Map));
          chatUpdates.add(List<Map<String, dynamic>>.from(chatMessages));
          return;
        }
        if (data['type'] == 'error') {
          if (mounted) setState(() => error = data['message']?.toString());
          return;
        }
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
    chatUpdates.close();
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
    super.dispose();
  }
  Widget seatMap(List<dynamic> players) {
    final teamGame = state['teamGame'] == true;
    final me = widget.session.seat;
    final top = (me + 2) % 4, left = (me + 3) % 4, right = (me + 1) % 4;
    Widget seat(int number) {
      final occupied = players.any((p) => p['seat'] == number);
      final label = number == me ? 'SEN' : teamGame && number == top ? 'EŞİN' : 'OYUNCU ${number + 1}';
      final active = state['turn'] == number && state['status'] == 'playing';
      return AnimatedContainer(duration: const Duration(milliseconds: 220), width: 112, height: 38, padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(color: active ? gold.withValues(alpha: .18) : panel, borderRadius: BorderRadius.circular(12), border: Border.all(color: active ? gold : occupied ? Colors.white24 : Colors.white10)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(occupied ? Icons.person_rounded : Icons.person_outline, size: 15, color: occupied ? gold : Colors.white30),
          const SizedBox(width: 5),
          Flexible(child: Text(occupied ? label : 'Boş koltuk', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: occupied ? Colors.white : Colors.white38))),
          if (active) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.circle, color: gold, size: 6)),
        ]),
      );
    }
    return Container(height: 142, margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), gradient: const RadialGradient(colors: [Color(0xFF1B654C), Color(0xFF0A3025)]), border: Border.all(color: gold.withValues(alpha: .4))),
      child: Stack(children: [
        Positioned.fill(child: Center(child: Container(width: 180, height: 62, decoration: BoxDecoration(color: const Color(0xFF0B3A2B), borderRadius: BorderRadius.circular(40), border: Border.all(color: gold.withValues(alpha: .24))), child: const Center(child: Text('OKEY MASASI', style: TextStyle(color: gold, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)))))),
        Align(alignment: Alignment.topCenter, child: Padding(padding: const EdgeInsets.only(top: 5), child: seat(top))),
        Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(left: 5), child: seat(left))),
        Align(alignment: Alignment.centerRight, child: Padding(padding: const EdgeInsets.only(right: 5), child: seat(right))),
        Align(alignment: Alignment.bottomCenter, child: Padding(padding: const EdgeInsets.only(bottom: 5), child: seat(me))),
      ]),
    );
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
    final discards = List<dynamic>.from(state['discards'] as List? ?? []);
    return Scaffold(appBar: AppBar(
      title: Text('Masa ${widget.session.roomId}'),
      actions: [
        IconButton(
          tooltip: 'Sohbet',
          icon: const Icon(Icons.forum_outlined),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoomChatScreen(
            roomId: widget.session.roomId,
            teamGame: state['teamGame'] == true,
            myPlayerId: widget.session.playerId,
            messages: chatMessages,
            updates: chatUpdates.stream,
            onSend: (channelName, message) {
              final active = channel;
              if (active != null) service.sendChat(active, channelName: channelName, message: message);
            },
          ))),
        ),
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
    ), body: ListView(padding: const EdgeInsets.all(12), children: [
      seatMap(players),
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
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: FadeTransition(opacity: animation, child: child)),
            child: Text(discards.isEmpty ? 'Son taş: -' : 'Son taş: ${tileLabel(Map.from(discards.last as Map))}',
              key: ValueKey(discards.isEmpty ? 'empty-discard' : (discards.last as Map)['id']), style: const TextStyle(color: gold, fontWeight: FontWeight.w800)),
          ),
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
          return TweenAnimationBuilder<double>(
            key: ValueKey(tile['id']),
            tween: Tween(begin: 0.78, end: 1),
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) => Transform.translate(
              offset: Offset(0, (1 - scale) * 16),
              child: Opacity(opacity: scale.clamp(0.0, 1.0).toDouble(), child: Transform.scale(scale: scale, child: child)),
            ),
            child: InkWell(
            onTap: busy || !myTurn || state['phase'] != 'discard' ? null : () {
              if (widget.mode == GameMode.okey101) {
                setState(() { if (selected) { selectedTileIds.remove(tile['id'].toString()); } else { selectedTileIds.add(tile['id'].toString()); } });
              } else {
                act('discard', {'tileId': tile['id']});
              }
            },
            child: Container(width: 42, height: 58, alignment: Alignment.center,
              decoration: BoxDecoration(color: selected ? gold : const Color(0xFFF4EBD5), borderRadius: BorderRadius.circular(7), border: Border.all(color: selected ? Colors.white : gold, width: selected ? 2 : 1)),
              child: Text(tileLabel(tile), style: TextStyle(color: selected ? Colors.black : tileColor, fontWeight: FontWeight.w900, fontSize: 15)))),
          );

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


class RoomChatScreen extends StatefulWidget {
  const RoomChatScreen({super.key, required this.roomId, required this.teamGame, required this.myPlayerId, required this.messages, required this.updates, required this.onSend});
  final String roomId;
  final bool teamGame;
  final String myPlayerId;
  final List<Map<String, dynamic>> messages;
  final Stream<List<Map<String, dynamic>>> updates;
  final void Function(String channel, String message) onSend;
  @override
  State<RoomChatScreen> createState() => _RoomChatScreenState();
}

class _RoomChatScreenState extends State<RoomChatScreen> with SingleTickerProviderStateMixin {
  late final TabController tabs = TabController(length: 2, vsync: this);
  final input = TextEditingController();
  @override
  void dispose() { tabs.dispose(); input.dispose(); super.dispose(); }
  void send(String channel) {
    final value = input.text.trim();
    if (value.isEmpty || (!widget.teamGame && channel == 'partner')) return;
    widget.onSend(channel, value);
    input.clear();
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('Masa sohbeti • ${widget.roomId}'),
      bottom: TabBar(
        controller: tabs,
        onTap: (index) { if (index == 1 && !widget.teamGame) tabs.animateTo(0); },
        tabs: [
          const Tab(icon: Icon(Icons.groups_2_outlined), text: 'Genel Sohbet'),
          Tab(icon: Icon(widget.teamGame ? Icons.favorite_outline : Icons.lock_outline), text: 'Eşim'),
        ],
      ),
    ),
    body: StreamBuilder<List<Map<String, dynamic>>>(
      stream: widget.updates,
      initialData: List<Map<String, dynamic>>.from(widget.messages),
      builder: (context, snapshot) {
        final messages = snapshot.data ?? widget.messages;
        Widget messageList(String channel) {
          if (channel == 'partner' && !widget.teamGame) return const Center(child: Text('Eşim sohbeti yalnızca eşli oyunlarda kullanılabilir.', style: TextStyle(color: Colors.white54)));
          final filtered = messages.where((m) => m['channel'] == channel).toList();
          if (filtered.isEmpty) return const Center(child: Text('Henüz mesaj yok. İlk mesajı sen gönder.', style: TextStyle(color: Colors.white54)));
          return ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final item = filtered[index], mine = item['sender_id'] == widget.myPlayerId;
              return Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 360),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(color: mine ? const Color(0xFF315B45) : panel, borderRadius: BorderRadius.circular(13), border: Border.all(color: gold.withValues(alpha: .2))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(mine ? 'Sen' : 'Oyuncu ${(item['sender_seat'] as int? ?? 0) + 1}', style: const TextStyle(color: gold, fontSize: 10, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(item['message']?.toString() ?? '', style: const TextStyle(color: Colors.white)),
                  ]),
                ),
              );
            },
          );
        }
        return Column(children: [
          Expanded(child: TabBarView(controller: tabs, children: [messageList('general'), messageList('partner')])),
          SafeArea(top: false, child: Padding(padding: const EdgeInsets.all(10), child: Row(children: [
            Expanded(child: TextField(controller: input, maxLength: 240, decoration: const InputDecoration(hintText: 'Mesajını yaz…', counterText: '', border: OutlineInputBorder()))),
            const SizedBox(width: 8),
            IconButton.filled(onPressed: () => send(tabs.index == 0 ? 'general' : 'partner'), icon: const Icon(Icons.send_rounded)),
          ]))),
        ]);
      },
    ),
  );
}
