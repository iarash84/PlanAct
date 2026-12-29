import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:planact/features/seasonal_launcher/domain/seasonal_icon_policy.dart';

LocalDate jalali(int year, int month, int day) =>
    LocalDate.fromDateTime(JalaliDate(year, month, day).toDateTime());

void main() {
  for (final (occasion, year, start, end) in [
    (
      SeasonalIconOccasion.yalda,
      1405,
      jalali(1405, 9, 28),
      jalali(1405, 9, 30),
    ),
    (
      SeasonalIconOccasion.nowruz,
      1404,
      jalali(1403, 12, 29),
      jalali(1404, 1, 13),
    ),
    (
      SeasonalIconOccasion.nowruz,
      1405,
      jalali(1404, 12, 28),
      jalali(1405, 1, 13),
    ),
    (
      SeasonalIconOccasion.christmas,
      2026,
      LocalDate(2026, 12, 23),
      LocalDate(2026, 12, 25),
    ),
    (
      SeasonalIconOccasion.valentines,
      2028,
      LocalDate(2028, 2, 12),
      LocalDate(2028, 2, 14),
    ),
  ]) {
    test('${occasion.key} $year includes exactly approved civil dates', () {
      final window = occasion.windowForYear(year);
      expect(window.start, start);
      expect(window.end, end);
      for (final date in [start, start.addDays(1), end]) {
        expect(
          SeasonalIconPolicy.select(
            enabled: true,
            today: date,
            windows: [window],
          ),
          occasion.key,
        );
      }
      for (final date in [start.addDays(-1), end.addDays(1)]) {
        expect(
          SeasonalIconPolicy.select(
            enabled: true,
            today: date,
            windows: [window],
          ),
          'default',
        );
      }
      expect(
        SeasonalIconPolicy.select(
          enabled: false,
          today: start,
          windows: [window],
        ),
        'default',
      );
    });
  }

  test('Nowruz Gregorian conversion changes with leap Esfand', () {
    expect(SeasonalIconOccasion.nowruz.windowForYear(1404).toNativeWire(), {
      'key': 'nowruz',
      'start': '2025-03-19',
      'end': '2025-04-02',
    });
    expect(SeasonalIconOccasion.nowruz.windowForYear(1405).toNativeWire(), {
      'key': 'nowruz',
      'start': '2026-03-19',
      'end': '2026-04-02',
    });
  });

  test('priority is explicit list order including synthetic overlaps', () {
    expect(SeasonalIconOccasion.values.map((o) => o.key), [
      'nowruz',
      'yalda',
      'christmas',
      'valentines',
    ]);
    final date = LocalDate(2026, 12, 24);
    final windows = SeasonalIconOccasion.values
        .map(
          (occasion) => SeasonalIconWindow(
            occasion: occasion,
            start: date.addDays(-1),
            end: date.addDays(1),
          ),
        )
        .toList();
    expect(
      SeasonalIconPolicy.select(enabled: true, today: date, windows: windows),
      'nowruz',
    );
    expect(
      SeasonalIconPolicy.select(
        enabled: true,
        today: date,
        windows: windows.reversed,
      ),
      'valentines',
    );
    expect(
      SeasonalIconPolicy.select(enabled: true, today: date, windows: []),
      'default',
    );
  });

  test('finite projection covers both calendars and native wire limits', () {
    final reference = LocalDate(2026, 12, 31);
    final windows = SeasonalIconPolicy.projectWindows(reference);
    expect(windows.length, 28);
    expect(windows.length, lessThanOrEqualTo(64));
    expect(
      windows.map((w) => w.occasion.index).toList(),
      orderedEquals([
        for (var priority = 0; priority < 4; priority++)
          ...List.filled(7, priority),
      ]),
    );
    final keys = <String>{};
    for (final window in windows) {
      final wire = window.toNativeWire();
      expect(wire.keys, ['key', 'start', 'end']);
      expect(wire['start'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(wire['end'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(keys.add('${window.key}:${wire['start']}'), isTrue);
      expect(
        window.end.compareTo(LocalDate(2025, 1, 1)),
        greaterThanOrEqualTo(0),
      );
      expect(
        window.start.compareTo(LocalDate(2031, 12, 31)),
        lessThanOrEqualTo(0),
      );
    }
    expect(
      SeasonalIconPolicy.select(
        enabled: true,
        today: LocalDate(2032, 12, 24),
        windows: windows,
      ),
      'default',
    );
    expect(
      SeasonalIconPolicy.nativeArguments(
        enabled: false,
        referenceDate: reference,
      ),
      {
        'enabled': false,
        'windows': windows.map((w) => w.toNativeWire()).toList(),
      },
    );
    // Crossing a Gregorian year refreshes both ends, rather than adding 365 days.
    final next = SeasonalIconPolicy.projectWindows(LocalDate(2027, 1, 1));
    expect(
      next.any((w) => w.key == 'christmas' && w.end == LocalDate(2032, 12, 25)),
      isTrue,
    );
    expect(
      next.any((w) => w.key == 'christmas' && w.end == LocalDate(2025, 12, 25)),
      isFalse,
    );
    expect(() => windows.clear(), throwsUnsupportedError);
  });

  test('Flutter branding maps every supported key and falls back safely', () {
    expect(SeasonalIconPolicy.flutterAssets.keys, [
      'default',
      'nowruz',
      'yalda',
      'christmas',
      'valentines',
    ]);
    expect(
      SeasonalIconPolicy.flutterAsset('yalda'),
      'assets/icons/Yalda_icon.webp',
    );
    expect(
      SeasonalIconPolicy.flutterAsset('unknown'),
      'assets/icons/app_icon.webp',
    );
  });

  test('reversed synthetic windows are rejected', () {
    expect(
      () => SeasonalIconWindow(
        occasion: SeasonalIconOccasion.yalda,
        start: LocalDate(2026, 12, 25),
        end: LocalDate(2026, 12, 24),
      ),
      throwsArgumentError,
    );
  });
}
