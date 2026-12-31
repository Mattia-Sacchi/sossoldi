import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../database/repositories/sync_repository.dart';
import '../database/sossoldi_database.dart';
import '../database/sync_identity.dart';
import 'sync_api_client.dart';
import 'sync_crypto.dart';
import 'sync_secret_store.dart';

class PendingLogin {
  PendingLogin._(this._api, this.username);

  final SyncApiClient _api;
  final String username;
  late final String _keyId;
  late final Uint8List _dataKey;
}

class SyncException implements Exception {
  const SyncException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SyncService {
  SyncService({
    required SossoldiDatabase database,
    required SyncSecretStore secrets,
    required this.deviceName,
    required this.platform,
    http.Client? httpClient,
  }) : _secrets = secrets,
       _httpClient = httpClient,
       _repository = SyncRepository(database: database);

  final SyncSecretStore _secrets;
  final SyncRepository _repository;
  final http.Client? _httpClient;
  final String deviceName;
  final String platform;

  Future<SyncServerInfo> checkServer(String serverUrl) =>
      _client(SyncApiClient.normalizeBaseUrl(serverUrl)).health();

  // Returns the recovery code: shown once, never stored.
  Future<String> register({
    required String serverUrl,
    required String username,
    required String password,
  }) async {
    final api = _client(SyncApiClient.normalizeBaseUrl(serverUrl));
    await api.health();

    final kdf = KdfParams.recommended();
    final keys = await SyncCrypto.derivePasswordKeys(password, kdf);
    final dataKey = SyncCrypto.randomBytes(SyncCrypto.keyLength);
    final recoveryKey = SyncCrypto.randomBytes(SyncCrypto.keyLength);
    final keyId = SyncIdentity.newUuid();

    final tokens = await api.register(
      username: normalizeUsername(username),
      authKey: base64.encode(keys.authKey),
      kdf: kdf.toJson(),
      wrappedKeys: [
        {
          'keyId': keyId,
          'wrappedBy': 'password',
          'blob': base64.encode(
            SyncCrypto.wrapDataKey(keys.wrapKey, dataKey, keyId),
          ),
        },
        {
          'keyId': keyId,
          'wrappedBy': 'recovery',
          'blob': base64.encode(
            SyncCrypto.wrapDataKey(recoveryKey, dataKey, keyId),
          ),
        },
      ],
      deviceName: deviceName,
      platform: platform,
    );

    await _storeAccount(api.baseUrl, username, dataKey, keyId);
    await _repository.enable(deviceId: tokens.deviceId);
    return SyncCrypto.formatRecoveryKey(recoveryKey);
  }

  Future<void> login({
    required String serverUrl,
    required String username,
    required String password,
  }) async {
    final pending = await authenticate(
      serverUrl: serverUrl,
      username: username,
      password: password,
    );
    await completeLogin(pending);
  }

  Future<PendingLogin> authenticate({
    required String serverUrl,
    required String username,
    required String password,
  }) async {
    final api = _client(SyncApiClient.normalizeBaseUrl(serverUrl));
    await api.health();
    final name = normalizeUsername(username);
    final kdf = KdfParams.fromJson(await api.prelogin(name));
    final keys = await SyncCrypto.derivePasswordKeys(password, kdf);
    await api.login(
      username: name,
      authKey: base64.encode(keys.authKey),
      deviceName: deviceName,
      platform: platform,
    );
    final pending = PendingLogin._(api, name);
    try {
      final wrapped = (await api.getKeys()).firstWhere(
        (key) => key['wrappedBy'] == 'password',
        orElse: () => throw const SyncException('The account has no data key'),
      );
      pending._keyId = wrapped['keyId'] as String;
      pending._dataKey = SyncCrypto.unwrapDataKey(
        keys.wrapKey,
        base64.decode(wrapped['blob'] as String),
        pending._keyId,
      );
    } catch (_) {
      await cancelLogin(pending);
      rethrow;
    }
    return pending;
  }

  // Sync is not enabled yet: replacing the local data with the server copy
  // comes with the download.
  Future<void> completeLogin(PendingLogin pending) => _storeAccount(
    pending._api.baseUrl,
    pending.username,
    pending._dataKey,
    pending._keyId,
  );

  Future<void> cancelLogin(PendingLogin pending) async {
    try {
      await pending._api.logout();
    } on SyncApiException catch (error) {
      dev.log('Logout failed: $error', name: 'sync');
    }
    if (await _repository.isEnabled()) {
      await _secrets.delete(SyncSecretKeys.accessToken);
      await _secrets.delete(SyncSecretKeys.refreshToken);
      return;
    }
    for (final key in SyncSecretKeys.all) {
      await _secrets.delete(key);
    }
  }

  Future<void> _storeAccount(
    String baseUrl,
    String username,
    Uint8List dataKey,
    String keyId,
  ) async {
    await _secrets.write(SyncSecretKeys.serverUrl, baseUrl);
    await _secrets.write(SyncSecretKeys.username, normalizeUsername(username));
    await _secrets.write(SyncSecretKeys.dataKey, base64.encode(dataKey));
    await _secrets.write(SyncSecretKeys.keyId, keyId);
  }

  SyncApiClient _client(String baseUrl) => SyncApiClient(
    baseUrl: baseUrl,
    secrets: _secrets,
    httpClient: _httpClient,
  );

  static String normalizeUsername(String username) => username.trim();
}
