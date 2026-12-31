import 'dart:io';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/database/sossoldi_database.dart';
import '../services/sync/sync_secret_store.dart';
import '../services/sync/sync_service.dart';

part 'sync_provider.g.dart';

@Riverpod(keepAlive: true)
SyncService syncService(Ref ref) => SyncService(
  database: ref.watch(databaseProvider),
  secrets: SecureSyncSecretStore(),
  deviceName: _deviceName(),
  platform: Platform.operatingSystem,
);

String _deviceName() {
  try {
    return '${Platform.operatingSystem} · ${Platform.localHostname}';
  } catch (_) {
    return Platform.operatingSystem;
  }
}
