// ignore_for_file: file_names

import 'package:sqflite/sqflite.dart';

import '../../../model/base_entity.dart';
import '../../../model/currency.dart';
import '../migration_base.dart';
import '../sync_identity.dart';
import '../sync_schema.dart';

class AddSyncIdentity extends Migration {
  AddSyncIdentity()
    : super(
        version: 9,
        description: 'Add uuid to synced tables and the sync change log',
      );

  static final String _shouldLogChangeSql =
      '(SELECT ${SyncFields.syncEnabled} = 1 '
      'AND ${SyncFields.applyingRemoteChanges} = 0 '
      'FROM $syncStateTable WHERE ${BaseEntityFields.id} = 1)';

  static const String _nowSql = "strftime('%Y-%m-%dT%H:%M:%fZ', 'now')";

  @override
  Future<void> up(Database db) async {
    await _createSyncTables(db);

    for (final table in syncedTables) {
      await db.execute(
        'ALTER TABLE `$table` ADD COLUMN ${SyncFields.uuid} TEXT',
      );
    }

    await _backfillCurrencies(db);
    for (final table in syncedTables.where((t) => t != currencyTable)) {
      await _backfill(db, table);
    }

    for (final table in syncedTables) {
      await db.execute(
        'CREATE UNIQUE INDEX `ux_${table}_uuid` ON `$table` (${SyncFields.uuid})',
      );
      await _createUuidTriggers(db, table);
      await _createCaptureTriggers(db, table);
    }
  }

  static Future<void> _createSyncTables(Database db) async {
    final id = BaseEntityFields.id;
    await db.execute('''
      CREATE TABLE $syncStateTable (
        $id INTEGER PRIMARY KEY CHECK ($id = 1),
        ${SyncFields.syncEnabled} INTEGER NOT NULL DEFAULT 0 CHECK (${SyncFields.syncEnabled} IN (0, 1)),
        ${SyncFields.applyingRemoteChanges} INTEGER NOT NULL DEFAULT 0 CHECK (${SyncFields.applyingRemoteChanges} IN (0, 1)),
        ${SyncFields.deviceId} TEXT,
        ${SyncFields.lastServerSequence} INTEGER NOT NULL DEFAULT 0,
        ${SyncFields.lastSyncAt} TEXT
      )
    ''');
    await db.execute('INSERT INTO $syncStateTable ($id) VALUES (1)');
    await db.execute('''
      CREATE TABLE $syncOutboxTable (
        ${SyncFields.tableName} TEXT NOT NULL,
        ${SyncFields.uuid} TEXT NOT NULL,
        ${SyncFields.operation} TEXT NOT NULL CHECK (${SyncFields.operation} IN ('${SyncOperation.save}', '${SyncOperation.delete}')),
        ${SyncFields.changeId} TEXT NOT NULL,
        ${SyncFields.changedAt} TEXT NOT NULL,
        PRIMARY KEY (${SyncFields.tableName}, ${SyncFields.uuid})
      )
    ''');
    await db.execute('''
      CREATE TABLE $syncMetaTable (
        ${SyncFields.tableName} TEXT NOT NULL,
        ${SyncFields.uuid} TEXT NOT NULL,
        ${SyncFields.serverVersion} INTEGER NOT NULL,
        PRIMARY KEY (${SyncFields.tableName}, ${SyncFields.uuid})
      )
    ''');
  }

  static Future<void> _backfill(Database db, String table) async {
    final rows = await db.query(table, columns: [BaseEntityFields.id]);
    final batch = db.batch();
    for (final row in rows) {
      batch.update(
        table,
        {SyncFields.uuid: SyncIdentity.newUuid()},
        where: '${BaseEntityFields.id} = ?',
        whereArgs: [row[BaseEntityFields.id]],
      );
    }
    await batch.commit(noResult: true);
  }

  static Future<void> _backfillCurrencies(Database db) async {
    final rows = await db.query(
      currencyTable,
      columns: [BaseEntityFields.id, CurrencyFields.code],
      orderBy: BaseEntityFields.id,
    );
    final used = <String>{};
    final batch = db.batch();
    for (final row in rows) {
      var uuid = SyncIdentity.currencyUuid(row[CurrencyFields.code] as String);
      if (!used.add(uuid)) uuid = SyncIdentity.newUuid();
      batch.update(
        currencyTable,
        {SyncFields.uuid: uuid},
        where: '${BaseEntityFields.id} = ?',
        whereArgs: [row[BaseEntityFields.id]],
      );
    }
    await batch.commit(noResult: true);
  }

  static Future<void> _createUuidTriggers(Database db, String table) async {
    final quotedTable = '`$table`';
    final uuid = SyncFields.uuid;
    final id = BaseEntityFields.id;

    await db.execute('''
      CREATE TRIGGER `sync_${table}_uuid_fill` AFTER INSERT ON $quotedTable
      WHEN NEW.$uuid IS NULL
      BEGIN
        UPDATE $quotedTable SET $uuid = ${SyncIdentity.randomUuidSql} WHERE $id = NEW.$id;
      END
    ''');
    await db.execute('''
      CREATE TRIGGER `sync_${table}_uuid_immutable` BEFORE UPDATE OF $uuid ON $quotedTable
      WHEN OLD.$uuid IS NOT NULL AND NEW.$uuid IS NOT OLD.$uuid
      BEGIN
        SELECT RAISE(ABORT, 'uuid is immutable');
      END
    ''');
  }

  static Future<void> _createCaptureTriggers(Database db, String table) async {
    final quotedTable = '`$table`';
    final uuid = SyncFields.uuid;

    await db.execute('''
      CREATE TRIGGER `sync_${table}_ai` AFTER INSERT ON $quotedTable
      WHEN NEW.$uuid IS NOT NULL AND $_shouldLogChangeSql
      BEGIN
        ${_enqueue(table, 'NEW', SyncOperation.save)}
      END
    ''');
    await db.execute('''
      CREATE TRIGGER `sync_${table}_au` AFTER UPDATE ON $quotedTable
      WHEN NEW.$uuid IS NOT NULL AND $_shouldLogChangeSql
      BEGIN
        ${_enqueue(table, 'NEW', SyncOperation.save)}
      END
    ''');
    await db.execute('''
      CREATE TRIGGER `sync_${table}_ad` AFTER DELETE ON $quotedTable
      WHEN OLD.$uuid IS NOT NULL AND $_shouldLogChangeSql
      BEGIN
        ${_enqueue(table, 'OLD', SyncOperation.delete)}
      END
    ''');
  }

  static String _enqueue(String table, String row, String operation) =>
      '''
        INSERT OR REPLACE INTO $syncOutboxTable (${SyncFields.tableName}, ${SyncFields.uuid}, ${SyncFields.operation}, ${SyncFields.changeId}, ${SyncFields.changedAt})
        VALUES ('$table', $row.${SyncFields.uuid}, '$operation', ${SyncIdentity.randomChangeIdSql}, $_nowSql);''';
}
