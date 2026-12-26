import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/release_notes/application/release_notes_startup.dart';
import 'package:planact/features/release_notes/data/release_notes_catalog.dart';
import 'package:planact/features/release_notes/domain/release_notes.dart';

void main() {
  final version = RegExp(
    r'^version: (\d+\.\d+\.\d+)\+(\d+)$',
    multiLine: true,
  ).firstMatch(File('pubspec.yaml').readAsStringSync())!;
  final expectedBuild = ReleaseNotesBuild(
    version: version.group(1)!,
    buildNumber:
        Platform.environment['RELEASE_BUILD_NUMBER'] ?? version.group(2)!,
  );

  ReleaseNotesStartup startupFor(ReleaseNotesBuild build) =>
      ReleaseNotesStartup(
        loadInstalledBuild: () async => build,
        readLastSeenBuild: () async => null,
        writeLastSeenBuild: (_) async {},
        catalog: releaseNotesCatalog,
      );

  test(
    'authored catalog matches the exact configured release identity',
    () async {
      final pending = await startupFor(expectedBuild).findPending();
      expect(pending, isNotNull);
      expect(pending!.build.identity, expectedBuild.identity);
      expect(pending.changes, hasLength(6));
      expect(
        pending.changes.every((change) => change.trim().isNotEmpty),
        isTrue,
      );
      expect(pending.changes.join(' '), contains('هفت تصویر آفلاین'));
      expect(pending.changes.join(' '), contains('خاموش‌کردن آیکون مناسبتی'));
      expect(pending.changes.join(' '), contains('صفحهٔ شروع اندروید'));
      final historical033 = releaseNotesCatalog.singleWhere(
        (release) => release.build.identity == '0.3.3+23',
      );
      expect(historical033.changes, hasLength(6));
      expect(historical033.changes.join(' '), contains('مناسبت'));
      expect(historical033.changes.join(' '), contains('موجودی'));
      final historical035 = releaseNotesCatalog.singleWhere(
        (release) => release.build.identity == '0.3.5+24',
      );
      expect(historical035.changes, hasLength(6));
      expect(historical035.changes.join(' '), contains('Google Drive'));
      expect(historical035.changes.join(' '), contains('کلید بازیابی'));
      expect(
        releaseNotesCatalog
            .map((release) => release.build.identity)
            .toSet()
            .length,
        releaseNotesCatalog.length,
      );
    },
  );

  test('both Android artifacts bind notes to their installed build number', () {
    final workflow = File('.github/workflows/release.yml').readAsStringSync();
    final commands = RegExp(
      r'flutter build apk[^\n]*\\\r?\n(?:[^\n]*\\\r?\n)*[^\n]*',
    ).allMatches(workflow).map((match) => match.group(0)!).toList();
    expect(commands, hasLength(2));
    for (final command in commands) {
      expect(command, contains(r'--build-name="$RELEASE_VERSION"'));
      expect(command, contains(r'--build-number="$RELEASE_BUILD_NUMBER"'));
      expect(
        command,
        contains(
          r'--dart-define="PLANACT_RELEASE_NOTES_BUILD_NUMBER=$RELEASE_BUILD_NUMBER"',
        ),
      );
    }
    expect(
      workflow,
      contains(
        'flutter test test/features/release_notes/release_notes_catalog_test.dart',
      ),
    );
  });

  test(
    'shared validation forwards the release build to the full test suite',
    () {
      final bash = File('tool/ci.sh').readAsStringSync();
      expect(bash, contains(r'if [[ -n "${RELEASE_BUILD_NUMBER:-}" ]]; then'));
      expect(
        bash,
        contains(
          r'test_args+=(--dart-define="PLANACT_RELEASE_NOTES_BUILD_NUMBER=$RELEASE_BUILD_NUMBER")',
        ),
      );
      expect(
        bash,
        contains(r'flutter test --reporter expanded "${test_args[@]}"'),
      );

      final powershell = File('tool/ci.ps1').readAsStringSync();
      expect(
        powershell,
        contains(
          r'if (-not [string]::IsNullOrEmpty($env:RELEASE_BUILD_NUMBER))',
        ),
      );
      expect(
        powershell,
        contains(
          r'$testArguments += "--dart-define=PLANACT_RELEASE_NOTES_BUILD_NUMBER=$env:RELEASE_BUILD_NUMBER"',
        ),
      );
      expect(
        powershell,
        contains(
          "Invoke-CheckedCommand -Name 'flutter' -Arguments \$testArguments",
        ),
      );
    },
  );

  test('catalog does not match a different build or version', () async {
    expect(
      await startupFor(
        ReleaseNotesBuild(
          version: expectedBuild.version,
          buildNumber: '${expectedBuild.buildNumber}0',
        ),
      ).findPending(),
      isNull,
    );
    expect(
      await startupFor(
        ReleaseNotesBuild(
          version: '0.3.7',
          buildNumber: expectedBuild.buildNumber,
        ),
      ).findPending(),
      isNull,
    );
  });

  test(
    'acknowledging the actual catalog entry prevents repeat presentation',
    () async {
      String? seen;
      final startup = ReleaseNotesStartup(
        loadInstalledBuild: () async => expectedBuild,
        readLastSeenBuild: () async => seen,
        writeLastSeenBuild: (identity) async => seen = identity,
        catalog: releaseNotesCatalog,
      );
      final pending = await startup.findPending();
      expect(pending, isNotNull);
      await startup.markSeen(pending!);
      expect(seen, expectedBuild.identity);
      expect(await startup.findPending(), isNull);
    },
  );
}
