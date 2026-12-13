class ReleaseNotesBuild {
  const ReleaseNotesBuild({required this.version, required this.buildNumber});

  final String version;
  final String buildNumber;

  String get identity => '$version+$buildNumber';
}

class ReleaseNotes {
  const ReleaseNotes({required this.build, required this.changes});

  final ReleaseNotesBuild build;
  final List<String> changes;
}
