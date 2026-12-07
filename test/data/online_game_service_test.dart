import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:okey/data/online_game_service.dart';
import 'package:okey/domain/game_mode.dart';

void main() {
  group('OnlineGameService', () {
    test('joins a Classic room using the authenticated Supabase session', () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/rooms/table_1/join');
        expect(request.headers['authorization'], 'Bearer valid-supabase-jwt');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body.containsKey('playerId'), isFalse);
        expect(body['mode'], 'classic');
        return http.Response(
          jsonEncode({
            'playerId': 'supabase-user-id',
            'token': 'session-token',
            'seat': 2,
          }),
          200,
        );
      });
      final service = OnlineGameService(client: client);
      final session = await service.joinRoom(
        roomId: 'table_1',
        accessToken: 'valid-supabase-jwt',
        mode: GameMode.classic,
      );
      expect(session.playerId, 'supabase-user-id');
      expect(session.token, 'session-token');
      expect(session.seat, 2);
      service.close();
    });

    test('surfaces server errors with their HTTP status', () async {
      final client = MockClient((_) async =>
          http.Response(jsonEncode({'error': 'Masa dolu'}), 409));
      final service = OnlineGameService(client: client);
      await expectLater(
        service.joinRoom(
          roomId: 'full_table',
          accessToken: 'valid-supabase-jwt',
          mode: GameMode.okey101,
        ),
        throwsA(
          isA<OnlineGameException>()
              .having((error) => error.statusCode, 'statusCode', 409)
              .having((error) => error.message, 'message', 'Masa dolu'),
        ),
      );
      service.close();
    });
  });
}
