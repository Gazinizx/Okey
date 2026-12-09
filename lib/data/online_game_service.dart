import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import '../domain/game_mode.dart';

class OnlineRoomSession {
  const OnlineRoomSession({
    required this.roomId,
    required this.playerId,
    required this.token,
    required this.seat,
  });

  final String roomId;
  final String playerId;
  final String token;
  final int seat;
}

class OnlineGameService {
  OnlineGameService({
    http.Client? client,
    this.baseUrl = 'https://okey.y7923934.workers.dev',
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;

  Future<OnlineRoomSession> joinRoom({
    required String roomId,
    required String accessToken,
    required GameMode mode,
    bool teamGame = false,
  }) async {
    final response = await _client.post(
      _uri(roomId, 'join'),
      headers: {
        'content-type': 'application/json',
        'authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'mode': mode == GameMode.classic ? 'classic' : '101',
        'teamGame': teamGame,
      }),
    );
    final data = _decode(response);
    return OnlineRoomSession(
      roomId: roomId,
      playerId: data['playerId'] as String,
      token: data['token'] as String,
      seat: data['seat'] as int,
    );
  }

  Future<Map<String, dynamic>> getRoom(String roomId) async {
    final response = await _client.get(_uri(roomId));
    return _decode(response);
  }

  Future<Map<String, dynamic>> startGame(OnlineRoomSession session) async {
    final response = await _client.post(
      _uri(session.roomId, 'start'),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({'token': session.token}),
    );
    return _decode(response);
  }

  Future<Map<String, dynamic>> sendAction(
    OnlineRoomSession session, {
    required String type,
    Map<String, dynamic> payload = const {},
  }) async {
    final response = await _client.post(
      _uri(session.roomId, 'action'),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({'token': session.token, 'type': type, ...payload}),
    );
    return _decode(response);
  }

  WebSocketChannel connect(OnlineRoomSession session) {
    final uri = _uri(session.roomId).replace(
      scheme: 'wss',
      queryParameters: {'token': session.token},
    );
    return WebSocketChannel.connect(uri);
  }

  void sendChat(WebSocketChannel channel, {required String channelName, required String message}) {
    channel.sink.add(jsonEncode({'type': 'chat', 'channel': channelName, 'message': message}));
  }

  Uri _uri(String roomId, [String? action]) {
    final safeRoom = Uri.encodeComponent(roomId);
    final suffix = action == null ? '' : '/$action';
    return Uri.parse('$baseUrl/rooms/$safeRoom$suffix');
  }

  Map<String, dynamic> _decode(http.Response response) {
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Sunucudan geçersiz yanıt alındı.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw OnlineGameException(
        decoded['error']?.toString() ?? 'Sunucu isteği başarısız.',
        response.statusCode,
      );
    }
    return decoded;
  }

  void close() => _client.close();
}

class OnlineGameException implements Exception {
  const OnlineGameException(this.message, this.statusCode);

  final String message;
  final int statusCode;

  @override
  String toString() => message;
}
