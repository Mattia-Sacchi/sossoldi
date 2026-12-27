import '../../model/bank_account.dart';
import '../../model/budget.dart';
import '../../model/category_transaction.dart';
import '../../model/currency.dart';
import '../../model/recurring_transaction.dart';
import '../../model/transaction.dart';

const String syncStateTable = 'sync_state';
const String syncOutboxTable = 'sync_outbox';
const String syncMetaTable = 'sync_meta';

const List<String> syncBookkeepingTables = [
  syncStateTable,
  syncOutboxTable,
  syncMetaTable,
];

bool isSyncBookkeepingTable(String table) => table.startsWith('sync_');

final List<String> syncedTables = [
  currencyTable,
  bankAccountTable,
  categoryTransactionTable,
  recurringTransactionTable,
  budgetTable,
  transactionTable,
];

class SyncFields {
  static const String uuid = 'uuid';

  static const String syncEnabled = 'syncEnabled';
  static const String applyingRemoteChanges = 'applyingRemoteChanges';
  static const String deviceId = 'deviceId';
  static const String lastServerSequence = 'lastServerSequence';
  static const String lastSyncAt = 'lastSyncAt';

  static const String tableName = 'tableName';
  static const String operation = 'operation';
  static const String changeId = 'changeId';
  static const String changedAt = 'changedAt';

  static const String serverVersion = 'serverVersion';
}

class SyncOperation {
  static const String save = 'save';
  static const String delete = 'delete';
}
