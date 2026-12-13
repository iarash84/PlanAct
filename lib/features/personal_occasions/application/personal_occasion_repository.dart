import 'package:planact/core/application/command_gate.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';

abstract interface class PersonalOccasionRepository {
  /// Current heads; tombstones are opt-in for retained-history inspection.
  Future<List<PersonalOccasion>> list({bool includeDeleted = false});
  Future<List<PersonalOccasionOccurrence>> loadRange(
    LocalDate start,
    LocalDate endExclusive,
  );
  Future<void> save(PersonalOccasion occasion, {required int expectedRevision});
}

final class SavePersonalOccasion {
  const SavePersonalOccasion(this.repository);
  final PersonalOccasionRepository repository;

  Future<PersonalOccasion> call({
    required StableId id,
    required String title,
    required PersonalOccasionType type,
    required int month,
    required int day,
    required int expectedRevision,
    int? originalYear,
    String description = '',
    bool annual = true,
  }) => CommandGate.runFor(repository, () async {
    final occasion = PersonalOccasion(
      id: id,
      title: title,
      type: type,
      month: month,
      day: day,
      originalYear: originalYear,
      description: description,
      annual: annual,
      revision: expectedRevision + 1,
    );
    await repository.save(occasion, expectedRevision: expectedRevision);
    return occasion;
  });
}

final class DeletePersonalOccasion {
  const DeletePersonalOccasion(this.repository);
  final PersonalOccasionRepository repository;

  Future<PersonalOccasion> call(PersonalOccasion expected) =>
      CommandGate.runFor(repository, () async {
        final deleted = expected.tombstone();
        await repository.save(deleted, expectedRevision: expected.revision);
        return deleted;
      });
}
