import 'package:planact/features/release_notes/domain/release_notes.dart';

class ReleaseNotesStartup {
  ReleaseNotesStartup({
    required this.loadInstalledBuild,
    required this.readLastSeenBuild,
    required this.writeLastSeenBuild,
    required this.catalog,
  });

  final Future<ReleaseNotesBuild> Function() loadInstalledBuild;
  final Future<String?> Function() readLastSeenBuild;
  final Future<void> Function(String identity) writeLastSeenBuild;
  final List<ReleaseNotes> catalog;

  Future<ReleaseNotes?> findPending() async {
    if (!catalog.any((release) => release.changes.isNotEmpty)) return null;
    final build = await loadInstalledBuild();
    ReleaseNotes? matchingRelease;
    for (final release in catalog) {
      if (release.build.identity == build.identity) {
        matchingRelease = release;
        break;
      }
    }
    if (matchingRelease == null || matchingRelease.changes.isEmpty) return null;
    if (await readLastSeenBuild() == build.identity) return null;
    return matchingRelease;
  }

  Future<void> markSeen(ReleaseNotes release) =>
      writeLastSeenBuild(release.build.identity);
}
