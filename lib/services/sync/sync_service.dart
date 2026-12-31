import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../database/repositories/sync_repository.dart';
import '../database/sossoldi_database.dart';
import '../database/sync_identity.dart';
import 'sync_api_client.dart';
import 'sync_crypto.dart';
import 'sync_secret_store.dart';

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
