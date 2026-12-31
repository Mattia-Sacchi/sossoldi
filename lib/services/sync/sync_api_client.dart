import 'dart:async';
import 'dart:convert';
import 'dart:io' show InternetAddress, InternetAddressType;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:http/http.dart' as http;

import 'sync_secret_store.dart';

enum SyncApiErrorKind {
  network,
  notSossoldi,
  unsupportedVersion,
  invalidAddress,
  insecureAddress,
  httpsRequired,
  // The server answered with an HTTP error: see SyncApiException.status.
  server,
}

class SyncApiException implements Exception {
  const SyncApiException(this.kind, this.title, {this.status, this.detail});

  const SyncApiException.http(int this.status, this.title, [this.detail])
    : kind = SyncApiErrorKind.server;

  final SyncApiErrorKind kind;

  // HTTP status, only when the server answered.
  final int? status;
  final String title;
  final String? detail;

  bool get isNetwork => kind == SyncApiErrorKind.network;
  bool get isNotSossoldi => kind == SyncApiErrorKind.notSossoldi;
  bool get isUnsupportedVersion => kind == SyncApiErrorKind.unsupportedVersion;
  bool get isInvalidAddress => kind == SyncApiErrorKind.invalidAddress;
  bool get isInsecureAddress => kind == SyncApiErrorKind.insecureAddress;
  bool get isHttpsRequired => kind == SyncApiErrorKind.httpsRequired;
  bool get isUnauthorized => status == 401;

  @override
  String toString() =>
      'SyncApiException(${kind.name}${status == null ? '' : ' $status'}, '
      '$title${detail == null ? '' : ': $detail'})';
}

class SyncServerInfo {
  const SyncServerInfo({
    required this.apiVersion,
    required this.registrationOpen,
  });

  static const String serviceName = 'sossoldi-sync';
  static const int supportedApiVersion = 1;

  final int apiVersion;
  final bool registrationOpen;
}

class TokenResponse {
  TokenResponse.fromJson(Map<String, Object?> json)
    : accessToken = json['accessToken'] as String,
      refreshToken = json['refreshToken'] as String,
      deviceId = json['deviceId'] as String,
      userId = json['userId'] as String;

  final String accessToken;
  final String refreshToken;
  final String deviceId;
  final String userId;
}

