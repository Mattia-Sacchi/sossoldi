import 'package:uuid/uuid.dart';

class SyncIdentity {
  SyncIdentity._();

  static const Uuid _uuid = Uuid();

  static const String namespace = 'cbfeb2ff-820e-4387-8e7c-8fd03ca399b0';

  static String newUuid() => _uuid.v7();

  static const String randomChangeIdSql = 'lower(hex(randomblob(16)))';

  static const String randomUuidSql =
      "lower(hex(randomblob(4))) || '-' || lower(hex(randomblob(2))) || '-4' || "
      "substr(lower(hex(randomblob(2))), 2) || '-' || "
      "substr('89ab', 1 + (random() & 3), 1) || "
      "substr(lower(hex(randomblob(2))), 2) || '-' || lower(hex(randomblob(6)))";

  static String currencyUuid(String code) =>
      _uuid.v5(namespace, 'currency:${code.trim().toUpperCase()}');

  static String occurrenceUuid(String recurringUuid, DateTime date) => _uuid.v5(
    namespace,
    'occurrence:$recurringUuid:${date.toIso8601String()}',
  );
}
