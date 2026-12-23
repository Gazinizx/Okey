import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:okey_game/rules.dart';

void main() {
  test('progressive series and pairs have distinct thresholds', () {
    final s = deal(false, Random(1))
      ..['indicator'] = 102
      ..['progressive'] = true;
    final g = Rules(s);
    final run = [18, 20, 22, 24, 44, 46, 48, 50, 70, 72, 74, 76];
    s['hands'][0] = [...run, 0];
    expect(g.play(0, 'aç:4,4,4', run), isNull);
    expect(s['seriesMin'], 139);
    s['opened'][0] = 0;
    s['hands'][0] = [...run, 0];
    expect(g.play(0, 'aç:4,4,4', run), isNotNull);
    s['hands'][0] = List.generate(11, (i) => i);
    expect(g.play(0, 'çift', List.generate(10, (i) => i)), isNull);
    expect(s['pairsMin'], 6);
  });
  test('joker exchange and going out from hand', () {
    final s = deal(false, Random(2))..['indicator'] = 102;
    s['hands'][0] = [2, 8];
    s['groups'] = [
      [0, 78, 4]
    ];
    final g = Rules(s);
    expect(g.play(0, 'okey:0', [2]), isNotNull);
    s['opened'][0] = 1;
    expect(g.play(0, 'okey:0', [2]), isNull);
    expect(s['hands'][0], [8, 78]);
    expect(s['groups'][0], [0, 2, 4]);
    s['opened'] = [0, 0, 0, 0];
    s['groups'] = [];
    s['hands'][0] = [0, 2, 4, 8];
    expect(g.play(0, 'aç:3', [0, 2, 4]), isNull);
    expect(g.play(0, 'at', [8]), isNull);
    expect(s['scores'][0], -202);
  });
}
