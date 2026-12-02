import 'package:planact/features/reports/domain/personal_reports.dart';

/// Separate capability: legacy readers keep their existing range and read scope.
abstract interface class TemporalReportsReader {
  Future<ReportSnapshot> readTemporal(
    ReportFilter filter, {
    required DateTime now,
  });
}

/// Production adapters must return a coherent snapshot, never generate on reads.
abstract interface class ReportsReader {
  Future<ReportSnapshot> read(
    ReportFilter filter, {
    required DateTime now,
    bool includePreviews = false,
  });
}
