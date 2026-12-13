import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/app_settings.dart';
import 'package:planact/core/database/app_database.dart';
import 'package:planact/features/release_notes/application/release_notes_startup.dart';
import 'package:planact/features/release_notes/domain/release_notes.dart';

void main() {
  test('only an exact installed build with catalog notes is pending', () async {
    final firstBuild = ReleaseNotesBuild(version: '1.2.0', buildNumber: '45');
    final firstRelease = ReleaseNotes(
      build: firstBuild,
      changes: const ['بهبود مسیر اصلی'],
    );
    final nextRelease = ReleaseNotes(
      build: const ReleaseNotesBuild(version: '1.2.0', buildNumber: '46'),
      changes: const ['اصلاح تکمیلی'],
    );
    var installedBuild = firstBuild;
    String? seenBuild;
    final startup = ReleaseNotesStartup(
      loadInstalledBuild: () async => installedBuild,
      readLastSeenBuild: () async => seenBuild,
      writeLastSeenBuild: (identity) async {
        seenBuild = identity;
      },
      catalog: [firstRelease, nextRelease],
    );

    expect(await startup.findPending(), same(firstRelease));
    await startup.markSeen(firstRelease);
    expect(await startup.findPending(), isNull);

    installedBuild = nextRelease.build;
    expect(await startup.findPending(), same(nextRelease));
    installedBuild = const ReleaseNotesBuild(
      version: '1.2.1',
      buildNumber: '47',
    );
    expect(await startup.findPending(), isNull);
  });

  test('an empty release entry is not presented', () async {
    final startup = ReleaseNotesStartup(
      loadInstalledBuild: () async =>
          const ReleaseNotesBuild(version: '1.0.0', buildNumber: '1'),
      readLastSeenBuild: () async => null,
      writeLastSeenBuild: (_) async {},
      catalog: const [
        ReleaseNotes(
          build: ReleaseNotesBuild(version: '1.0.0', buildNumber: '1'),
          changes: [],
        ),
      ],
    );

    expect(await startup.findPending(), isNull);
  });

  test('an empty catalog avoids reading installation metadata', () async {
    var packageInfoReads = 0;
    var seenBuildReads = 0;
    final startup = ReleaseNotesStartup(
      loadInstalledBuild: () async {
        packageInfoReads++;
        throw StateError('Package metadata should not be read');
      },
      readLastSeenBuild: () async {
        seenBuildReads++;
        return null;
      },
      writeLastSeenBuild: (_) async {},
      catalog: const [],
    );

    expect(await startup.findPending(), isNull);
    expect(packageInfoReads, 0);
    expect(seenBuildReads, 0);
  });

  test('seen build metadata survives database reopen', () async {
    final directory = await Directory.systemTemp.createTemp(
      'release-notes-settings-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}\\settings.sqlite');
    final firstDatabase = AppDatabase(NativeDatabase(file));
    await AppSettings(firstDatabase).writeLastSeenReleaseNotesBuild('1.2.0+45');
    await firstDatabase.close();

    final reopenedDatabase = AppDatabase(NativeDatabase(file));
    addTearDown(reopenedDatabase.close);
    expect(
      await AppSettings(reopenedDatabase).readLastSeenReleaseNotesBuild(),
      '1.2.0+45',
    );
  });
}
