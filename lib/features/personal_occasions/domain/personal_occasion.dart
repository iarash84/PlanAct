import 'dart:math' as math;

import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:shamsi_date/shamsi_date.dart';

enum PersonalOccasionType { birthday, wedding, acquaintance, death, other }

/// An independent Jalali civil-date anchor, never a scheduled commitment.
final class PersonalOccasion {
  PersonalOccasion({
    required this.id,
    required String title,
    required this.type,
    required this.month,
    required this.day,
    this.originalYear,
    this.description = '',
    this.annual = true,
    this.revision = 1,
    this.deleted = false,
  }) : title = title.trim() {
    if (this.title.isEmpty ||
        revision < 1 ||
        month < 1 ||
        month > 12 ||
        day < 1 ||
        day > (month <= 6 ? 31 : 30) ||
        (!annual && originalYear == null)) {
      throw const ValidationError('Invalid personal occasion');
    }
    if (originalYear != null) {
      try {
        final date = Jalali(originalYear!, month, day);
        if (date.year != originalYear ||
            date.month != month ||
            date.day != day) {
          throw const ValidationError('Invalid original Jalali date');
        }
      } catch (_) {
        throw const ValidationError('Invalid original Jalali date');
      }
    }
  }

  final StableId id;
  final String title;
  final String description;
  final PersonalOccasionType type;
  final int month;
  final int day;
  final int? originalYear;
  final bool annual;
  final int revision;
  final bool deleted;

  PersonalOccasion tombstone() => PersonalOccasion(
    id: id,
    title: title,
    description: description,
    type: type,
    month: month,
    day: day,
    originalYear: originalYear,
    annual: annual,
    revision: revision + 1,
    deleted: true,
  );
}

final class PersonalOccasionOccurrence {
  const PersonalOccasionOccurrence({
    required this.occasion,
    required this.date,
  });
  final PersonalOccasion occasion;
  final LocalDate date;
}

final class StalePersonalOccasion implements Exception {
  const StalePersonalOccasion();
}

/// Half-open civil-date projection; no materialization or side effects.
List<PersonalOccasionOccurrence> projectPersonalOccasions(
  Iterable<PersonalOccasion> occasions,
  LocalDate start,
  LocalDate endExclusive,
) {
  if (endExclusive.compareTo(start) < 0) {
    throw const ValidationError('Invalid occasion range');
  }
  if (start == endExclusive) return [];
  Jalali jalali(LocalDate date) {
    final g = Gregorian(date.year, date.month, date.day);
    return g.toJalali();
  }

  final firstYear = jalali(start).year;
  final lastYear = jalali(endExclusive.addDays(-1)).year;
  final result = <PersonalOccasionOccurrence>[];
  for (final occasion in occasions) {
    if (occasion.deleted) continue;
    for (var year = firstYear; year <= lastYear; year++) {
      if (occasion.originalYear != null && year < occasion.originalYear!) {
        continue;
      }
      if (!occasion.annual && year != occasion.originalYear) continue;
      final length = Jalali(year, occasion.month, 1).monthLength;
      final g = Jalali(
        year,
        occasion.month,
        math.min(occasion.day, length),
      ).toGregorian();
      final date = LocalDate(g.year, g.month, g.day);
      if (date.compareTo(start) >= 0 && date.compareTo(endExclusive) < 0) {
        result.add(PersonalOccasionOccurrence(occasion: occasion, date: date));
      }
    }
  }
  result.sort((a, b) {
    final date = a.date.compareTo(b.date);
    return date != 0
        ? date
        : a.occasion.id.value.compareTo(b.occasion.id.value);
  });
  return result;
}
