import 'dart:io';

const _generatedPath = 'lib/core/database/app_database.g.dart';
const _historicalFixturePath =
    'test/fixtures/previous_writer/app_database.g.dart';

Future<void> main() async {
  final fixture = File(_historicalFixturePath);
  final fixtureBytes = await fixture.readAsBytes();

  try {
    final generation = await Process.run(Platform.resolvedExecutable, <String>[
      'run',
      'build_runner',
      'build',
      '--build-filter=$_generatedPath',
    ]);
    stdout.write(generation.stdout);
    stderr.write(generation.stderr);
    if (generation.exitCode != 0) {
      exitCode = generation.exitCode;
      return;
    }
  } finally {
    await fixture.writeAsBytes(fixtureBytes, flush: true);
  }

  if (!await _isUnchanged(_generatedPath)) {
    stderr.writeln(
      'Drift output is stale. Regenerate and commit $_generatedPath.',
    );
    exitCode = 1;
    return;
  }

  if (!await _isUnchanged(_historicalFixturePath)) {
    stderr.writeln(
      'Historical previous-writer fixture must not be modified by current '
      'Drift codegen.',
    );
    exitCode = 1;
  }
}

Future<bool> _isUnchanged(String path) async {
  final diff = await Process.run('git', <String>[
    'diff',
    '--exit-code',
    '--',
    path,
  ]);
  stdout.write(diff.stdout);
  stderr.write(diff.stderr);
  return diff.exitCode == 0;
}
