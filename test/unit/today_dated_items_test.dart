import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/commitments/domain/commitment_color.dart';
import 'package:planact/features/notes/domain/calendar_note.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:planact/features/today/application/attention_engine.dart';
import 'package:planact/features/today/application/today_widget.dart';

CalendarNote note(LocalDate date) => CalendarNote(
  id: StableId.generate(),
  title: 'یادداشت',
  description: '',
  date: date,
  color: CommitmentColor.values.first,
  revision: 1,
);
PersonalOccasionOccurrence occasion(LocalDate date) =>
    PersonalOccasionOccurrence(
      occasion: PersonalOccasion(
        id: StableId.generate(),
        title: 'مناسبت',
        type: PersonalOccasionType.birthday,
        month: 1,
        day: 1,
      ),
      date: date,
    );
TodayActionCenter center(
  DateTime now,
  List<CalendarNote> notes,
  List<PersonalOccasionOccurrence> occasions,
) => const AttentionEngine(nextLimit: 50).buildActionCenter(
  now: now,
  commitments: [],
  plans: {},
  expectations: [],
  matches: [],
  inboxSuggestions: [],
  entries: [],
  accounts: [],
  notes: notes,
  occasions: occasions,
);

void main() {
  test('shared exact horizon excludes today from future and includes seven days only', () {
    final now = DateTime(2026, 12, 12, 11, 45, 30);
    expect(
      todayDateSection(DateTime(2026, 12, 12), now),
      TodayDateSection.today,
    );
    expect(
      todayDateSection(DateTime(2026, 12, 12, 23), now),
      TodayDateSection.today,
    );
    expect(
      todayDateSection(now.add(const Duration(days: 7)), now),
      TodayDateSection.upcoming,
    );
    expect(
      todayDateSection(now.add(const Duration(days: 7, microseconds: 1)), now),
      isNull,
    );
    expect(
      todayDateSection(now.subtract(const Duration(days: 1)), now),
      isNull,
    );
  });
  test('both civil kinds share today, day seven, day eight and past boundaries without times', () {
    final now = DateTime(2026, 12, 12, 18);
    final dates = [
      for (final offset in [-1, 0, 1, 7, 8])
        LocalDate(2026, 12, 12).addDays(offset),
    ];
    final result = center(
      now,
      dates.map(note).toList(),
      dates.map(occasion).toList(),
    );
    expect(result.today, hasLength(2));
    expect(result.upcoming, hasLength(4));
    expect(result.attention, isEmpty);
    for (final item in [...result.today, ...result.upcoming]) {
      expect(item.scheduledAt, isNull);
      expect(item.commitment, isNull);
      expect(item.attentionAction, isNull);
    }
    expect(result.upcoming.map((e) => e.civilDate!.day), [13, 13, 19, 19]);
    final nextDay = center(
      DateTime(2026, 12, 13, 18),
      dates.map(note).toList(),
      dates.map(occasion).toList(),
    );
    expect(nextDay.today.map((e) => e.civilDate!.day), [13, 13]);
    expect(nextDay.attention, isEmpty);
    expect(nextDay.upcoming.map((e) => e.civilDate!.day), [19, 19, 20, 20]);
    final snapshot = TodayWidgetSnapshot.project(
      center: result,
      date: now,
      generatedAt: now,
      private: false,
    );
    expect(snapshot.rows, isEmpty);
    expect(snapshot.attentionCount, 0);
  });
  test('civil seven-day boundary at midnight and existing upcoming cap are retained', () {
    final date = LocalDate(2026, 12, 12);
    final result = center(DateTime(2026, 12, 12), [
      note(date.addDays(7)),
      note(date.addDays(8)),
    ], []);
    expect(result.upcoming, hasLength(1));
    final capped = const AttentionEngine().buildActionCenter(
      now: DateTime(2026, 12, 12),
      commitments: [],
      plans: {},
      expectations: [],
      matches: [],
      inboxSuggestions: [],
      entries: [],
      accounts: [],
      notes: [for (var day = 1; day <= 7; day++) note(date.addDays(day))],
    );
    expect(capped.upcoming, hasLength(5));
  });
}
