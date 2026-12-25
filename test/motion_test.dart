import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:okey_game/main.dart';
import 'package:okey_game/rules.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Reduced motion, team award, review and refund', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!),
        home: Game(await SharedPreferences.getInstance())));
    await t.tap(find.text('Oyuna başla'));
    await t.pumpAndSettle();
    final dynamic st = t.state(find.byType(Game));
    st.online = true;
    st.wallet = <String, dynamic>{
      'v': 2,
      'options': {'teams': true},
      'winners': [0, 2],
      'payout': 150,
      'held': false,
      'scores': [12, 23, 34, 45]
    };
    st.local['winner'] = 2;
    void refresh() {
      st.repaint(() => st.update(view(st.local, 0)));
    }

    refresh();
    await t.pump();
    expect(find.text('Takımın kazandı'), findsOneWidget);
    expect(find.text('+150 çip'), findsOneWidget);
    expect(t.binding.transientCallbackCount, 0);
    st.wallet['held'] = true;
    refresh();
    await t.pump();
    expect(find.text('Sonuç incelemede'), findsOneWidget);
    expect(find.text('+150 çip'), findsNothing);
    st.wallet['held'] = false;
    st.local['winner'] = -1;
    refresh();
    await t.pump();
    expect(find.text('Çipler iade edildi'), findsOneWidget);
    expect(find.text('Kaybettin'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  for (final size in [
    const Size(568, 320),
    const Size(915, 412),
    const Size(1024, 768)
  ]) {
    testWidgets('Result animation, rematch and lobby $size', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      await t.pumpWidget(
          MaterialApp(home: Game(await SharedPreferences.getInstance())));
      await t.pumpAndSettle();
      await t.tap(find.text('Oyuna başla'));
      await t.pumpAndSettle();
      final dynamic state = t.state(find.byType(Game));
      for (final winner in [0, 1, -1]) {
        state.local['winner'] = winner;
        state.local['scores'] = [-101, 24, 66, 72];
        state.repaint(() => state.update(view(state.local, 0)));
        await t.pump();
        await t.pump(const Duration(milliseconds: 240));
        expect(
            find.text(winner == 0
                ? 'Kazandın'
                : winner == 1
                    ? 'Kaybettin'
                    : 'Berabere'),
            findsOneWidget);
        await t.pumpAndSettle();
        expect(t.binding.transientCallbackCount, 0);
        expect(t.takeException(), isNull);
        await t.tap(find.text(winner == -1 ? 'Lobi' : 'Tekrar oyna'));
        await t.pumpAndSettle();
        if (winner != -1) expect(state.board['winner'], isNull);
      }
      expect(find.text('Oyuna başla'), findsOneWidget);
      expect(state.coins, 1050);
    });
  }
}
