import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'account.dart';
import 'arena.dart';
import 'art.dart';

enum _Page { welcome, login, create, saved, lobby, profile, edit, link }

class Entry extends StatefulWidget {
  const Entry({super.key, required this.lobby, required this.service});
  final Widget Function(Player, VoidCallback) lobby;
  final AccountService service;
  @override
  State<Entry> createState() => _EntryState();
}

class _EntryState extends State<Entry> {
  final field = TextEditingController();
  final loginField = TextEditingController(),
      passwordField = TextEditingController();
  bool challenge = false;
  final otp = TextEditingController();
  bool byKey = false, reveal = false;
  _Page page = _Page.welcome;
  Player player = const Player.guest();
  bool busy = false, remembered = false;
  int avatar = 0;
  String error = '', saved = '';
  @override
  void initState() {
    super.initState();
    widget.service.read().then((v) {
      if (mounted && page == _Page.welcome && !busy)
        setState(() => saved = v ?? '');
    });
  }

  @override
  void dispose() {
    loginField.dispose();
    passwordField.dispose();
    otp.dispose();
    field.dispose();
    super.dispose();
  }

  void show(_Page next) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      field.text = next == _Page.edit ? player.name : '';
      avatar = next == _Page.edit ? player.avatar : 0;
      loginField.clear();
      passwordField.clear();
      otp.clear();
      challenge = false;
      byKey = false;
      reveal = false;
      page = next;
      error = '';
    });
  }

  void back() {
    if (busy) return;
    show(switch (page) {
      _Page.profile || _Page.saved => _Page.lobby,
      _Page.edit || _Page.link => _Page.profile,
      _ => _Page.welcome,
    });
  }

  Future<void> recovery(bool create) async {
    if (busy) return;
    final value = field.text.replaceAll(RegExp(r'[\s-]'), '').toLowerCase();
    if (!create && !RegExp(r'^[a-f0-9]{32}$').hasMatch(value)) {
      setState(() => error = '32 karakterli kurtarma kodunu gir.');
      return;
    }
    final client = ArenaClient();
    setState(() => busy = true);
    try {
      final result = await client.send({
        'op': create ? 'backup' : 'recover',
        'key': create ? player.secret : value
      });
      if (!mounted) return;
      if (create) {
        await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
                    scrollable: true,
                    title: const Text('Tek kullanımlık kurtarma kodu'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text(
                          'Önceki kurtarma kodu iptal edildi. Bu kodu giriş anahtarından ayrı, güvenli bir yerde sakla.'),
                      const SizedBox(height: 16),
                      SelectableText(result['token'])
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Kapat'))
                    ]));
      } else {
        field.text = result['secret'];
        setState(() => busy = false);
        await submit('login');
      }
    } catch (e) {
      if (mounted)
        setState(
            () => error = e is ArenaError ? e.message : 'Bağlantı kurulamadı.');
    } finally {
      client.close();
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit(String op) async {
    if (busy) return;
    final name = field.text.trim();
    final credentials = !byKey &&
        (op == 'create' ||
            op == 'login' && page == _Page.login ||
            op == 'linkLogin');
    if (credentials &&
        (loginField.text.trim().isEmpty ||
            passwordField.text.trim().length < 10)) {
      setState(() => error =
          'E-posta veya cep telefonu ve en az 10 karakterli parola gir.');
      return;
    }
    var key = player.secret;
    if (op == 'login' && !credentials) {
      key = page == _Page.welcome
          ? saved
          : name.replaceAll(RegExp(r'[\s-]'), '').toLowerCase();
      if (!RegExp(r'^[a-f0-9]{32}$').hasMatch(key)) {
        setState(() => error = '32 karakterli giriş anahtarını gir.');
        return;
      }
    }
    if ((op == 'create' || op == 'update') &&
        !RegExp(r'^[\p{L}\p{N}][\p{L}\p{N} _.-]{1,15}$', unicode: true)
            .hasMatch(name)) {
      setState(() => error = '2–16 karakter kullan. Harf veya rakamla başla.');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final account = op == 'logout'
          ? const Player.guest()
          : credentials
              ? await widget.service.credentials(
                  op == 'create'
                      ? 'register'
                      : op == 'login'
                          ? 'signIn'
                          : op,
                  loginField.text.trim(),
                  passwordField.text,
                  code: challenge ? otp.text.trim() : "",
                  key: key,
                  name: op == 'create' ? name : '',
                  avatar: avatar)
              : await widget.service.request(op,
                  key: key, name: op == 'login' ? '' : name, avatar: avatar);
      if (!mounted) return;
      if (op != 'update') {
        remembered = await widget.service.remember(account.secret);
        if (!mounted) return;
        if (!remembered && op == 'logout' && saved.isNotEmpty) {
          setState(() => error = 'Oturum kapatılamadı. Tekrar dene.');
          return;
        }
        saved = remembered ? account.secret : '';
      }
      player = account;
      show(switch (op) {
        'create' => _Page.saved,
        'update' || 'linkLogin' => _Page.profile,
        'login' => _Page.lobby,
        _ => _Page.welcome
      });
      if (op == 'linkLogin')
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Parolalı giriş kaydedildi.')));
    } on ArenaError catch (e) {
      if (mounted)
        setState(() {
          challenge = e.verification;
          error = e.message;
        });
    } on FormatException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'Bağlantı kurulamadı. Tekrar dene.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> remove() async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Profili sil?'),
                content: const Text(
                    'Oyuncu adın ve avatarın silinir. Giriş anahtarın kalıcı olarak geçersiz olur.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Vazgeç')),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Profili sil'))
                ]));
    if (mounted && yes == true) await submit('delete');
  }

  Widget action(String label, IconData icon, VoidCallback tap,
          {bool primary = false}) =>
      Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Material(
              color: Colors.transparent,
              child: Ink(
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border:
                          Border.all(color: primary ? gold : Colors.white24),
                      gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: primary
                              ? const [Color(0xffffe3a2), Color(0xffe4ac55)]
                              : const [Color(0xff234553), Color(0xff16313c)])),
                  child: InkWell(
                      onTap: tap,
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                          height: 48,
                          child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(icon,
                                    color: primary ? ink : Colors.white,
                                    size: 21),
                                const SizedBox(width: 10),
                                Flexible(
                                    child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(label,
                                            style: TextStyle(
                                                color: primary
                                                    ? ink
                                                    : Colors.white,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w800))))
                              ]))))));
  Widget note(String text) => Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Text(text,
          textAlign: TextAlign.center,
          style: const TextStyle(
              color: Color(0xffbbd2d5), fontSize: 13, height: 1.35)));
  Widget title(String text) => Text(text,
      textAlign: TextAlign.center,
      style: const TextStyle(
          fontWeight: FontWeight.w800, color: Colors.white, fontSize: 25));
  Widget input(bool login) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextField(
          key: ValueKey(page),
          controller: field,
          maxLength: login ? 48 : 16,
          autocorrect: false,
          enableSuggestions: false,
          obscureText: login,
          textInputAction: TextInputAction.done,
          style: const TextStyle(color: Colors.white),
          onSubmitted: (_) => submit(login
              ? 'login'
              : page == _Page.edit
                  ? 'update'
                  : 'create'),
          decoration: InputDecoration(
              filled: true,
              fillColor: Colors.black26,
              counterText: '',
              hintText: login ? 'Giriş anahtarı' : 'Oyuncu adı',
              prefixIcon: Icon(login ? Icons.key_rounded : Icons.person_outline,
                  color: gold),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14)))));
  Widget switchLogin() => TextButton(
      onPressed: () => setState(() {
            byKey = !byKey;
            error = '';
            passwordField.clear();
            reveal = false;
          }),
      child: Text(byKey
          ? 'E-posta veya telefon kullan'
          : page == _Page.login
              ? 'Anahtar veya kurtarma kodu kullan'
              : 'Yalnızca anahtarla kayıt ol'));
  List<Widget> credentialsFields(String op) => [
        const SizedBox(height: 10),
        TextField(
            key: const ValueKey('contact'),
            controller: loginField,
            enabled: !busy,
            onChanged: (_) {
              if (challenge)
                setState(() {
                  challenge = false;
                  otp.clear();
                });
            },
            maxLength: 254,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
                labelText: 'E-posta veya cep telefonu',
                counterText: '',
                prefixIcon: Icon(Icons.person_outline, color: gold),
                border: OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(
            key: const ValueKey('password'),
            controller: passwordField,
            maxLength: 128,
            obscureText: !reveal,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: (_) => submit(op),
            decoration: InputDecoration(
                labelText: 'Parola',
                counterText: '',
                helperText: 'En az 10 karakter',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                    tooltip: reveal ? 'Parolayı gizle' : 'Parolayı göster',
                    onPressed: () => setState(() => reveal = !reveal),
                    icon: Icon(
                        reveal ? Icons.visibility_off : Icons.visibility)))),
        if (challenge) ...[
          TextField(
              controller: otp,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onSubmitted: (_) => submit(op),
              decoration: const InputDecoration(
                  labelText: 'Doğrulama kodu',
                  prefixIcon: Icon(Icons.lock_clock))),
          TextButton(
              onPressed: busy
                  ? null
                  : () {
                      otp.clear();
                      submit(op);
                    },
              child: const Text('Yeni kod iste'))
        ] else if (op != 'login')
          note(
              'Bu bilgiyi giriş için kullanacaksın. Hesap anahtarını güvenli bir yerde sakla.')
      ];
  List<Widget> content() {
    switch (page) {
      case _Page.welcome:
        return [
          title('Hoş geldin'),
          const SizedBox(height: 9),
          if (saved.isNotEmpty)
            action('Hesabıma devam et', Icons.play_arrow_rounded,
                () => submit('login'),
                primary: true),
          action('Giriş yap', Icons.login_rounded, () => show(_Page.login),
              primary: saved.isEmpty),
          action('Hesap oluştur', Icons.person_add_alt_1_rounded,
              () => show(_Page.create)),
          const SizedBox(height: 10),
          TextButton(
              onPressed: () {
                player = const Player.guest();
                show(_Page.lobby);
              },
              child: const Text('Misafir olarak oyna',
                  style: TextStyle(color: gold, fontWeight: FontWeight.w700)))
        ];
      case _Page.login:
        return [
          title('Giriş yap'),
          if (!byKey)
            ...credentialsFields('login')
          else ...[
            note('Hesabını oluştururken aldığın anahtarı gir.'),
            input(true),
            TextButton(
                onPressed: () => recovery(false),
                child: const Text('Yukarıdaki kurtarma koduyla giriş yap'))
          ],
          action('Giriş yap', Icons.login_rounded, () => submit('login'),
              primary: true),
          switchLogin(),
          TextButton(
              onPressed: () => show(_Page.create),
              child: const Text('Hesap oluştur'))
        ];
      case _Page.create:
      case _Page.edit:
        final edit = page == _Page.edit;
        return [
          title(edit ? 'Profili düzenle' : 'Hesap oluştur'),
          input(false),
          if (!edit && !byKey) ...credentialsFields('create'),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (int i = 0; i < 4; i++)
              Semantics(
                  label: 'Avatar ${i + 1}',
                  selected: avatar == i,
                  button: true,
                  child: GestureDetector(
                      onTap: () => setState(() => avatar = i),
                      child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                  width: 2,
                                  color:
                                      avatar == i ? gold : Colors.transparent)),
                          child: CustomPaint(
                              size: const Size.square(46),
                              painter: Mascot(i)))))
          ]),
          action(edit ? 'Kaydet' : 'Hesabımı oluştur', Icons.check_rounded,
              () => submit(edit ? 'update' : 'create'),
              primary: true),
          if (!edit) switchLogin(),
          if (!edit)
            note(
                'Adın ve avatarın hesabına kaydedilir. Çevrimiçi çiplerin hesabında saklanır.')
        ];
      case _Page.saved:
        return [
          title('Giriş anahtarın'),
          note(
              'Bu anahtar hesabına erişim sağlar. Güvenli bir yere kaydet ve kimseyle paylaşma.'),
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: SelectableText(player.formatted,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontFamily: 'monospace',
                      color: gold,
                      fontSize: 18,
                      fontWeight: FontWeight.bold))),
          TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: player.formatted));
                if (mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Anahtar kopyalandı')));
              },
              icon: const Icon(Icons.copy),
              label: const Text('Anahtarı kopyala')),
          action('Lobiye geç', Icons.arrow_forward_rounded,
              () => show(_Page.lobby),
              primary: true)
        ];
      case _Page.link:
        return [
          title('Parolalı giriş'),
          ...credentialsFields('linkLogin'),
          note('Aynı giriş bilgisini tekrar kaydedersen parolan değişir.'),
          action('Kaydet', Icons.lock_outline, () => submit('linkLogin'),
              primary: true)
        ];
      case _Page.profile:
        return [
          Center(
              child: CustomPaint(
                  size: const Size.square(54), painter: Mascot(player.avatar))),
          title(player.name),
          if (player.id.isNotEmpty) ...[
            action(
                'Profili düzenle', Icons.edit_outlined, () => show(_Page.edit),
                primary: true),
            action('E-posta veya telefon bağla', Icons.alternate_email,
                () => show(_Page.link)),
            action('Giriş anahtarını göster', Icons.key_rounded,
                () => show(_Page.saved)),
            TextButton(
                onPressed: () => recovery(true),
                child: const Text('Yeni kurtarma kodu oluştur')),
            Wrap(alignment: WrapAlignment.spaceEvenly, children: [
              TextButton(
                  onPressed: remove,
                  child: const Text('Profili sil',
                      style: TextStyle(color: Colors.redAccent))),
              TextButton(
                  onPressed: () => submit('logout'),
                  child: const Text('Çıkış yap'))
            ])
          ] else ...[
            note('Misafir ilerlemen bu cihazda kalır.'),
            action(
                'Hesap oluştur', Icons.person_add_alt, () => show(_Page.create),
                primary: true),
            action('Giriş ekranı', Icons.logout, () => show(_Page.welcome))
          ]
        ];
      case _Page.lobby:
        return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    if (page == _Page.lobby)
      return widget.lobby(player, () => show(_Page.profile));
    final panel = Container(
        padding: const EdgeInsets.fromLTRB(25, 25, 25, 19),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: const Color(0x99efc684)),
            gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xf5193741), Color(0xfa071922)]),
            boxShadow: const [
              BoxShadow(
                  color: Colors.black45, blurRadius: 26, offset: Offset(0, 10))
            ]),
        child: AbsorbPointer(
            absorbing: busy,
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...content(),
                  if (busy) const LinearProgressIndicator(color: gold),
                  if (error.isNotEmpty)
                    Text(error,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xffffb297)))
                ])));
    return PopScope(
        canPop: page == _Page.welcome && !busy,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) back();
        },
        child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: Stack(children: [
              const Positioned.fill(
                  child: RepaintBoundary(child: CustomPaint(painter: Dusk()))),
              SafeArea(child: LayoutBuilder(builder: (_, box) {
                final keyboard = MediaQuery.viewInsetsOf(context).bottom;
                final compact = box.maxWidth < 560 || keyboard > 0;
                return Stack(children: [
                  Positioned.fill(
                      bottom: keyboard,
                      child: SingleChildScrollView(
                          child: ConstrainedBox(
                              constraints: BoxConstraints(
                                  minHeight: max(0, box.maxHeight - keyboard)),
                              child: Center(
                                  child: Padding(
                                      padding: EdgeInsets.symmetric(
                                          horizontal: compact ? 42 : 22,
                                          vertical: 10),
                                      child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            if (!compact)
                                              const Flexible(
                                                  child: SizedBox(
                                                      width: 398,
                                                      child: FittedBox(
                                                          fit: BoxFit.scaleDown,
                                                          child: Brand()))),
                                            Flexible(
                                                key: const ValueKey(
                                                    'account-panel'),
                                                flex:
                                                    box.maxWidth < 710 ? 2 : 1,
                                                child: ConstrainedBox(
                                                    constraints:
                                                        const BoxConstraints(
                                                            maxWidth: 368),
                                                    child: panel))
                                          ])))))),
                  if (page != _Page.welcome)
                    Positioned(
                        left: 2,
                        top: 2,
                        child: IconButton(
                            tooltip: 'Geri',
                            onPressed: back,
                            icon: const Icon(Icons.arrow_back_rounded,
                                color: Colors.white)))
                ]);
              }))
            ])));
  }
}

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
      width: 370,
      height: 270,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
            width: 168,
            height: 168,
            decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: [
              BoxShadow(
                  color: Colors.black54, blurRadius: 22, offset: Offset(0, 8))
            ]),
            child: ClipOval(
                child: Image.asset('assets/efsana101.png',
                    excludeFromSemantics: true,
                    filterQuality: FilterQuality.high))),
        const SizedBox(height: 10),
        const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
                TextSpan(text: 'Efsane', children: [
                  TextSpan(text: '101', style: TextStyle(color: gold))
                ]),
                semanticsLabel: 'Efsane101',
                style: TextStyle(
                    fontSize: 60,
                    height: 1.12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1.5,
                    color: Color(0xfffff4d9),
                    shadows: [
                      Shadow(offset: Offset(0, 3), color: Color(0xff744327)),
                      Shadow(color: Colors.black87, blurRadius: 14)
                    ])))
      ]));
}

