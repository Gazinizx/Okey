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
import 'widgets/okey_tile_face.dart';
import 'widgets/okey_two_row_rack.dart';

const gold = Color(0xFFD8B66A);
const panel = Color(0xFF102A24);

class OkeyAppShell extends StatelessWidget {
  const OkeyAppShell({super.key});
  @override
  Widget build(BuildContext context) {
    if (!OkeySupabaseConfig.isConfigured) {
      return const LocalPracticeHome();
    }
    return StreamBuilder<AuthState>(
      stream: OkeyAuthService().authChanges,
      initialData: AuthState(AuthChangeEvent.initialSession, Supabase.instance.client.auth.currentSession),
      builder: (context, snapshot) => snapshot.data?.session == null ? const AuthScreen() : const LobbyScreen(),
    );
  }
}


class LocalPracticeHome extends StatelessWidget {
  const LocalPracticeHome({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.topCenter,
          radius: 1.25,
          colors: [Color(0xFF16718A), Color(0xFF092E49), Color(0xFF061526)],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.workspace_premium_rounded, color: gold, size: 48),
                  const SizedBox(height: 12),
                  const Text('OKEY', textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFFFFE7B0), fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 7)),
                  const SizedBox(height: 7),
                  const Text('ROBOTLARLA ANTRENMAN', textAlign: TextAlign.center,
                    style: TextStyle(color: gold, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 2)),
                  const SizedBox(height: 12),
                  const Text('Çevrimiçi bağlantı gerektirmeden masaya otur ve oyunu dene.',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.5)),
                  const SizedBox(height: 28),
                  _PracticeModeCard(
                    title: '101 OKEY',
                    subtitle: '22 taş • 101 açılış • Per işleme',
                    icon: Icons.auto_awesome_rounded,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const LocalBotTableScreen(mode: GameMode.okey101),
                    )),
                  ),
                  const SizedBox(height: 13),
                  _PracticeModeCard(
                    title: 'KLASİK OKEY',
                    subtitle: '14 taş • Gösterge • Okey ile bitiş',
                    icon: Icons.grid_view_rounded,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const LocalBotTableScreen(mode: GameMode.classic),
                    )),
                  ),
                  const SizedBox(height: 20),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.smart_toy_outlined, color: gold, size: 15),
                      SizedBox(width: 7),
                      Text('3 robot rakip • Ücretsiz antrenman', style: TextStyle(color: Colors.white54, fontSize: 11)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Çevrimiçi hesap ve arkadaş masaları bağlantı ayarları tamamlandığında açılacak.',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 10, height: 1.5)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _PracticeModeCard extends StatelessWidget {
  const _PracticeModeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xCC102A20),
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 19),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: gold.withValues(alpha: .55)),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 15, offset: Offset(0, 7))],
        ),
        child: Row(
          children: [
            Container(
              width: 48, height: 48,
              decoration: BoxDecoration(
                color: gold.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: gold.withValues(alpha: .35)),
              ),
              child: Icon(icon, color: gold, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Color(0xFFFFE7B0), fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 1)),
                const SizedBox(height: 5),
                Text(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 11)),
              ],
            )),
            const Icon(Icons.arrow_forward_ios_rounded, color: gold, size: 16),
          ],
        ),
      ),
    ),
  );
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
              colors: [Color(0xFF0B4662), Color(0xFF082A45), Color(0xFF061526)]),
          ),
        )),
        Positioned(top: -90, right: -70, child: _glow(250, const Color(0xFF36A9C7).withValues(alpha: .20))),
        Positioned(bottom: -110, left: -90, child: _glow(270, const Color(0xFF43B8D0).withValues(alpha: .10))),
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
                  color: const Color(0xE60A2940),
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
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const LocalPracticeHome(),
                )),
                icon: const Icon(Icons.smart_toy_outlined, size: 17),
                label: const Text('ROBOTLARLA ANTRENMAN YAP'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFFE4AC),
                  side: BorderSide(color: gold.withValues(alpha: .55)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                  textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: .7),
                ),
              ),
              const SizedBox(height: 12),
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
    final roomId = room.isEmpty ? 'OK${Random.secure().nextInt(900000) + 100000}' : room.toUpperCase();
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
        Text('HOŞ GELDİN, ${playerName.toUpperCase()}', maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Color(0xFFFFE1A0), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        const Spacer(),
        const Text('Masa hazır.\nYerini al.', style: TextStyle(fontSize: 29, height: 1.08, fontWeight: FontWeight.w900, color: Colors.white)),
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
        Text(snapshot.hasError ? '—' : snapshot.hasData ? '${snapshot.data} ÇİP' : '...',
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
  String tileLabel(Map tile) {
    if (tile['falseJoker'] == true) return '★';
    const names = {'red': 'K', 'blue': 'M', 'black': 'S', 'yellow': 'A'};
    return '${names[tile['color']] ?? '?'}${tile['number'] ?? ''}';
  }
  Widget _seatBadge(List<dynamic> players, int seatNo) {
    final occupied = players.any((p) => p['seat'] == seatNo);
    final mine = seatNo == widget.session.seat;
    final partner = state['teamGame'] == true && seatNo == (widget.session.seat + 2) % 4;
    final active = state['status'] == 'playing' && state['turn'] == seatNo;
    final matchingPlayers = players.where((p) => p is Map && p['seat'] == seatNo).toList();
    final Map? player = matchingPlayers.isEmpty ? null : Map.from(matchingPlayers.first as Map);
    final label = mine ? 'SEN' : partner ? 'EŞİN' : (player?['displayName']?.toString() ?? 'OYUNCU ${seatNo + 1}');
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: active ? gold.withValues(alpha: .2) : const Color(0xE6102923),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: active ? gold : occupied ? Colors.white24 : Colors.white10, width: active ? 1.5 : 1),
        boxShadow: active ? [BoxShadow(color: gold.withValues(alpha: .18), blurRadius: 13)] : null,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        CircleAvatar(radius: 12, backgroundColor: occupied ? const Color(0xFF285B43) : Colors.white10,
          child: Icon(mine ? Icons.person_rounded : partner ? Icons.favorite_rounded : Icons.person_outline_rounded,
            size: 13, color: occupied ? gold : Colors.white38)),
        const SizedBox(width: 6),
        Text(occupied ? label : 'BOŞ KOLTUK', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900,
          color: active ? gold : occupied ? Colors.white : Colors.white38)),
        if (active) ...[const SizedBox(width: 5), const Icon(Icons.circle, color: gold, size: 6)],
      ]),
    );
  }

  Widget _roomTile(Map<String, dynamic> tile, double width, bool selected, VoidCallback? onTap, {double height = 58}) {
    final color = switch (tile['color']) {
      'red' => const Color(0xFFC9444E),
      'blue' => const Color(0xFF2879C6),
      'black' => const Color(0xFF26313A),
      'yellow' => const Color(0xFFB77E1B),
      _ => const Color(0xFF7954B7),
    };
    return TweenAnimationBuilder<double>(
      key: ValueKey(tile['id']),
      tween: Tween(begin: .82, end: 1),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutBack,
      builder: (context, value, child) => Transform.translate(
        offset: Offset(0, (1 - value) * 13),
        child: Opacity(opacity: value.clamp(0.0, 1.0).toDouble(), child: Transform.scale(scale: value, child: child)),
      ),
      child: OkeyTileFace(
        number: (tile['number'] as num?)?.toInt(),
        color: color,
        isFalseJoker: tile['falseJoker'] == true,
        selected: selected,
        width: width,
        height: height,
        onTap: onTap,
      ),
    );
  }

  Widget _roomButton(String label, IconData icon, VoidCallback? action, {bool primary = false}) =>
    SizedBox(height: 36, child: FilledButton.tonalIcon(
      onPressed: busy ? null : action,
      icon: Icon(icon, size: 14),
      label: Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900)),
      style: FilledButton.styleFrom(
        backgroundColor: primary ? gold : Colors.white.withValues(alpha: .07),
        foregroundColor: primary ? const Color(0xFF10251E) : Colors.white70,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: primary ? gold : Colors.white12)),
      ),
    ));

  Future<void> _showMelds() async {
    final melds = List<dynamic>.from(state['melds'] as List? ?? []);
    await showModalBottomSheet<void>(
      context: context, backgroundColor: const Color(0xFF0D241D),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (context) => SafeArea(child: Padding(padding: const EdgeInsets.all(18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('MASADAKİ PERLER', style: TextStyle(color: gold, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
          const SizedBox(height: 12),
          if (melds.isEmpty) const Text('Henüz açılmış per yok.', style: TextStyle(color: Colors.white54)),
          ...List.generate(melds.length, (index) {
            final meld = Map<String, dynamic>.from(melds[index] as Map);
            final tiles = List<dynamic>.from(meld['tiles'] as List? ?? []);
            final selected = selectedMeldIndex == index;
            return ListTile(
              dense: true, selected: selected, selectedTileColor: gold.withValues(alpha: .12),
              onTap: () { setState(() => selectedMeldIndex = index); Navigator.pop(context); },
              leading: Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: gold),
              title: Text(tiles.map((t) => tileLabel(Map<String, dynamic>.from(t as Map))).join('   ')),
              subtitle: Text('Oyuncu ${(meld['owner'] as int? ?? 0) + 1}'),
            );
          }),
          if (melds.isNotEmpty) const Text('Bir pere dokunarak taş işlemek için seçebilirsin.', style: TextStyle(color: Colors.white54, fontSize: 10)),
        ]),
      )),
    );
  }

  Widget _roomHeader() => SizedBox(height: 43, child: Row(children: [
    IconButton(visualDensity: VisualDensity.compact, onPressed: () => Navigator.pop(context),
      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white70, size: 20)),
    const SizedBox(width: 4),
    Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(widget.mode == GameMode.classic ? 'KLASİK OKEY' : '101 OKEY',
        style: const TextStyle(color: gold, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 1.3)),
      Text('MASA ${widget.session.roomId}', style: const TextStyle(color: Colors.white54, fontSize: 8, letterSpacing: 1)),
    ]),
    const Spacer(),
    if (state['teamGame'] == true) const Padding(padding: EdgeInsets.only(right: 6),
      child: Chip(visualDensity: VisualDensity.compact, avatar: Icon(Icons.favorite, size: 12, color: gold),
        label: Text('EŞLİ', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w900)))),
    IconButton(visualDensity: VisualDensity.compact, tooltip: 'Sohbet',
      onPressed: () => Navigator.push(context, _premiumRoute(RoomChatScreen(
        roomId: widget.session.roomId, teamGame: state['teamGame'] == true,
        myPlayerId: widget.session.playerId, messages: chatMessages, updates: chatUpdates.stream,
        onSend: (channelName, message) {
          final active = channel;
          if (active != null) service.sendChat(active, channelName: channelName, message: message);
        },
      ))), icon: const Icon(Icons.forum_outlined, color: gold, size: 20)),
    IconButton(visualDensity: VisualDensity.compact, tooltip: 'Perleri gör',
      onPressed: widget.mode == GameMode.okey101 ? _showMelds : null,
      icon: const Icon(Icons.view_agenda_outlined, color: Colors.white70, size: 19)),
    IconButton(visualDensity: VisualDensity.compact, tooltip: 'Masa kodunu kopyala',
      onPressed: () async {
        await Clipboard.setData(ClipboardData(text: widget.session.roomId));
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Masa kodu kopyalandı')));
      }, icon: const Icon(Icons.copy_rounded, color: Colors.white70, size: 17)),
  ]));

  Widget _roomStockPile(bool canTake, int remaining) => GestureDetector(
    onTap: canTake && remaining > 0 && !busy ? () => act('draw') : null,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 76,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: canTake
              ? const [Color(0xFF285B4C), Color(0xFF12382F)]
              : const [Color(0xFF1B302B), Color(0xFF10231F)],
        ),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: canTake ? gold.withValues(alpha: .8) : Colors.white12),
        boxShadow: canTake
            ? [BoxShadow(color: gold.withValues(alpha: .12), blurRadius: 12)]
            : const [],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(height: 39, child: Stack(alignment: Alignment.center, children: [
          Transform.translate(offset: const Offset(-5, 3), child: _roomTileBack()),
          Transform.translate(offset: const Offset(0, 0), child: _roomTileBack()),
          Transform.translate(
            offset: Offset(5, busy ? 17 : -3),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 240),
              opacity: busy ? .15 : 1,
              child: _roomTileBack(),
            ),
          ),
        ])),
        const SizedBox(height: 4),
        const Text('ORTA DESTE', style: TextStyle(color: Color(0xFFFFE7B0), fontSize: 8, fontWeight: FontWeight.w900)),
        Text('$remaining taş', style: const TextStyle(color: Colors.white60, fontSize: 8)),
      ]),
    ),
  );

  Widget _roomTileBack() => Container(
    width: 24,
    height: 34,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(5),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF8F1E4), Color(0xFFD8C8AC)],
      ),
      border: Border.all(color: const Color(0xFFB79A6C), width: .8),
      boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 2))],
    ),
    child: const Center(child: Icon(Icons.diamond_outlined, size: 11, color: Color(0xFF41685A))),
  );

  Widget _roomDiscardPile(List<dynamic> discards, bool canTake) {
    final last = discards.isEmpty ? null : Map<String, dynamic>.from(discards.last as Map);
    return GestureDetector(
      onTap: canTake && last != null && !busy ? () => act('draw', {'source': 'discard'}) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 76,
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: canTake && last != null ? const Color(0xFF25483D) : const Color(0x88202D29),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: canTake && last != null ? gold.withValues(alpha: .8) : Colors.white12),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            height: 39,
            child: Center(
              child: last == null
                  ? _roomTileBack()
                  : _roomTile(last, 25, false, null, height: 37),
            ),
          ),
          const SizedBox(height: 4),
          const Text('YERDEN AL', style: TextStyle(color: Color(0xFFFFE7B0), fontSize: 8, fontWeight: FontWeight.w900)),
          Text(last == null ? 'Boş' : '${discards.length} taş', style: const TextStyle(color: Colors.white60, fontSize: 8)),
        ]),
      ),
    );
  }

  Widget _roomActions(bool myTurn, String status) {
    if (status == 'waiting') return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      _roomButton('OYUNU BAŞLAT  (${(state['players'] as List? ?? []).length}/4)', Icons.play_arrow_rounded,
        busy || (state['players'] as List? ?? []).length != 4 ? null : start, primary: true),
    ]);
    if (status == 'finished') return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Icon(Icons.emoji_events_rounded, color: gold, size: 19), const SizedBox(width: 8),
      const Text('EL TAMAMLANDI', style: TextStyle(color: gold, fontWeight: FontWeight.w900, fontSize: 11)),
    ]);
    if (widget.mode == GameMode.classic) {
      return Text(
        myTurn
            ? (state['phase'] == 'draw' ? 'ORTADAKİ DESTEDEN VEYA YERDEN TAŞ ÇEK' : 'TAŞI ORTAYA SÜRÜKLEYEREK AT')
            : 'SIRA: ${(state['turn'] as int? ?? 0) + 1}. OYUNCUDA',
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: .35),
      );
    }
    return SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      _roomButton('PERİ LİSTEYE EKLE', Icons.add_rounded, selectedTileIds.length < 3 ? null : () => setState(() { draftMelds.add(selectedTileIds.toList()); selectedTileIds.clear(); })),
      const SizedBox(width: 5),
      _roomButton('AÇILIŞI GÖNDER', Icons.auto_awesome_rounded,
        !myTurn || (draftMelds.isEmpty && selectedTileIds.length < 3) ? null : () {
          final groups = [...draftMelds, if (selectedTileIds.isNotEmpty) selectedTileIds.toList()];
          act('open', {'melds': groups.map((ids) => {
            'tileIds': ids,
            'jokerAssignments': {for (final id in ids) if (jokerAssignments.containsKey(id)) id: jokerAssignments[id]},
          }).toList()});
        }, primary: true),
      const SizedBox(width: 5),
      _roomButton('OKEY YÜZÜ', Icons.auto_fix_high_rounded, selectedTileIds.length != 1 ? null : assignSelectedJoker),
      const SizedBox(width: 5),
      _roomButton('PERE TAŞ İŞLE', Icons.add_link_rounded,
        !myTurn || selectedTileIds.isEmpty || selectedMeldIndex == null ? null : () => act('extend', {
          'meldIndex': selectedMeldIndex, 'tileIds': selectedTileIds.toList(),
          'jokerAssignments': {for (final id in selectedTileIds) if (jokerAssignments.containsKey(id)) id: jokerAssignments[id]},
        })),
      const SizedBox(width: 5),
      _roomButton('TEMİZLE', Icons.clear_rounded, () => setState(() { selectedTileIds.clear(); draftMelds.clear(); selectedMeldIndex = null; })),
    ]));
  }

  @override
  Widget build(BuildContext context) {
    final players = List<dynamic>.from(state['players'] as List? ?? []);
    final status = state['status']?.toString() ?? 'waiting';
    final myTurn = state['turn'] == widget.session.seat;
    final discards = List<dynamic>.from(state['discards'] as List? ?? []);
    final indicator = state['indicator'] == null ? null : Map<String, dynamic>.from(state['indicator'] as Map);
    return Scaffold(
      backgroundColor: const Color(0xFF071A15),
      body: SafeArea(child: LayoutBuilder(builder: (context, constraints) {
        final count = hand.length;
        final is101 = widget.mode == GameMode.okey101;
        final tilesPerRow = is101 ? 11 : 14;
        final tileWidth = count == 0
            ? 38.0
            : ((constraints.maxWidth - 10) / tilesPerRow)
                .clamp(is101 ? 25.0 : 21.0, is101 ? 43.0 : 42.0)
                .toDouble();
        final tileHeight = is101
            ? 50.0
            : (tileWidth * 1.58).clamp(36.0, 58.0).toDouble();
        return Column(children: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: _roomHeader()),
          if (error != null) Container(width: double.infinity, margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: Colors.redAccent.withValues(alpha: .12), borderRadius: BorderRadius.circular(8)),
            child: Text(error!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.redAccent, fontSize: 9))),
          Expanded(child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 3, 13, 4),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(150),
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [Color(0xFFE0C58D), Color(0xFF815B35), Color(0xFF39281B)]),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .5), blurRadius: 16, offset: const Offset(0, 7))],
              ),
              padding: const EdgeInsets.all(4),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(145),
                  gradient: const RadialGradient(center: Alignment(0, -.25), radius: 1.1,
                    colors: [Color(0xFF237653), Color(0xFF105039), Color(0xFF082B20)]),
                  border: Border.all(color: const Color(0xFFFFE8B5).withValues(alpha: .65)),
                ),
                child: Stack(children: [
                  Align(alignment: Alignment.topCenter, child: Padding(padding: const EdgeInsets.only(top: 5), child: _seatBadge(players, (widget.session.seat + 2) % 4))),
                  Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(left: 5), child: _seatBadge(players, (widget.session.seat + 3) % 4))),
                  Align(alignment: Alignment.centerRight, child: Padding(padding: const EdgeInsets.only(right: 5), child: _seatBadge(players, (widget.session.seat + 1) % 4))),
                  Align(alignment: Alignment.bottomCenter, child: Padding(padding: const EdgeInsets.only(bottom: 5), child: _seatBadge(players, widget.session.seat))),
                  DragTarget<int>(onWillAcceptWithDetails: (details) => status == 'playing' && myTurn && !busy && (state['phase'] == 'discard' || (widget.mode == GameMode.okey101 && state['phase'] == 'action')) && details.data >= 0 && details.data < hand.length, onAcceptWithDetails: (details) => act('discard', {'tileId': (hand[details.data] as Map)['id']}), builder: (context, candidates, rejected) => Center(child: Container(
                    constraints: const BoxConstraints(maxWidth: 390),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(color: const Color(0xC90A2B20), borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: gold.withValues(alpha: .23))),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      if (candidates.isNotEmpty) const Text('TAŞI BURAYA BIRAK', style: TextStyle(color: gold, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1)),
                      if (status == 'waiting') ...[
                        const Icon(Icons.groups_rounded, color: gold, size: 25),
                        const SizedBox(height: 5),
                        const Text('MASA SENİ BEKLİYOR', style: TextStyle(color: gold, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 1)),
                        const SizedBox(height: 4),
                        Text('${players.length}/4 oyuncu hazır  •  Masa kodu: ${widget.session.roomId}',
                          textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 9)),
                        const SizedBox(height: 8),
                        _roomActions(myTurn, status),
                      ] else if (status == 'finished') ...[
                        const Icon(Icons.emoji_events_rounded, color: gold, size: 28),
                        const SizedBox(height: 4),
                        const Text('EL TAMAMLANDI', style: TextStyle(color: gold, fontWeight: FontWeight.w900, letterSpacing: 1)),
                        const SizedBox(height: 5),
                        Text('Puan: ${state['scores'] ?? {}}', style: const TextStyle(color: Colors.white70, fontSize: 9)),
                      ] else ...[
                        AnimatedSwitcher(duration: const Duration(milliseconds: 220),
                          transitionBuilder: (child, animation) => FadeTransition(opacity: animation,
                            child: SlideTransition(position: Tween<Offset>(begin: const Offset(0, .12), end: Offset.zero).animate(animation), child: child)),
                          child: Text(myTurn ? 'SIRA SENDE' : 'SIRA: ${(state['turn'] as int? ?? 0) + 1}. OYUNCUDA',
                            key: ValueKey('${state['turn']}-${state['phase']}'),
                            style: TextStyle(color: myTurn ? gold : Colors.white70, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1)),
                        ),
                        const SizedBox(height: 6),
                        Wrap(alignment: WrapAlignment.center, spacing: 14, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          Text('GÖSTERGE  ${indicator == null ? '-' : tileLabel(indicator)}',
                            style: const TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.w800)),
                          Text('KALAN  ${state['wallCount'] ?? 0}',
                            style: const TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.w800)),
                        ]),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _roomStockPile(myTurn && state['phase'] == 'draw', (state['wallCount'] as num?)?.toInt() ?? 0),
                            const SizedBox(width: 12),
                            _roomDiscardPile(discards, myTurn && state['phase'] == 'draw'),
                          ],
                        ),
                        const SizedBox(height: 7),
                        _roomActions(myTurn, status),
                      ],
                    ]),
                  ))),
                ]),
              ),
            ),
          )),
          if (status == 'playing') ...[
            Container(
              height: is101 ? 145 : 104,
              margin: const EdgeInsets.fromLTRB(10, 1, 10, 4),
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 5),
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Color(0xFF986B40), Color(0xFF422B1C)]),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: const Color(0xFFD9B77C)),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .4), blurRadius: 8, offset: const Offset(0, 3))],
              ),
              child: Column(children: [
                Row(children: [
                  const Icon(Icons.person_rounded, color: Color(0xFFFFE2A8), size: 12),
                  const SizedBox(width: 4),
                  const Text('SENİN ISTAKAN', style: TextStyle(color: Color(0xFFFFE2A8), fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 1)),
                  const Spacer(),
                  Text('${hand.length} TAŞ', style: const TextStyle(color: Colors.white70, fontSize: 8)),
                  if (widget.mode == GameMode.okey101) Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: Text('HAZIR PER: ${draftMelds.length}', style: const TextStyle(color: Color(0xFFFFE2A8), fontSize: 8, fontWeight: FontWeight.w800)),
                  ),
                ]),
                const SizedBox(height: 2),
                Expanded(child: OkeyTwoRowRack<dynamic>(
                  items: hand,
                  itemKey: (raw) => (raw as Map)['id'].toString(),
                  maxPerRow: tilesPerRow,
                  tileWidth: tileWidth,
                  rowHeight: is101 ? 58 : tileHeight + 8,
                  rowGap: 0,
                  onReorder: (from, to) {
                    setState(() {
                      final moved = hand.removeAt(from);
                      hand.insert(to, moved);
                    });
                  },
                  itemBuilder: (context, raw, index) {
                    final tile = Map<String, dynamic>.from(raw as Map);
                    final id = tile['id'].toString();
                    final isSelected = selectedTileIds.contains(id);
                    return _roomTile(
                      tile,
                      tileWidth,
                      isSelected,
                      widget.mode == GameMode.okey101 && !busy && myTurn &&
                              (state['phase'] == 'discard' || state['phase'] == 'action')
                          ? () {
                              setState(() {
                                if (isSelected) {
                                  selectedTileIds.remove(id);
                                } else {
                                  selectedTileIds.add(id);
                                }
                              });
                            }
                          : null,
                      height: tileHeight,
                    );
                  },
                )),
              ]),
            ),
            if (widget.mode == GameMode.okey101) Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 3),
              child: Text('SEÇİLİ TAŞ: ${selectedTileIds.length}  •  AÇILIŞ EŞİĞİ: 101',
                style: const TextStyle(color: Colors.white54, fontSize: 8, fontWeight: FontWeight.w800, letterSpacing: .5)),
            ),
          ] else const SizedBox(height: 8),
          if (busy) const LinearProgressIndicator(minHeight: 2, color: gold, backgroundColor: Colors.white10),
        ]);
      })),
    );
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
