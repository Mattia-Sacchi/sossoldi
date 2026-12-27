import 'package:sqflite/sqflite.dart';

import '../../../model/base_entity.dart';
import '../sossoldi_database.dart';
import '../sync_identity.dart';
import '../sync_schema.dart';

class SyncRepository {
  SyncRepository({required SossoldiDatabase database}) : _sossoldiDB = database;

  final SossoldiDatabase _sossoldiDB;

  Future<bool> isEnabled() async {
    final db = await _sossoldiDB.database;
    final rows = await db.query(
      syncStateTable,
      columns: [SyncFields.syncEnabled],
      where: '${BaseEntityFields.id} = 1',
    );
    return rows.isNotEmpty && rows.first[SyncFields.syncEnabled] == 1;
  }

  Future<void> enable({required String deviceId}) async {
    final db = await _sossoldiDB.database;
    await db.transaction((txn) async {
      await txn.update(syncStateTable, {
        SyncFields.syncEnabled: 1,
        SyncFields.applyingRemoteChanges: 0,
        SyncFields.deviceId: deviceId,
      }, where: '${BaseEntityFields.id} = 1');
      for (final table in syncedTables) {
        await txn.execute('''
          INSERT OR REPLACE INTO $syncOutboxTable
            (${SyncFields.tableName}, ${SyncFields.uuid}, ${SyncFields.operation},
             ${SyncFields.changeId}, ${SyncFields.changedAt})
          SELECT '$table', ${SyncFields.uuid}, '${SyncOperation.save}',
                 ${SyncIdentity.randomChangeIdSql},
                 strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
          FROM `$table`
          WHERE ${SyncFields.uuid} IS NOT NULL
        ''');
      }
    });
  }

  Future<void> disable() async {
    final db = await _sossoldiDB.database;
    await db.transaction((txn) async {
      await txn.update(syncStateTable, {
        SyncFields.syncEnabled: 0,
        SyncFields.applyingRemoteChanges: 0,
        SyncFields.deviceId: null,
        SyncFields.lastServerSequence: 0,
        SyncFields.lastSyncAt: null,
      }, where: '${BaseEntityFields.id} = 1');
      await txn.delete(syncOutboxTable);
      await txn.delete(syncMetaTable);
    });
  }

  Future<List<Map<String, Object?>>> pendingChanges({int? limit}) async {
    final db = await _sossoldiDB.database;
    return db.query(
      syncOutboxTable,
      orderBy: '${SyncFields.changedAt} ASC',
      limit: limit,
    );
  }

  Future<T> applyRemote<T>(Future<T> Function(Transaction txn) apply) async {
    final db = await _sossoldiDB.database;
    return db.transaction((txn) async {
      await txn.update(syncStateTable, {
        SyncFields.applyingRemoteChanges: 1,
      }, where: '${BaseEntityFields.id} = 1');
      final result = await apply(txn);
      await txn.update(syncStateTable, {
        SyncFields.applyingRemoteChanges: 0,
      }, where: '${BaseEntityFields.id} = 1');
      return result;
    });
  }
}
