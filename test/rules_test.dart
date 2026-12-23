import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:okey_game/rules.dart';

void main() {
  test('seed 20: tied runs use the same physical copies as the worker', () {
    final state = deal(false, Random(20))..['indicator'] = 41;
    final ids = [
      71,
      74,
      42,
      69,
      28,
      33,
      30,
      34,
      37,
      39,
      85,
      87,
      88,
      86,
      9,
      61,
      52,
      54,
      56
    ];
    expect(Rules(state).split(ids, false, 101), [
      [71, 74, 42, 69],
      [28, 33, 30, 34, 37, 39],
      [85, 87, 88],
      [86, 9, 61],
      [52, 54, 56]
    ]);
  });
}
