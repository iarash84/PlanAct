import 'package:planact/features/scheduling/domain/schedule_definition.dart';

/// Decodes the persisted date, floating-local-time and fixed-instant formats.
abstract final class ScheduledValueCodec {
  static Object parse(String value) {
    if (value.startsWith('date:')) {
      final parts = value.substring(5).split('-').map(int.parse).toList();
      if (parts.length != 3) {
        throw const FormatException('Invalid scheduled local date');
      }
      return LocalDate(parts[0], parts[1], parts[2]);
    }
    if (value.startsWith('instant:')) {
      return DateTime.parse(value.substring(8)).toUtc();
    }
    if (value.startsWith('local:')) {
      final parts = value.substring(6).split('T');
      if (parts.length != 2) {
        throw const FormatException('Invalid scheduled local time');
      }
      final date = parts[0].split('-').map(int.parse).toList();
      final time = parts[1].split(':');
      if (date.length != 3 || time.length != 3) {
        throw const FormatException('Invalid scheduled local time');
      }
      final seconds = time[2].split('.');
      if (seconds.length != 2) {
        throw const FormatException('Invalid scheduled local time');
      }
      return DateTime(
        date[0],
        date[1],
        date[2],
        int.parse(time[0]),
        int.parse(time[1]),
        int.parse(seconds[0]),
        int.parse(seconds[1]),
      );
    }
    throw const FormatException('Unknown schedule date semantics');
  }

  static DateTime? parseDateTime(String value) {
    final parsed = parse(value);
    return parsed is DateTime ? parsed : null;
  }
}
