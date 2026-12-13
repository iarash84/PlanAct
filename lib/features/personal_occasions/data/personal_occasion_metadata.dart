import 'dart:convert';

import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';

/// Shared strict codec for production reads/writes and isolated backup admission.
abstract final class PersonalOccasionMetadata {
  static const namespace = 'personal_occasion_';
  static const headPrefix = 'personal_occasion_head_v1:';
  static const historyPrefix = 'personal_occasion_revision_v1:';
  static const _fields = {
    'version',
    'id',
    'title',
    'description',
    'type',
    'month',
    'day',
    'originalYear',
    'annual',
    'revision',
    'deleted',
  };

  static Never _invalid() =>
      throw const ValidationError('Invalid personal occasion metadata');

  static String encode(PersonalOccasion value) => jsonEncode({
    'version': 1,
    'id': value.id.value,
    'title': value.title,
    'description': value.description,
    'type': value.type.name,
    'month': value.month,
    'day': value.day,
    'originalYear': value.originalYear,
    'annual': value.annual,
    'revision': value.revision,
    'deleted': value.deleted,
  });

  static PersonalOccasion decode(String raw) {
    try {
      final value = jsonDecode(raw);
      if (value is! Map<String, dynamic> ||
          value.length != _fields.length ||
          !value.keys.toSet().containsAll(_fields) ||
          value['version'] is! int ||
          value['version'] != 1 ||
          value['id'] is! String ||
          value['title'] is! String ||
          value['title'] != (value['title'] as String).trim() ||
          value['description'] is! String ||
          value['type'] is! String ||
          value['month'] is! int ||
          value['day'] is! int ||
          (value['originalYear'] != null && value['originalYear'] is! int) ||
          value['annual'] is! bool ||
          value['revision'] is! int ||
          value['deleted'] is! bool) {
        _invalid();
      }
      return PersonalOccasion(
        id: StableId.parse(value['id'] as String),
        title: value['title'] as String,
        description: value['description'] as String,
        type: PersonalOccasionType.values.byName(value['type'] as String),
        month: value['month'] as int,
        day: value['day'] as int,
        originalYear: value['originalYear'] as int?,
        annual: value['annual'] as bool,
        revision: value['revision'] as int,
        deleted: value['deleted'] as bool,
      );
    } catch (_) {
      _invalid();
    }
  }

  /// Heads and history are one coherent append-only chain per stable ID.
  /// Missing metadata represents an empty collection, not synthesized occasions.
  static void validate(Map<String, String> metadata) {
    final heads = <String, PersonalOccasion>{};
    final histories = <String, List<PersonalOccasion>>{};
    for (final entry in metadata.entries) {
      if (!entry.key.startsWith(namespace)) continue;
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
    for (final entry in histories.entries) {
      final chain = entry.value
        ..sort((a, b) => a.revision.compareTo(b.revision));
      PersonalOccasion? previous;
      for (var index = 0; index < chain.length; index++) {
        final value = chain[index];
        if (value.revision != index + 1 ||
            previous?.deleted == true ||
            (index == 0 && value.deleted)) {
          _invalid();
        }
        if (value.deleted && encode(value) != encode(previous!.tombstone())) {
          _invalid();
        }
        previous = value;
      }
      if (encode(heads[entry.key]!) != encode(chain.last)) _invalid();
    }
  }
}