class Dusk extends CustomPainter {
  const Dusk();
  @override
  bool shouldRepaint(Dusk oldDelegate) => false;
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height, p = Paint(), r = Random(208);
    final rect = Offset.zero & s;
    c.drawRect(
        rect,
        p
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xff061828),
                Color(0xff206372),
                Color(0xffebb478),
                Color(0xff164553),
                Color(0xff041728)
              ],
              stops: [
                0,
                .38,
                .64,
                .68,
                1
              ]).createShader(rect));
    p.shader = null;
    for (int i = 0; i < 130; i++) {
      c.drawCircle(Offset(w * r.nextDouble(), h * .5 * r.nextDouble()),
          r.nextDouble() * .95, p..color = Colors.white54);
    }
    final moon = Offset(w * .117, h * .195), radius = h * .062;
    c.drawCircle(
        moon,
        radius * 4,
        p
          ..shader = const RadialGradient(
                  colors: [Color(0x99ffd289), Color(0x00ffc789)])
              .createShader(Rect.fromCircle(center: moon, radius: radius * 4)));
    p.shader = null;
    c.drawCircle(moon, radius, p..color = const Color(0xffffeabc));
    for (int i = 0; i < 3; i++) {
      final path = Path()..moveTo(0, h * .675);
      for (int x = 0; x <= 110; x++) {
        final t = x / 110;
        path.lineTo(
            t * w,
            h *
                (.45 +
                    i * .069 +
                    sin(14 * t + i) * .061 +
                    sin(38 * t + 2 * i) * .026 +
                    r.nextDouble() * .016));
      }
      c.drawPath(
          path
            ..lineTo(w, h * .675)
            ..close(),
          p
            ..color = const [
              Color(0xff42717a),
              Color(0xff205061),
              Color(0xff103745)
            ][i]);
    }
    for (int i = 0; i < 150; i++) {
      final t = r.nextDouble(),
          x = w * (.23 + (r.nextDouble() - .5) * (.16 + t * .42));
      c.drawRect(
          Rect.fromLTWH(x, h * (.676 + .3 * t), w * r.nextDouble() * .04, 1),
          p..color = const Color(0x49fdd296));
    }
    for (final side in [0, 1]) {
      for (int i = 0; i < 76; i++) {
        final t = r.nextDouble(),
            x = w * (side == 0 ? t * .29 : 1 - t * .27),
            base = h * (1.04 - t * .09),
            a = h * (.09 + r.nextDouble() * .55) * (1 - t);
        final tree = Path();
        for (int j = 0; j < 6; j++) {
          final y = base - a + j * a * .126, b = (.04 + j * .021) * a;
          tree.moveTo(x, y);
          tree.lineTo(x - b, y + .28 * a);
          tree.lineTo(x + b, y + .28 * a);
          tree.close();
        }
        c.drawPath(tree, p..color = const Color(0xff051d28));
      }
    }
    c.drawRect(
        rect,
        p
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0xa6041521)],
              stops: [.67, 1]).createShader(rect));
  }
}
