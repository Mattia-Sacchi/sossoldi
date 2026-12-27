import 'package:sqflite/sqflite.dart';

import '../../model/bank_account.dart';
import '../../model/base_entity.dart';
import '../../model/budget.dart';
import '../../model/category_transaction.dart';
import '../../model/currency.dart';
import '../../model/recurring_transaction.dart';
import '../../model/transaction.dart';
import '../database/sync_schema.dart';

class SyncTableSpec {
  const SyncTableSpec({
    required this.tableName,
    required this.fields,
    this.foreignKeys = const {},
    this.nullableForeignKeys = const {},
  });

  final String tableName;

  final List<String> fields;

  final Map<String, String> foreignKeys;

  final Set<String> nullableForeignKeys;

  Iterable<String> get allColumns => [...fields, ...foreignKeys.keys];
}

class SyncRecordCodec {
  SyncRecordCodec._();

  static const int schemaVersion = 1;

  static final List<SyncTableSpec> specs = [
    SyncTableSpec(
      tableName: currencyTable,
      fields: [
        CurrencyFields.symbol,
        CurrencyFields.code,
        CurrencyFields.name,
        CurrencyFields.mainCurrency,
      ],
    ),
    SyncTableSpec(
      tableName: bankAccountTable,
      fields: [
        BankAccountFields.name,
        BankAccountFields.symbol,
        BankAccountFields.color,
        BankAccountFields.startingValue,
        BankAccountFields.active,
        BankAccountFields.mainAccount,
        BankAccountFields.countNetWorth,
        BankAccountFields.order,
        BankAccountFields.createdAt,
        BankAccountFields.updatedAt,
        BankAccountFields.deletedAt,
      ],
    ),
    SyncTableSpec(
      tableName: categoryTransactionTable,
      fields: [
        CategoryTransactionFields.name,
        CategoryTransactionFields.type,
        CategoryTransactionFields.symbol,
        CategoryTransactionFields.color,
        CategoryTransactionFields.note,
        CategoryTransactionFields.order,
        CategoryTransactionFields.createdAt,
        CategoryTransactionFields.updatedAt,
        CategoryTransactionFields.deletedAt,
      ],
      foreignKeys: {CategoryTransactionFields.parent: categoryTransactionTable},
      nullableForeignKeys: {CategoryTransactionFields.parent},
    ),
    SyncTableSpec(
      tableName: recurringTransactionTable,
      fields: [
        RecurringTransactionFields.fromDate,
        RecurringTransactionFields.toDate,
        RecurringTransactionFields.amount,
        RecurringTransactionFields.type,
        RecurringTransactionFields.note,
        RecurringTransactionFields.recurrency,
        RecurringTransactionFields.lastInsertion,
        RecurringTransactionFields.createdAt,
        RecurringTransactionFields.updatedAt,
      ],
      foreignKeys: {
        RecurringTransactionFields.idCategory: categoryTransactionTable,
        RecurringTransactionFields.idBankAccount: bankAccountTable,
      },
    ),
    SyncTableSpec(
      tableName: budgetTable,
      fields: [
        BudgetFields.name,
        BudgetFields.amountLimit,
        BudgetFields.active,
        BudgetFields.createdAt,
        BudgetFields.updatedAt,
      ],
      foreignKeys: {BudgetFields.idCategory: categoryTransactionTable},
    ),
    SyncTableSpec(
      tableName: transactionTable,
      fields: [
        TransactionFields.date,
        TransactionFields.amount,
        TransactionFields.type,
        TransactionFields.note,
        TransactionFields.recurring,
        TransactionFields.createdAt,
        TransactionFields.updatedAt,
      ],
      foreignKeys: {
        TransactionFields.idCategory: categoryTransactionTable,
        TransactionFields.idBankAccount: bankAccountTable,
        TransactionFields.idBankAccountTransfer: bankAccountTable,
        TransactionFields.idRecurringTransaction: recurringTransactionTable,
      },
      nullableForeignKeys: {
        TransactionFields.idCategory,
        TransactionFields.idBankAccountTransfer,
        TransactionFields.idRecurringTransaction,
      },
    ),
  ];

