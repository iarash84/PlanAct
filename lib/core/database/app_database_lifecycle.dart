import 'package:drift/drift.dart';
import 'package:planact/core/database/database_admission.dart';
import 'package:planact/core/application/command_gate.dart';
import 'package:planact/core/database/app_database.dart';

/// Owns the single production database instance for the application scope.
/// Repositories receive references but never own or close this resource.
final class AppDatabaseLifecycle {
  AppDatabaseLifecycle(this.database, {this.admission}) {
    CommandGate.bind(database, commands);
  }

  final AppDatabase database;
  final DatabaseLease? admission;
  final CommandGate commands = CommandGate();
  bool _closed = false;
  Future<void>? _closing;

  bool get isClosed => _closed;

  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    await commands.retire();
    await database.close();
    // A failed executor close must retain native admission, never advertise
    // quiescence while an old connection may still be alive.
    await admission?.release();
    _closed = true;
  }

  static AppDatabaseLifecycle open(QueryExecutor executor) =>
      AppDatabaseLifecycle(AppDatabase(executor));

  static Future<AppDatabaseLifecycle> openAdmitted(
    String path,
    QueryExecutor Function() executor, {
    DatabaseAdmission? boundary,
    Future<void> Function()? beforeOpen,
  }) async {
    final lease = await (boundary ?? DatabaseAdmission.production)?.acquire(
      path,
    );
    AppDatabase? database;
    try {
      await beforeOpen?.call();
      database = AppDatabase(executor());
      await database.customSelect('SELECT 1').get();
      return AppDatabaseLifecycle(database, admission: lease);
    } catch (_) {
      await database?.close();
      await lease?.release();
      rethrow;
    }
  }
}
