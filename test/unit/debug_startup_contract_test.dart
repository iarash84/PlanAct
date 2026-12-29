import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('debug Inbox samples require explicit opt-in at both entry points', () {
    final source = File('lib/app/home_shell.dart').readAsStringSync();
    expect(
      RegExp("bool.fromEnvironment\\('PLANACT_SEED_DEBUG_INBOX'\\)")
          .allMatches(source)
          .length,
      2,
    );
    expect(source, contains('if (!kDebugMode ||'));
    expect(source, contains('if (kDebugMode &&'));
    expect(source, isNot(contains('defaultValue: true')));
  });

  test('only the default seasonal launcher is initially enabled', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    final aliases = RegExp(r'<activity-alias\b[\s\S]*?</activity-alias>')
        .allMatches(manifest)
        .map((match) => match.group(0)!)
        .toList();
    expect(aliases, hasLength(5));
    final enabled = aliases.where(
      (alias) => alias.contains('android:enabled="true"'),
    );
    expect(enabled, hasLength(1));
    expect(enabled.single, contains('android:name=".LauncherDefault"'));
    expect(manifest, isNot(contains('FlutterRunLauncher')));
    final activity = RegExp(r'<activity\s[\s\S]*?</activity>')
        .firstMatch(manifest)!
        .group(0)!;
    expect(activity, isNot(contains('android:enabled="false"')));
    expect(activity, isNot(contains('android.intent.category.LAUNCHER')));
  });
}
