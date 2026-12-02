import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/commitments/domain/counted_commitment_progress.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';

class CycleOutcomeProgress {
  const CycleOutcomeProgress({required this.startDate, required this.progress});
  final LocalDate startDate;
  final CountedCommitmentProgress progress;
}

/// Read-only, cycle-scoped outcomes; never reads financial settlements.
abstract interface class CycleOutcomeProgressReader {
  Future<Map<StableId, CycleOutcomeProgress>> readOutcomeProgress(
    Set<StableId> cycleIds,
  );
}
