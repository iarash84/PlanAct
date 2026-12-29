import 'package:drift/drift.dart';

/// Test-only SQLite read instrumentation.
///
/// This counts statements observed by Drift, including statements executed by
/// transaction executors. It deliberately does not measure host latency or
/// claim a reference-device performance budget.
final class QueryCountProbe extends QueryInterceptor {
  int selectCount = 0;
  final List<String> selectStatements = <String>[];

  void reset() {
    selectCount = 0;
    selectStatements.clear();
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    selectCount++;
    selectStatements.add(statement);
    return executor.runSelect(statement, args);
  }
}
