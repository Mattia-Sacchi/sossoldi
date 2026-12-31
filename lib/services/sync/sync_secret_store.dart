import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class SyncSecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SyncSecretKeys {
  static const String serverUrl = 'sync_server_url';
  static const String username = 'sync_username';
  static const String userId = 'sync_user_id';
  static const String accessToken = 'sync_access_token';
  static const String refreshToken = 'sync_refresh_token';
  static const String dataKey = 'sync_data_key';
  static const String keyId = 'sync_key_id';

  static const List<String> all = [
    serverUrl,
    username,
    userId,
    accessToken,
    refreshToken,
    dataKey,
    keyId,
  ];
}

class SecureSyncSecretStore implements SyncSecretStore {
  SecureSyncSecretStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class MemorySyncSecretStore implements SyncSecretStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}
