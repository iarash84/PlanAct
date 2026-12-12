import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/presentation/bank_balance_panel.dart';

class _Repository implements BankBalanceRepository, BankRecoveryRepository {
  int writes = 0;
  @override
  Future<BankRecoveryPreview> previewBankRecovery(Set<String> accountIds) =>
      throw UnimplementedError();
  @override
  Future<void> recoverBankReconciliations(BankRecoveryPreview expected) =>
      throw UnimplementedError();
  @override
  Future<BankBalanceSnapshot> bankBalance(String id) =>
      throw UnimplementedError();
  @override
  Future<AccountEntry> reconcileBankBalance(
    BankBalanceSnapshot expected,
    BankReconciliationReason reason,
  ) async {
    writes++;
    throw StateError('injected failure');
  }
}

void main() {
  for (final state in [
    'missing',
    'ambiguous',
    'incomplete',
    'period',
    'conflict-with-excluded-incomplete',
    'equal',
    'active',
    'higher',
  ]) {
    testWidgets('bank comparison state $state at narrow RTL large text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = _Repository();
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(2)),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: BankBalancePanel(
                snapshot: BankBalanceSnapshot(
                  accountId: 'account',
                  periodRevision: state == 'period' ? 1 : 0,
                  excludedObservationIds:
                      state == 'conflict-with-excluded-incomplete'
                      ? {'incomplete'}
                      : {},
                  observations:
                      [
                        'incomplete',
                        'conflict-with-excluded-incomplete',
                      ].contains(state)
                      ? [
                          BankBalanceObservation(
                            id: 'incomplete',
                            entryId: 'old-entry',
                            accountId: 'account',
                            irr: null,
                            sourceAmount: 1000,
                            sourceUnit: null,
                            transactionTime: null,
                          ),
                        ]
                      : [],
                  latest:
                      [
                        'missing',
                        'period',
                        'incomplete',
                        'conflict-with-excluded-incomplete',
                      ].contains(state)
                      ? null
                      : BankBalanceObservation(
                          id: 'sms',
                          entryId: 'entry',
                          accountId: 'account',
                          irr: state == 'higher' ? 1100 : 1000,
                          sourceAmount: 1000,
                          sourceUnit: 'rial',
                          transactionTime: DateTime(2026, 1, 1, 12),
                        ),
                  ambiguous: [
                    'ambiguous',
                    'incomplete',
                    'conflict-with-excluded-incomplete',
                  ].contains(state),
                  ledgerAtReport: 1000,
                  token: 'token',
                  activeReconciliation: state == 'active',
                ),
                repository: repository,
                onChanged: () async {},
                enabled: true,
              ),
            ),
          ),
        ),
      );
      final compare = find.widgetWithText(TextButton, 'مقایسه با موجودی بانک');
      expect(tester.widget<TextButton>(compare).onPressed, isNotNull);
      expect(
        find.text('بررسی تطبیق‌های قبلی'),
        ['active', 'period'].contains(state) ? findsOneWidget : findsNothing,
      );
      if (state == 'higher') {
        expect(find.textContaining('بیشتر از دفتر است'), findsOneWidget);
        await tester.ensureVisible(compare);
        await tester.tap(compare);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'تأیید ثبت اختلاف'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byType(DropdownButton<BankReconciliationReason>),
        );
        await tester.ensureVisible(
          find.byType(DropdownButton<BankReconciliationReason>),
        );
        await tester.tap(find.byType(DropdownButton<BankReconciliationReason>));
        await tester.pumpAndSettle();
        expect(find.text('کارمزد مشخص بانک'), findsNothing);
        await tester.tap(find.text('تعدیل اختلاف نامعلوم حساب').last);
        await tester.pumpAndSettle();
        expect(find.text('ثبت تعدیل موجودی'), findsOneWidget);
        await tester.tap(find.text('انصراف'));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(compare);
      await tester.tap(compare);
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      expect(dialog, findsOneWidget);
      expect(
        find.textContaining('با موجودی فعلی دفتر یکسان نیست'),
        findsNothing,
      );
      expect(
        find.descendant(
          of: dialog,
          matching: find.textContaining('تراکنش‌های پس از آن'),
        ),
        findsOneWidget,
      );
      if (state == 'period') {
        expect(
          find.descendant(
            of: dialog,
            matching: find.textContaining('در انتظار گزارش تازه'),
          ),
          findsOneWidget,
        );
        expect(
          find.text('گزارش مانده‌ای برای این حساب ثبت نشده است.'),
          findsNothing,
        );
      }
      if (state == 'incomplete') {
        expect(
          find.descendant(
            of: dialog,
            matching: find.textContaining('گزارش موجودی ناقص است'),
          ),
          findsOneWidget,
        );
        expect(
          find.text('گزارش مانده‌ای برای این حساب ثبت نشده است.'),
          findsNothing,
        );
      }
      if (state == 'conflict-with-excluded-incomplete') {
        expect(find.textContaining('گزارش موجودی ناقص است'), findsNothing);
        expect(
          find.descendant(
            of: dialog,
            matching: find.textContaining('مانده‌های هم‌زمان ناسازگارند'),
          ),
          findsOneWidget,
        );
      }
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'تأیید ثبت اختلاف'),
            )
            .onPressed,
        state == 'higher' ? isNotNull : isNull,
      );
      await tester.tap(find.text('انصراف'));
      await tester.pumpAndSettle();
      expect(repository.writes, 0);
      expect(tester.takeException(), isNull);
    });
  }
  for (final brightness in Brightness.values) {
    testWidgets(
      'explicit reason, cancel and failure retain review $brightness',
      (tester) async {
        final repository = _Repository();
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: BankBalancePanel(
                  snapshot: BankBalanceSnapshot(
                    accountId: 'account',
                    latest: BankBalanceObservation(
                      id: 'sms',
                      entryId: 'entry',
                      accountId: 'account',
                      irr: 900,
                      sourceAmount: 900,
                      sourceUnit: 'rial',
                      transactionTime: DateTime(2026, 1, 1, 12),
                    ),
                    ambiguous: false,
                    ledgerAtReport: 1000,
                    token: 'token',
                    activeReconciliation: false,
                  ),
                  repository: repository,
                  onChanged: () async {},
                  enabled: true,
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('مقایسه با موجودی بانک'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'تأیید ثبت اختلاف'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'تأیید ثبت اختلاف'),
              )
              .onPressed,
          isNull,
        );
        expect(find.text('بررسی تطبیق‌های قبلی'), findsNothing);
        await tester.tap(find.text('تراکنشی جا افتاده یا اشتباه ثبت شده'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('این انتخاب هیچ تعدیلی ثبت نمی‌کند'),
          findsOneWidget,
        );
        expect(
          find.byType(DropdownButton<BankReconciliationReason>),
          findsNothing,
        );
        expect(repository.writes, 0);
        await tester.tap(find.text('انصراف'));
        await tester.pumpAndSettle();
        expect(repository.writes, 0);
        await tester.tap(find.text('مقایسه با موجودی بانک'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'تأیید ثبت اختلاف'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byType(DropdownButton<BankReconciliationReason>),
        );
        await tester.tap(find.byType(DropdownButton<BankReconciliationReason>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('کارمزد مشخص بانک').last);
        await tester.pumpAndSettle();
        expect(find.text('ثبت کارمزد'), findsOneWidget);
        expect(repository.writes, 0);
        await tester.ensureVisible(
          find.byType(DropdownButton<BankReconciliationReason>),
        );
        await tester.tap(find.byType(DropdownButton<BankReconciliationReason>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('تعدیل اختلاف نامعلوم حساب').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('ثبت تعدیل موجودی'));
        await tester.pumpAndSettle();
        expect(repository.writes, 1);
        expect(find.textContaining('ثبت تطبیق انجام نشد'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
