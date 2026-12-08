import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/finance/domain/bank_comparison_period.dart';
import 'package:planact/features/finance/presentation/bank_comparison_period_dialog.dart';

class _Repository implements BankComparisonPeriodRepository {
  int previews = 0;
  int writes = 0;
  bool fail = false;
  @override
  Future<BankComparisonPeriodPreview> previewBankComparisonPeriod(
    String id,
  ) async {
    previews++;
    return BankComparisonPeriodPreview(
      accountName: 'حساب',
      token: '$previews',
      period: BankComparisonPeriod(
        accountId: id,
        revision: 1,
        observationIds: {},
        inboxIds: {},
        sourceIdentities: {},
        through: null,
      ),
    );
  }

  @override
  Future<void> startBankComparisonPeriod(
    BankComparisonPeriodPreview expected,
  ) async {
    writes++;
    if (fail) throw StateError('injected');
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'preview cancel and explicit retry at narrow large RTL $brightness',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final repository = _Repository();
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(2)),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () =>
                      showBankComparisonPeriod(context, repository, 'a'),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(repository.previews, 1);
        expect(repository.writes, 0);
        await tester.ensureVisible(find.text('انصراف'));
        await tester.tap(find.text('انصراف'));
        await tester.pumpAndSettle();
        expect(repository.writes, 0);
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        repository.fail = true;
        await tester.ensureVisible(find.text('تأیید شروع دورهٔ جدید'));
        await tester.tap(find.text('تأیید شروع دورهٔ جدید'));
        await tester.pumpAndSettle();
        expect(repository.writes, 1);
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
        repository.fail = false;
        await tester.ensureVisible(find.text('تلاش دوباره'));
        await tester.tap(find.text('تلاش دوباره'));
        await tester.pumpAndSettle();
        expect(repository.previews, 3);
        expect(repository.writes, 1);
        await tester.ensureVisible(find.text('تأیید شروع دورهٔ جدید'));
        await tester.tap(find.text('تأیید شروع دورهٔ جدید'));
        await tester.pumpAndSettle();
        expect(repository.writes, 2);
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
