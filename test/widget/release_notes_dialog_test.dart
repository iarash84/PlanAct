import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/release_notes/domain/release_notes.dart';
import 'package:planact/features/release_notes/presentation/release_notes_dialog.dart';
import 'package:planact/l10n/generated/app_localizations.dart';

void main() {
  testWidgets('release notes dialog shows version and authored changes', (
    tester,
  ) async {
    const release = ReleaseNotes(
      build: ReleaseNotesBuild(version: '1.2.0', buildNumber: '45'),
      changes: ['نمایش تغییرات هر نسخه', 'بهبود خوانایی'],
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const Scaffold(),
      ),
    );

    final dialog = showReleaseNotesDialog(
      tester.element(find.byType(Scaffold)),
      release,
    );
    await tester.pumpAndSettle();

    expect(find.text('تغییرات نسخهٔ ۱.۲.۰'), findsOneWidget);
    expect(find.text('نمایش تغییرات هر نسخه'), findsOneWidget);
    expect(find.text('بهبود خوانایی'), findsOneWidget);
    await tester.tap(find.text('متوجه شدم'));
    await tester.pumpAndSettle();
    await dialog;
    expect(find.byType(AlertDialog), findsNothing);
  });
}
