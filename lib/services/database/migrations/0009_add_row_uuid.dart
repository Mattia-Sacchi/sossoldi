// ignore_for_file: file_names

import 'package:sqflite/sqflite.dart';

import '../migration_base.dart';
import '../sync_identity.dart';

class AddRowUuid extends Migration {
  AddRowUuid()
    : super(version: 9, description: 'Add a stable uuid to synced tables');

  static const List<String> tables = [
    'currency',
    'bankAccount',
    'categoryTransaction',
    'recurringTransaction',
    'budget',
    'transaction',
  ];

  @override
  Future<void> up(Database db) async {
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
      await _createTriggers(db, table);
    }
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

  static Future<void> _createTriggers(Database db, String table) async {
    final q = '`$table`';

    await db.execute('''
      CREATE TRIGGER `sync_${table}_uuid_fill` AFTER INSERT ON $q
      WHEN NEW.uuid IS NULL
      BEGIN
        UPDATE $q SET uuid = ${SyncIdentity.randomUuidSql} WHERE id = NEW.id;
      END
    ''');
    await db.execute('''
      CREATE TRIGGER `sync_${table}_uuid_immutable` BEFORE UPDATE OF uuid ON $q
      WHEN OLD.uuid IS NOT NULL AND NEW.uuid IS NOT OLD.uuid
      BEGIN
        SELECT RAISE(ABORT, 'uuid is immutable');
      END
    ''');
  }
}
