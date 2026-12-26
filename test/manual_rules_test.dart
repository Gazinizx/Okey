import 'dart:convert';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:okey_game/rules.dart';

void main() {
  late StateMap s;
  late Rules r;
  setUp(() {
    s = deal(false, Random(11))..['indicator'] = 102;
    r = Rules(s);
  });
  void rejected(String op, List<int> ids) {
    final before = jsonEncode(s);
    expect(r.play(0, op, ids), isNotNull);
    expect(jsonEncode(s), before);
  }

  test('draw and return do not accept extra tiles', () {
    s['drawn'] = false;
    final ids = <int>[s['hands'][0][0]];
    s['piles'][3].add(2);
    rejected('çek', ids);
    rejected('sol', ids);
    expect(r.play(0, 'sol', []), isNull);
    rejected('iade', ids);
  });
  test('opened players must use the physical left tile or return it', () {
    s['opened'][0] = 2;
    s['groups'] = [
      [0, 2, 4],
      [1, 3, 5]
    ];
    s['hands'][0] = [7, 10, 12];
    s['drawn'] = false;
    s['piles'][3] = [6];
    expect(r.play(0, 'sol', []), isNull);
    rejected('at', [12]);
    rejected('işle:1', [7]);
    rejected('işle:4', [6]);
    expect(r.play(0, 'işle:1', [6]), isNull);
    expect(s['groups'], [
      [0, 2, 4],
      [1, 3, 5, 6]
    ]);
    expect(s['taken'], isNull);
    expect(r.play(0, 'at', [12]), isNull);
  });
  test('left tile can be returned after opening', () {
    s['opened'][0] = 1;
    s['drawn'] = false;
    s['piles'][3] = [67];
    s['hands'][0] = [1, 4];
    expect(r.play(0, 'sol', []), isNull);
    expect(r.play(0, 'iade', []), isNull);
    expect(s['piles'][3], [67]);
    expect(s['hands'][0], [1, 4]);
  });
  test('progressive series and pair thresholds advance separately', () {
    s['progressive'] = true;
    s['hands'][0] = [18, 20, 22, 24, 44, 46, 48, 50, 70, 72, 74, 76, 0];
    expect(
        r.play(0, 'aç:4,4,4', List<int>.from(s['hands'][0].take(12))), isNull);
    expect(s['seriesMin'], 139);
    s['turn'] = 1;
    s['hands'][1] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 12];
    expect(r.play(1, 'çift:2,2,2,2,2', List.generate(10, (i) => i)), isNull);
    expect(s['pairsMin'], 6);
    expect(s['seriesMin'], 139);
  });
  test('okey finish doubles penalties including pairs', () {
    s['opened'] = [1, 0, 2, 1];
    s['hands'] = [
      [78],
      [8],
      [2, 6],
      [10]
    ];
    expect(r.play(0, 'at', [78]), isNull);
    expect(s['scores'], [-202, 404, 24, 12]);
  });
  test(
      'pair opening cannot turn into a run, series may add pairs only after pair opening',
      () {
    s['opened'][0] = 2;
    s['hands'][0] = [0, 1, 2, 4, 8];
    rejected('aç:3', [0, 2, 4]);
    s['opened'][0] = 1;
    rejected('çift:2', [0, 1]);
    s['opened'][1] = 2;
    expect(r.play(0, 'çift:2', [0, 1]), isNull);
  });
}
