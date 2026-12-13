import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/presentation/undo_feedback.dart';

void main() {
  testWidgets(
    'latest recorded action replaces queued feedback and keeps Undo',
    (tester) async {
      var undone = false;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fa'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                onPressed: () {
                  final messenger = ScaffoldMessenger.of(context);
                  messenger.showSnackBar(
                    const SnackBar(content: Text('پیام قبلی')),
                  );
                  messenger.showSnackBar(
                    const SnackBar(content: Text('پیام منتظر')),
                  );
                  showRecordedActionFeedback(
                    context,
                    'تغییر ثبت شد.',
                    onUndo: () => undone = true,
                  );
                },
                child: const Text('ثبت'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ثبت'));
      await tester.pumpAndSettle();
      expect(find.text('پیام قبلی'), findsNothing);
      expect(find.text('پیام منتظر'), findsNothing);
      expect(find.text('تغییر ثبت شد.'), findsOneWidget);
      await tester.tap(find.widgetWithText(SnackBarAction, 'بازگردانی'));
      expect(undone, isTrue);
    },
  );
}