class SyncApiClient {
  SyncApiClient({
    required this.baseUrl,
    required SyncSecretStore secrets,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 30),
  }) : _secrets = secrets,
       _http = httpClient ?? http.Client();

  final String baseUrl;
  final SyncSecretStore _secrets;
  final http.Client _http;
  final Duration timeout;

  // Plain http only reaches this device or the local network: on the
  // internet the access tokens would travel readable.
  static String normalizeBaseUrl(
    String url, {
    bool allowLocalHttp = kDebugMode,
  }) {
    var address = url.trim();
    while (address.endsWith('/')) {
      address = address.substring(0, address.length - 1);
    }
    final uri = Uri.tryParse(address);
    if (uri == null ||
        !(uri.scheme == 'https' || uri.scheme == 'http') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const SyncApiException(
        SyncApiErrorKind.invalidAddress,
        'Invalid server address',
      );
    }
    // Release builds block cleartext traffic at the Android level anyway.
    if (uri.scheme == 'http' && !allowLocalHttp) {
      throw const SyncApiException(
        SyncApiErrorKind.httpsRequired,
        'Plain http needs a development build',
      );
    }
    if (uri.scheme == 'http' && !isLocalNetworkHost(uri.host)) {
      throw const SyncApiException(
        SyncApiErrorKind.insecureAddress,
        'Plain http outside the local network',
      );
    }
    return address;
  }

  static bool isPlainHttp(String baseUrl) =>
      Uri.parse(baseUrl).scheme == 'http';

  static bool isLocalNetworkHost(String host) {
    final name = host.toLowerCase();
    if (name == 'localhost' || name.endsWith('.local')) return true;
    final address = InternetAddress.tryParse(name);
    if (address == null) return false;
    if (address.isLoopback || address.isLinkLocal) return true;
    final bytes = address.rawAddress;
    if (address.type == InternetAddressType.IPv4) {
      return bytes[0] == 10 ||
          (bytes[0] == 172 && bytes[1] >= 16 && bytes[1] <= 31) ||
          (bytes[0] == 192 && bytes[1] == 168);
    }
    return (bytes[0] & 0xfe) == 0xfc;
  }

  Future<SyncServerInfo> health() async {
    final Map<String, Object?> body;
    try {
      body = await _send('GET', '/healthz', authenticated: false);
    } on FormatException {
      throw const SyncApiException(
        SyncApiErrorKind.notSossoldi,
        'Not a Sossoldi sync server',
      );
    } on SyncApiException catch (error) {
      // 503: a Sossoldi server whose database is down. Other errors (404,
      // a login page...) mean something else answers at this address.
      if (error.isNetwork || error.status == 503) rethrow;
      throw const SyncApiException(
        SyncApiErrorKind.notSossoldi,
        'Not a Sossoldi sync server',
      );
    }
    if (body['service'] != SyncServerInfo.serviceName) {
      throw const SyncApiException(
        SyncApiErrorKind.notSossoldi,
        'Not a Sossoldi sync server',
      );
    }
    final info = SyncServerInfo(
      apiVersion: (body['apiVersion'] as num?)?.toInt() ?? 0,
      registrationOpen: body['registration'] == true,
    );
    if (info.apiVersion != SyncServerInfo.supportedApiVersion) {
      throw SyncApiException(
        SyncApiErrorKind.unsupportedVersion,
        'Unsupported server API version ${info.apiVersion}',
      );
    }
    return info;
  }

  Future<TokenResponse> register({
    required String username,
    required String authKey,
    required Map<String, Object?> kdf,
    required List<Map<String, Object?>> wrappedKeys,
    required String deviceName,
    required String platform,
  }) async {
    final tokens = TokenResponse.fromJson(
      await _send(
        'POST',
        '/v1/auth/register',
        body: {
          'username': username,
          'authKey': authKey,
          'kdf': kdf,
          'wrappedKeys': wrappedKeys,
          'deviceName': deviceName,
          'platform': platform,
        },
        authenticated: false,
      ),
    );
    await _storeTokens(tokens);
    return tokens;
  }

  Future<Map<String, Object?>> prelogin(String username) async {
    final body = await _send(
      'GET',
      '/v1/auth/prelogin',
      query: {'username': username},
      authenticated: false,
    );
    return body['kdf'] as Map<String, Object?>;
  }

  Future<TokenResponse> login({
    required String username,
    required String authKey,
    required String deviceName,
    required String platform,
  }) async {
    final tokens = TokenResponse.fromJson(
      await _send(
        'POST',
        '/v1/auth/login',
        body: {
          'username': username,
          'authKey': authKey,
          'deviceName': deviceName,
          'platform': platform,
        },
        authenticated: false,
      ),
    );
    await _storeTokens(tokens);
    return tokens;
  }

  Future<void> logout() async {
    await _send('POST', '/v1/auth/logout');
  }

  Future<List<Map<String, Object?>>> getKeys() async =>
      ((await _send('GET', '/v1/keys'))['keys'] as List)
          .cast<Map<String, Object?>>();

  Future<void> _storeTokens(TokenResponse tokens) async {
    await _secrets.write(SyncSecretKeys.accessToken, tokens.accessToken);
    await _secrets.write(SyncSecretKeys.refreshToken, tokens.refreshToken);
    await _secrets.write(SyncSecretKeys.userId, tokens.userId);
  }

  Future<Map<String, Object?>> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool authenticated = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final request = http.Request(method, uri)
      ..headers['Accept'] = 'application/json';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    if (authenticated) {
      final token = await _secrets.read(SyncSecretKeys.accessToken);
      if (token == null) {
        throw const SyncApiException.http(401, 'Not logged in');
      }
      request.headers['Authorization'] = 'Bearer $token';
    }
    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _http.send(request).timeout(timeout),
      );
    } on TimeoutException {
      throw const SyncApiException(
        SyncApiErrorKind.network,
        'The server did not answer in time',
      );
    } catch (error) {
      throw SyncApiException(
        SyncApiErrorKind.network,
        'Server not reachable',
        detail: '$error',
      );
    }
    if (response.statusCode >= 400) {
      String title = 'HTTP ${response.statusCode}';
      String? detail;
      try {
        final problem = jsonDecode(response.body) as Map<String, Object?>;
        title = (problem['title'] as String?) ?? title;
        detail = problem['detail'] as String?;
      } catch (_) {}
      throw SyncApiException.http(response.statusCode, title, detail);
    }
    if (response.body.isEmpty) return const {};
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    return decoded is Map<String, Object?> ? decoded : const {};
  }

  void close() => _http.close();
}
