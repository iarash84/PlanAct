import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';

/// Declaration order is overlap priority and matches native first-match selection.
enum SeasonalIconOccasion {
  nowruz(RecurrenceCalendar.jalali, 1, 1, 13),
  yalda(RecurrenceCalendar.jalali, 9, 30, 30),
  christmas(RecurrenceCalendar.gregorian, 12, 25, 25),
  valentines(RecurrenceCalendar.gregorian, 2, 14, 14);

  const SeasonalIconOccasion(
    this.calendar,
    this.month,
    this.firstDay,
    this.lastDay,
  );

  final RecurrenceCalendar calendar;
  final int month;
  final int firstDay;
  final int lastDay;
  String get key => name;

  SeasonalIconWindow windowForYear(int year) {
    LocalDate date(int day) => calendar == RecurrenceCalendar.jalali
        ? LocalDate.fromDateTime(JalaliDate(year, month, day).toDateTime())
        : LocalDate(year, month, day);
    return SeasonalIconWindow(
      occasion: this,
      start: date(firstDay).addDays(-2),
      end: date(lastDay),
    );
  }
}

class SeasonalIconWindow {
  SeasonalIconWindow({
    required this.occasion,
    required this.start,
    required this.end,
  }) {
    if (end.compareTo(start) < 0) {
      throw ArgumentError('Seasonal window ends before it starts');
    }
  }

  final SeasonalIconOccasion occasion;
  final LocalDate start;
  final LocalDate end;
  String get key => occasion.key;

  bool contains(LocalDate date) =>
      date.compareTo(start) >= 0 && date.compareTo(end) <= 0;

  Map<String, String> toNativeWire() => {
    'key': key,
    'start': _wireDate(start),
    'end': _wireDate(end),
  };

  static String _wireDate(LocalDate date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

/// Civil dates are supplied by the caller; no clock, Flutter or platform state.
abstract final class SeasonalIconPolicy {
  static const Map<String, String> flutterAssets = {
    defaultKey: 'assets/icons/app_icon.webp',
    'nowruz': 'assets/icons/nowruz_icon.webp',
    'yalda': 'assets/icons/Yalda_icon.webp',
    'christmas': 'assets/icons/christmas_icon.webp',
    'valentines': 'assets/icons/valentines_icon.webp',
  };

  static String flutterAsset(String key) =>
      flutterAssets[key] ?? flutterAssets[defaultKey]!;

  static const defaultKey = 'default';

  /// First matching window wins. Disabled or expired projections use default.
  static String select({
    required bool enabled,
    required LocalDate today,
    required Iterable<SeasonalIconWindow> windows,
  }) {
    if (enabled) {
      for (final window in windows) {
        if (window.contains(today)) return window.key;
      }
    }
    return defaultKey;
  }

  /// Covers previous Gregorian year through current + 5, inclusive.
  /// Refresh at startup/resume/day changes; this finite cache eventually expires.
  static List<SeasonalIconWindow> projectWindows(LocalDate referenceDate) {
    final start = LocalDate(referenceDate.year - 1, 1, 1);
    final end = LocalDate(referenceDate.year + 5, 12, 31);
    final jalaliStart = JalaliDate.fromDateTime(
      start.toUtcDateForCalculation(),
    );
    final jalaliEnd = JalaliDate.fromDateTime(end.toUtcDateForCalculation());
    final result = <SeasonalIconWindow>[];
    for (final occasion in SeasonalIconOccasion.values) {
      final firstYear = occasion.calendar == RecurrenceCalendar.jalali
          ? jalaliStart.year
          : start.year;
      // Include a following year's occasion whose two-day lead-in intersects.
      final lastYear = occasion.calendar == RecurrenceCalendar.jalali
          ? jalaliEnd.year + 1
          : end.year + 1;
      for (var year = firstYear; year <= lastYear; year++) {
        final window = occasion.windowForYear(year);
        if (window.end.compareTo(start) >= 0 &&
            window.start.compareTo(end) <= 0) {
          result.add(window);
        }
      }
    }
    return List.unmodifiable(result);
  }

  /// Arguments for planact/seasonal-icons reconcile; invoking it is adapter work.
  static Map<String, Object> nativeArguments({
    required bool enabled,
    required LocalDate referenceDate,
  }) => {
    'enabled': enabled,
    'windows': projectWindows(referenceDate)
        .map((window) => window.toNativeWire())
        .toList(growable: false),
  };
}
