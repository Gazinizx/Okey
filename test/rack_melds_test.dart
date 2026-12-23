import 'package:flutter_test/flutter_test.dart';
import 'package:okey_game/rules.dart';
import 'package:okey_game/rack_melds.dart';

void main() {
  final rules = Rules({'classic': false, 'indicator': 102});
  test('runs respect direction, gaps and shelf boundaries', () {
    expect(rackMelds(rules, [4, 2, 0, null, 8, 10, 12, 16, 14], 6, []), [
      [4, 2, 0]
    ]);
    expect(rackMelds(rules, [0, 4, 2, null, 8, 10], 6, []), isEmpty);
    expect(rackMelds(rules, [0, 2, 4, 6, 8, 10], 15, []), [
      [0, 2, 4, 6, 8, 10]
    ]);
  });
  test('touching run and set never reuse a physical tile', () {
    final slots = [0, 2, 4, 6, 32, 58];
    expect(rackMelds(rules, slots, 15, []), [
      [0, 2, 4],
      [6, 32, 58]
    ]);
    expect(
        rackMelds(rules, slots, 15, [
          [0, 2, 4]
        ]),
        [
          [6, 32, 58]
        ]);
    expect(rackMelds(rules, [0, 1, 26], 15, []), isEmpty);
  });
  test('joker, false joker and classic wrap', () {
    expect(rackMelds(rules, [0, 78, 4], 15, []), [
      [0, 78, 4]
    ]);
    expect(rackMelds(rules, [0, 104, 4], 15, []), isEmpty);
    expect(rackMelds(rules, [22, 24, 0], 15, []), isEmpty);
    final classic = Rules({'classic': true, 'indicator': 102});
    expect(rackMelds(classic, [0, 24, 22], 15, []), [
      [0, 24, 22]
    ]);
  });
}
