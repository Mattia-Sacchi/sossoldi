// ignore_for_file: file_names

import 'package:sqflite/sqflite.dart';

import '../migration_base.dart';
import '../sync_identity.dart';

class AddSyncIdentity extends Migration {
  AddSyncIdentity()
    : super(
        version: 9,
        description: 'Add uuid to synced tables and the sync change log',
      );

  static const List<String> tables = [
    'currency',
    'bankAccount',
    'categoryTransaction',
    'recurringTransaction',
    'budget',
    'transaction',
  ];

  static const String _shouldLogChangeSql =
      '(SELECT syncEnabled = 1 AND applyingRemoteChanges = 0 '
      'FROM sync_state WHERE id = 1)';

  static const String _nowSql = "strftime('%Y-%m-%dT%H:%M:%fZ', 'now')";

  @override
  Future<void> up(Database db) async {
    await _createSyncTables(db);

    for (final table in tables) {
      await db.execute('ALTER TABLE `$table` ADD COLUMN uuid TEXT');
    }

    await _backfillCurrencies(db);
    for (final table in tables.where((t) => t != 'currency')) {
      await _backfill(db, table);
    }

    for (final table in tables) {
      await db.execute(
        'CREATE UNIQUE INDEX `ux_${table}_uuid` ON `$table` (uuid)',
      );
      await _createUuidTriggers(db, table);
      await _createCaptureTriggers(db, table);
    }
  }

  static Future<void> _createSyncTables(Database db) async {
    await db.execute('''
      CREATE TABLE sync_state (
        id                    INTEGER PRIMARY KEY CHECK (id = 1),
        syncEnabled           INTEGER NOT NULL DEFAULT 0 CHECK (syncEnabled IN (0, 1)),
        applyingRemoteChanges INTEGER NOT NULL DEFAULT 0 CHECK (applyingRemoteChanges IN (0, 1)),
        deviceId              TEXT,
        lastServerSequence    INTEGER NOT NULL DEFAULT 0,
        lastSyncAt            TEXT
      )
    ''');
    await db.execute('INSERT INTO sync_state (id) VALUES (1)');
    await db.execute('''
      CREATE TABLE sync_outbox (
        tableName TEXT NOT NULL,
        uuid      TEXT NOT NULL,
        operation TEXT NOT NULL CHECK (operation IN ('save', 'delete')),
        changeId  TEXT NOT NULL,
        changedAt TEXT NOT NULL,
        PRIMARY KEY (tableName, uuid)
      )
    ''');
    await db.execute('''
      CREATE TABLE sync_meta (
        tableName     TEXT NOT NULL,
        uuid          TEXT NOT NULL,
        serverVersion INTEGER NOT NULL,
        PRIMARY KEY (tableName, uuid)
      )
    ''');
  }

  static Future<void> _backfill(Database db, String table) async {
    final rows = await db.query(table, columns: ['id']);
    final batch = db.batch();
    for (final row in rows) {
      batch.update(
        table,
        {'uuid': SyncIdentity.newUuid()},
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
    await batch.commit(noResult: true);
  }

  static Future<void> _backfillCurrencies(Database db) async {
    final rows = await db.query(
      'currency',
      columns: ['id', 'code'],
      orderBy: 'id',
    );
    final used = <String>{};
    final batch = db.batch();
    for (final row in rows) {
      var uuid = SyncIdentity.currencyUuid(row['code'] as String);
      if (!used.add(uuid)) uuid = SyncIdentity.newUuid();
      batch.update(
        'currency',
        {'uuid': uuid},
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
    await batch.commit(noResult: true);
  }

  static Future<void> _createUuidTriggers(Database db, String table) async {
    final quotedTable = '`$table`';

    await db.execute('''
      CREATE TRIGGER `sync_${table}_uuid_fill` AFTER INSERT ON $quotedTable
      WHEN NEW.uuid IS NULL
      BEGIN
        UPDATE $quotedTable SET uuid = ${SyncIdentity.randomUuidSql} WHERE id = NEW.id;
      END
    ''');
    await db.execute('''
      CREATE TRIGGER `sync_${table}_uuid_immutable` BEFORE UPDATE OF uuid ON $quotedTable
      WHEN OLD.uuid IS NOT NULL AND NEW.uuid IS NOT OLD.uuid
      BEGIN
        SELECT RAISE(ABORT, 'uuid is immutable');
      END
    ''');
  }

  static Future<void> _createCaptureTriggers(Database db, String table) async {
    final quotedTable = '`$table`';

    await db.execute('''
      CREATE TRIGGER `sync_${table}_ai` AFTER INSERT ON $quotedTable
      WHEN NEW.uuid IS NOT NULL AND $_shouldLogChangeSql
      BEGIN
        ${_enqueue(table, 'NEW', 'save')}
      END
    ''');
    await db.execute('''
      CREATE TRIGGER `sync_${table}_au` AFTER UPDATE ON $quotedTable
      WHEN NEW.uuid IS NOT NULL AND $_shouldLogChangeSql
      BEGIN
        ${_enqueue(table, 'NEW', 'save')}
      END
    ''');
    await db.execute('''
      CREATE TRIGGER `sync_${table}_ad` AFTER DELETE ON $quotedTable
      WHEN OLD.uuid IS NOT NULL AND $_shouldLogChangeSql
      BEGIN
        ${_enqueue(table, 'OLD', 'delete')}
      END
    ''');
  }

  static String _enqueue(String table, String row, String operation) => '''
        INSERT OR REPLACE INTO sync_outbox (tableName, uuid, operation, changeId, changedAt)
        VALUES ('$table', $row.uuid, '$operation', ${SyncIdentity.randomChangeIdSql}, $_nowSql);''';
}
