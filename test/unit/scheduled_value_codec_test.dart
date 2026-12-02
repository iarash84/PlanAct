import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:planact/features/scheduling/domain/scheduled_value_codec.dart';

void main() {
  group('ScheduledValueCodec', () {
    test('keeps all-day values as dates, not instants', () {
      final value = ScheduledValueCodec.parse('date:2026-03-08');

      expect(value, LocalDate(2026, 3, 8));
      expect(ScheduledValueCodec.parseDateTime('date:2026-03-08'), isNull);
    });

    test('keeps floating local values as local wall-clock DateTimes', () {
      final value = ScheduledValueCodec.parse('local:2026-03-08T9:5:7.123');

      expect(value, isA<DateTime>());
      final dateTime = value as DateTime;
      expect(dateTime.isUtc, isFalse);
      expect(dateTime, DateTime(2026, 3, 8, 9, 5, 7, 123));
    });

    test('normalizes fixed instants to UTC', () {
      final value = ScheduledValueCodec.parse(
        'instant:2026-03-08T09:05:07.123+03:30',
      );

      expect(value, DateTime.utc(2026, 3, 8, 5, 35, 7, 123));
      expect((value as DateTime).isUtc, isTrue);
    });

    test('rejects unknown semantics rather than treating them as instants', () {
      expect(
        () => ScheduledValueCodec.parse('unmarked:2026-03-08T09:05:07.123Z'),
        throwsFormatException,
      );
    });
  });
}
