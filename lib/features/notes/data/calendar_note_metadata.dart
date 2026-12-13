import 'dart:convert';

import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/commitments/domain/commitment_color.dart';
import 'package:planact/features/notes/domain/calendar_note.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';

/// One codec for live metadata and isolated personal-backup admission.
abstract final class CalendarNoteMetadata {
  static const namespace = 'calendar_note_';
  static const headPrefix = 'calendar_note_head_v1:';
  static const historyPrefix = 'calendar_note_revision_v1:';
  static const dayPrefix = 'calendar_note_day_v1:';
  static const _fields = {
    'version',
    'id',
    'title',
    'description',
    'year',
    'month',
    'day',
    'color',
    'revision',
  };

  static Never _invalid() =>
      throw const ValidationError('Invalid calendar note metadata');

  static String index(CalendarNote note) =>
      '$dayPrefix${dateKey(note.date)}:${note.id.value}';

  static String dateKey(LocalDate date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  static String encode(CalendarNote note) => jsonEncode({
    'version': 1,
    'id': note.id.value,
    'title': note.title,
    'description': note.description,
    'year': note.date.year,
    'month': note.date.month,
    'day': note.date.day,
    'color': note.color.name,
    'revision': note.revision,
    'deleted': note.deleted,
  });

  static CalendarNote decode(String raw) {
    try {
      final value = jsonDecode(raw);
      if (value is! Map<String, dynamic> ||
          !value.keys.toSet().containsAll(_fields) ||
          value.keys.any((key) => !_fields.contains(key) && key != 'deleted') ||
          value['version'] is! int ||
          value['version'] != 1 ||
          value['id'] is! String ||
          value['title'] is! String ||
          value['title'] != (value['title'] as String).trim() ||
          value['description'] is! String ||
          value['description'] != (value['description'] as String).trim() ||
          value['year'] is! int ||
          value['month'] is! int ||
          value['day'] is! int ||
          value['color'] is! String ||
          value['revision'] is! int ||
          (value.containsKey('deleted') && value['deleted'] is! bool)) {
        _invalid();
      }
      return CalendarNote(
        id: StableId.parse(value['id'] as String),
        title: value['title'] as String,
        description: value['description'] as String,
        date: LocalDate(
          value['year'] as int,
          value['month'] as int,
          value['day'] as int,
        ),
        color: CommitmentColor.values.byName(value['color'] as String),
        revision: value['revision'] as int,
        deleted: value['deleted'] as bool? ?? false,
      );
    } catch (_) {
      _invalid();
    }
  }

  /// Legacy snapshots lack only `deleted`; all chains and indexes stay strict.
  static void validate(Map<String, String> metadata) {
    final heads = <String, CalendarNote>{};
    final histories = <String, List<CalendarNote>>{};
    final indexes = <String, String>{};
    for (final entry in metadata.entries) {
      if (!entry.key.startsWith(namespace)) continue;
      if (entry.key.startsWith(dayPrefix)) {
        indexes[entry.key] = entry.value;
        continue;
      }
      final value = decode(entry.value);
      final id = value.id.value;
      if (entry.key == '$headPrefix$id') {
        heads[id] = value;
      } else if (entry.key == '$historyPrefix$id:${value.revision}') {
        histories.putIfAbsent(id, () => []).add(value);
      } else {
        _invalid();
      }
    }
    if (heads.length != histories.length ||
        !heads.keys.toSet().containsAll(histories.keys)) {
      _invalid();
    }
    final expectedIndexes = <String, String>{};
    for (final entry in histories.entries) {
      final chain = entry.value
        ..sort((a, b) => a.revision.compareTo(b.revision));
      CalendarNote? previous;
      for (var i = 0; i < chain.length; i++) {
        final value = chain[i];
        if (value.revision != i + 1 ||
            previous?.deleted == true ||
            (i == 0 && value.deleted)) {
          _invalid();
        }
        if (value.deleted && encode(value) != encode(previous!.tombstone())) {
          _invalid();
        }
        previous = value;
      }
      final head = heads[entry.key]!;
      if (encode(head) != encode(chain.last)) _invalid();
      if (!head.deleted) expectedIndexes[index(head)] = head.id.value;
    }
    if (indexes.length != expectedIndexes.length ||
        expectedIndexes.entries.any((e) => indexes[e.key] != e.value)) {
      _invalid();
    }
  }
}
