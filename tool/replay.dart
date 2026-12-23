// Emit deterministic matches, including rejected actions, for the JS verifier.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import '../lib/rules.dart';

class Replay extends Rules {
  Replay(super.s);
  final moves = <Map<String, dynamic>>[];

  @override
  String? play(int p, String action, List<int> ids) {
    final error = super.play(p, action, ids);
    moves.add({
      'p': p,
      'action': action,
      'ids': ids,
      'error': error,
      'after': jsonEncode(s)
    });
    return error;
  }
}

Future<void> main(List<String> args) async {
  final rounds = args.isEmpty ? 100 : int.parse(args.single);
  if (rounds < 1) throw ArgumentError('Positive round count required');
  for (final classic in [false, true]) {
    for (int seed = 0; seed < rounds; seed++) {
      final s = deal(classic, Random(seed));
      final replay = Replay(s);
      final initial = jsonDecode(jsonEncode(s));
      int turns = 0;
      while (s['winner'] == null) {
        final int p = s['turn'];
        final before = jsonEncode(s);
        if (replay.play((p + 1) % 4, 'çek', []) == null ||
            before != jsonEncode(s)) {
          throw StateError('Out-of-turn mutation: classic=$classic seed=$seed');
        }
        replay.bot();
        final all = <int>[
          s['indicator'],
          ...s['deck'] as List<int>,
          for (final field in ['hands', 'groups', 'piles'])
            for (final group in s[field]) ...group as List<int>
        ];
        if (++turns > 60 ||
            s['turn'] == p ||
            all.length != 106 ||
            all.toSet().length != 106 ||
            all.any((i) => i < 0 || i > 105)) {
          throw StateError(
              'Invalid turn: classic=$classic seed=$seed turn=$turns');
        }
      }
      stdout.writeln(jsonEncode({
        'seed': seed,
        'initial': initial,
        'moves': replay.moves,
        'final': s
      }));
      await stdout.flush();
    }
  }
}
