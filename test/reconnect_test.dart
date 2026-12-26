import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:okey_game/arena.dart';

class StubSocket implements WebSocket {
  final stream = StreamController<dynamic>();
  bool closed = false;
  @override
  int get readyState => closed ? WebSocket.closed : WebSocket.open;
  @override
  Duration? pingInterval;
  @override
  Future<void> close([int? code, String? reason]) async {
    closed = true;
  }

  @override
  StreamSubscription<dynamic> listen(void Function(dynamic)? onData,
          {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      stream.stream.listen(onData,
          onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class Client extends ArenaClient {
  final pending = <Completer<WebSocket>>[];
  @override
  Future<WebSocket> openSocket(String game, String key) {
    final c = Completer<WebSocket>();
    pending.add(c);
    return c.future;
  }
}

void main() {
  test('old frames and delayed connections cannot refresh a new game',
      () async {
    final client = Client();
    addTearDown(client.close);
    int count = 0;
    Future<void> start(String game) =>
        client.listen(game, 'test', () => count++);
    final first = start('a'), second = start('b');
    final a = StubSocket(), b = StubSocket();
    client.pending.first.complete(a);
    client.pending.last.complete(b);
    await Future.wait([first, second]);
    expect(a.closed, true);
    expect(count, 1);
    final third = start('c');
    b.stream.add(1);
    await b.stream.close();
    expect(count, 1);
    client.pending.last.completeError(const SocketException('offline'));
    await third;
    await start('c');
    expect(client.pending.length, 3);
    expect(client.connected, false);
  });
}