  static final Map<String, SyncTableSpec> _byTable = {
    for (final spec in specs) spec.tableName: spec,
  };

  static SyncTableSpec spec(String tableName) {
    final spec = _byTable[tableName];
    if (spec == null) throw ArgumentError('Not a synced table: $tableName');
    return spec;
  }

  static int order(String tableName) =>
      specs.indexWhere((tableSpec) => tableSpec.tableName == tableName);

  static Future<Map<String, Object?>?> encode(
    DatabaseExecutor db,
    String tableName,
    String uuid,
  ) async {
    final tableSpec = spec(tableName);
    final rows = await db.query(
      tableName,
      columns: tableSpec.allColumns.toList(),
      where: '${SyncFields.uuid} = ?',
      whereArgs: [uuid],
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    final fields = <String, Object?>{
      for (final column in tableSpec.fields) column: row[column],
    };
    for (final MapEntry(key: column, value: table)
        in tableSpec.foreignKeys.entries) {
      final id = row[column];
      fields[column] = id == null ? null : await _uuidOf(db, table, id);
    }
    return {'version': schemaVersion, 'fields': fields};
  }

  static Future<bool> apply(
    DatabaseExecutor db,
    String tableName,
    String uuid,
    Map<String, Object?> plaintext,
  ) async {
    final tableSpec = spec(tableName);
    if (plaintext['version'] != schemaVersion) {
      throw FormatException(
        'Unsupported record version ${plaintext['version']}',
      );
    }
    final fields = (plaintext['fields'] as Map).cast<String, Object?>();
    final values = <String, Object?>{
      for (final column in tableSpec.fields) column: fields[column],
    };
    for (final MapEntry(key: column, value: table)
        in tableSpec.foreignKeys.entries) {
      final parentUuid = fields[column] as String?;
      final id = parentUuid == null ? null : await idOf(db, table, parentUuid);
      if (id == null && !tableSpec.nullableForeignKeys.contains(column)) {
        return false;
      }
      values[column] = id;
    }

    final existing = await idOf(db, tableName, uuid);
    if (existing == null) {
      await db.insert(tableName, {...values, SyncFields.uuid: uuid});
    } else {
      await db.update(
        tableName,
        values,
        where: '${BaseEntityFields.id} = ?',
        whereArgs: [existing],
      );
    }
    return true;
  }

  static Future<void> resolveLateReferences(
    DatabaseExecutor db,
    String tableName,
    String uuid,
    Map<String, Object?> plaintext,
  ) async {
    final tableSpec = spec(tableName);
    final fields = (plaintext['fields'] as Map).cast<String, Object?>();
    final updates = <String, Object?>{};
    for (final MapEntry(key: column, value: table)
        in tableSpec.foreignKeys.entries) {
      final parentUuid = fields[column] as String?;
      if (parentUuid == null) continue;
      final id = await idOf(db, table, parentUuid);
      if (id != null) updates[column] = id;
    }
    if (updates.isNotEmpty) {
      await db.update(
        tableName,
        updates,
        where: '${SyncFields.uuid} = ?',
        whereArgs: [uuid],
      );
    }
  }

  static Future<int?> idOf(
    DatabaseExecutor db,
    String table,
    String uuid,
  ) async {
    final rows = await db.query(
      table,
      columns: [BaseEntityFields.id],
      where: '${SyncFields.uuid} = ?',
      whereArgs: [uuid],
    );
    return rows.isEmpty ? null : rows.first[BaseEntityFields.id] as int;
  }

  static Future<String?> _uuidOf(
    DatabaseExecutor db,
    String table,
    Object id,
  ) async {
    final rows = await db.query(
      table,
      columns: [SyncFields.uuid],
      where: '${BaseEntityFields.id} = ?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : rows.first[SyncFields.uuid] as String?;
  }
}
