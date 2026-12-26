import 'package:flutter_test/flutter_test.dart';
import 'package:okey_game/rules.dart';
import 'package:okey_game/rack_melds.dart';

void main() {
  test('insert shifts occupied neighbors on either shelf without swapping', () {
    final s = <int?>[0, 1, 2, 3, 4, 5, null, null, 8, 9];
    insertOnRack(s, 5, 0, 3);
    expect(s, [1, 2, 3, 0, 4, 5, null, null, 8, 9]);
    insertOnRack(s, 5, 4, 1);
    expect(s, [1, 4, 2, 3, 0, 5, null, null, 8, 9]);
    insertOnRack(s, 5, 0, 9);
    expect(s, [null, 4, 2, 3, 0, 5, null, 8, 9, 1]);
    insertOnRack(s, 5, 3, 6);
    expect(s, [null, 4, 2, null, 0, 5, 3, 8, 9, 1]);
    insertOnRack(s, 5, 1, 5);
    expect(s, [null, 1, 2, null, 0, 4, 5, 3, 8, 9]);
  });
  test('selected run stays together at a shelf edge', () {
    final s = <int?>[0, 2, 4, null, null, 5, 6, 7, 8, 9];
    insertOnRack(s, 5, 1, 9, width: 3, grip: 1);
    expect(s, [5, 6, 7, null, null, 8, 9, 0, 2, 4]);
  });
  test('all pairs of slots preserve the hand and place the picked tile', () {
    for (final length in [15, 22, 32]) {
      for (int i = 0; i < length; i++) {
        for (int j = 0; j < 32; j++) {
          final s = List<int?>.generate(32, (k) => k < length ? k : null);
          insertOnRack(s, 16, i, j);
          expect(s[j], i);
          expect(s.nonNulls.toList()..sort(), List.generate(length, (k) => k));
        }
      }
    }
  });
  final rules = Rules({'classic': false, 'indicator': 102});
  test('runs respect direction, gaps and shelf boundaries', () {
    expect(
        rackBlocks(rules, [4, 2, 0, null, 8, 10, 12, 16, 14], 6, pairs: false),
        [
          [4, 2, 0]
        ]);
    expect(rackBlocks(rules, [0, 4, 2, null, 8, 10], 6, pairs: false), isEmpty);
    expect(rackBlocks(rules, [0, 2, 4, 6, 8, 10], 15, pairs: false), [
      [0, 2, 4, 6, 8, 10]
    ]);
  });
  test('touching groups are never split by the app', () {
    expect(rackBlocks(rules, [0, 2, 4, 6, 32, 58], 16, pairs: false), isEmpty);
    expect(rackBlocks(rules, [0, 2, 4, null, 6, 32, 58], 16, pairs: false), [
      [0, 2, 4],
      [6, 32, 58]
    ]);
    expect(rackBlocks(rules, [0, 1, 2, 3, null, 4, 5], 16, pairs: true), [
      [4, 5]
    ]);
  });
  test('manual and arranged groups count each physical tile only once', () {
    final slots = <int?>[0, 2, 4, null, 12, 38, 64, null, 8, 9, null, 10];
    final before = List.of(slots);
    expect(
        rackGroups(rules, slots, 16, [
          [0, 2, 4]
        ]),
        [
          [0, 2, 4],
          [12, 38, 64],
          [8, 9]
        ]);
    expect(slots, before);
    slots[6] = null;
    expect(rackGroups(rules, slots, 16, []), [
      [0, 2, 4],
      [8, 9]
    ]);
  });
  test('joker, false joker and classic wrap', () {
    expect(rackBlocks(rules, [0, 78, 4], 15, pairs: false), [
      [0, 78, 4]
    ]);
    expect(rackBlocks(rules, [0, 104, 4], 15, pairs: false), isEmpty);
    expect(rackBlocks(rules, [22, 24, 0], 15, pairs: false), isEmpty);
    final classic = Rules({'classic': true, 'indicator': 102});
    expect(rackBlocks(classic, [0, 24, 22], 15, pairs: false), [
      [0, 24, 22]
    ]);
  });
}
