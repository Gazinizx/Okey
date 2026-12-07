import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Falls back to DNS-over-HTTPS when the device's configured DNS resolver
/// cannot resolve a game service hostname. TLS still verifies the original
/// hostname after the TCP socket is connected to the resolved IP address.
class OkeyDnsHttpOverrides extends HttpOverrides {
  static final Map<String, _CachedAddresses> _cache = {};

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.connectionFactory = (uri, proxyHost, proxyPort) async {
      if (proxyHost != null) {
        return Socket.startConnect(proxyHost, proxyPort ?? uri.port);
      }

      final literal = InternetAddress.tryParse(uri.host);
      if (literal != null) {
        return Socket.startConnect(literal, uri.port);
      }

      final addresses = await _lookup(uri.host);
      Object? lastError;
      for (final address in addresses) {
        try {
          return await Socket.startConnect(address, uri.port);
        } catch (error) {
          lastError = error;
        }
      }
      throw SocketException(
        'Unable to connect to ${uri.host}: ${lastError ?? 'no DNS addresses'}',
      );
    };
    return client;
  }

  static Future<List<InternetAddress>> _lookup(String host) async {
    // Cloudflare workers.dev is served by Cloudflare anycast IPs. Pin this
    // app's Worker hostname so DNS failure on the device cannot block startup.
    if (host == 'okey.y7923934.workers.dev') {
      return [
        InternetAddress('104.18.12.15'),
        InternetAddress('104.18.13.15'),
      ];
    }
    final cached = _cache[host];
    if (cached != null && cached.expiresAt.isAfter(DateTime.now())) {
      return cached.addresses;
    }

    try {
      final system = await InternetAddress.lookup(
        host,
        type: InternetAddressType.IPv4,
      ).timeout(const Duration(seconds: 2));
      if (system.isNotEmpty) {
        _cache[host] = _CachedAddresses(
          system,
          DateTime.now().add(const Duration(minutes: 5)),
        );
        return system;
      }
    } catch (_) {
      // Continue with the HTTPS DNS fallback below.
    }

    final resolved = await _resolveOverHttps(host);
    if (resolved.isEmpty) {
      throw SocketException('DNS lookup failed for $host');
    }
    _cache[host] = _CachedAddresses(
      resolved,
      DateTime.now().add(const Duration(minutes: 5)),
    );
    return resolved;
  }

  static Future<List<InternetAddress>> _resolveOverHttps(String host) async {
    const resolvers = <({String host, String ip, String path})>[
      (host: 'dns.google', ip: '8.8.8.8', path: '/resolve'),
      (host: 'cloudflare-dns.com', ip: '1.1.1.1', path: '/dns-query'),
    ];

    for (final resolver in resolvers) {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 5);
      client.connectionFactory = (uri, proxyHost, proxyPort) {
        if (proxyHost != null) {
          return Socket.startConnect(proxyHost, proxyPort ?? uri.port);
        }
        return Socket.startConnect(
          InternetAddress.tryParse(resolver.ip)!,
          uri.port,
        );
      };

      try {
        final uri = Uri.https(resolver.host, resolver.path, {
          'name': host,
          'type': 'A',
        });
        final request = await client.getUrl(uri).timeout(
              const Duration(seconds: 5),
            );
        request.headers.set(HttpHeaders.acceptHeader, 'application/dns-json');
        final response = await request.close().timeout(
              const Duration(seconds: 5),
            );
        final body = await response.transform(utf8.decoder).join();
        if (response.statusCode != HttpStatus.ok) continue;

        final json = jsonDecode(body) as Map<String, dynamic>;
        final answers = json['Answer'];
        if (answers is! List) continue;
        final addresses = <InternetAddress>[];
        for (final answer in answers) {
          if (answer is Map && answer['type'] == 1 && answer['data'] is String) {
            final address = InternetAddress.tryParse(answer['data'] as String);
            if (address != null) addresses.add(address);
          }
        }
        if (addresses.isNotEmpty) return addresses;
      } catch (_) {
        // Try the next independent DNS-over-HTTPS resolver.
      } finally {
        client.close(force: true);
      }
    }
    return const [];
  }
}

class _CachedAddresses {
  const _CachedAddresses(this.addresses, this.expiresAt);

  final List<InternetAddress> addresses;
  final DateTime expiresAt;
}
