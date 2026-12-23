import 'dart:isolate';
import 'rules.dart';

typedef TurnJob = ({StateMap state, int? discard});
typedef TurnResult = ({StateMap state, String? error});

TurnResult evaluateTurn(TurnJob job) {
  final rules = Rules(job.state);
  final tile = job.discard;
  if (tile == null) {
    rules.bot();
    return (state: job.state, error: null);
  }
  return (state: job.state, error: rules.play(0, 'at', [tile]));
}

// Keep the closure outside the widget so it captures only a copy of the game.
Future<TurnResult> backgroundTurn(TurnJob job) =>
    Isolate.run(() => evaluateTurn(job), debugName: 'okey-turn');
