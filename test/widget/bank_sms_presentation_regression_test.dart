import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/core/presentation/planact_jalali_date_picker.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/presentation/bank_balance_panel.dart';
import 'package:planact/features/finance/presentation/bank_observation_review.dart';

final _reportTime = DateTime(2026, 12, 1, 12, 34, 56, 789, 123);
BankBalanceObservation get _report => BankBalanceObservation(
  id: 'synthetic-report',
  entryId: 'entry',
  accountId: '01900000-0000-7000-8000-000000000001',
  irr: 900,
  sourceAmount: 900,
  sourceUnit: 'rial',
  transactionTime: _reportTime,
);
BankBalanceSnapshot _snapshot({bool active = false, bool invalid = false}) =>
    BankBalanceSnapshot(
      accountId: '01900000-0000-7000-8000-000000000001',
      latest: _report,
      observations: [_report],
      ambiguous: false,
      ledgerAtReport: 1000,
      token: 'old-token',
      activeReconciliation: active,
      currentLedger: 700,
      subsequentLedgerEffect: -300,
      subsequentEntryCount: 1,
      reportLinkViolations: invalid
          ? {'synthetic-report': BankReportLinkViolation.afterReportBoundary}
          : {},
    );

class _Repository
    implements
        BankBalanceRepository,
        BankObservationReviewRepository,
        BankRecoveryRepository {
  int writes = 0;
  int reviews = 0;
  DateTime? reviewedTime;
  bool typedFailure = false;
  @override
  Future<BankBalanceSnapshot> bankBalance(String id) async =>
      _snapshot(invalid: true);
  @override
  Future<AccountEntry> reconcileBankBalance(
    BankBalanceSnapshot expected,
    BankReconciliationReason reason,
  ) async {
    if (typedFailure) {
      throw const BankReportReviewRequired(
        {'synthetic-report'},
        {BankReportLinkViolation.afterReportBoundary},
      );
    }
    writes++;
    return AccountEntry(
      id: StableId.generate(),
      accountId: StableId.parse('01900000-0000-7000-8000-000000000001'),
      type: AccountEntryType.adjustment,
      amount: const Money(minorUnits: -100, currency: 'IRR'),
      occurredAt: _reportTime,
    );
  }

  @override
  Future<void> reviewBankObservation({
    required BankBalanceObservation expected,
    required String accountId,
    required int sourceAmount,
    required String? sourceUnit,
    required DateTime? transactionTime,
    required bool active,
  }) async {
    reviews++;
    reviewedTime = transactionTime;
  }

  @override
  Future<BankRecoveryPreview> previewBankRecovery(
    Set<String> accountIds,
  ) async => const BankRecoveryPreview(accounts: [], tokens: {}, decisions: []);
  @override
  Future<void> recoverBankReconciliations(BankRecoveryPreview expected) async {}
}

Widget _host(Widget child) => MaterialApp(
  home: Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);
Future<void> _approve(WidgetTester tester) async {
  await tester.tap(
    find.widgetWithText(
      TextButton,
      planActL10n(tester.element(find.byType(BankBalancePanel)))
          .bankBalanceReconcile,
    ),
  );
  await tester.pumpAndSettle();
  final l10n = planActL10n(tester.element(find.byType(AlertDialog)));
  await tester.tap(find.widgetWithText(FilledButton, l10n.bankBalanceConfirm));
  await tester.pumpAndSettle();
  await tester.ensureVisible(
    find.byType(DropdownButton<BankReconciliationReason>),
  );
  await tester.tap(find.byType(DropdownButton<BankReconciliationReason>));
  await tester.pumpAndSettle();
  await tester.tap(find.text(l10n.bankBalanceUnknownAdjustment).last);
  await tester.pumpAndSettle();
  await tester.tap(
    find.widgetWithText(FilledButton, l10n.bankBalanceRegisterAdjustment),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'later independent expense remains in current and predicted balances; cancellation writes nothing',
    (tester) async {
      final repo = _Repository();
      await tester.pumpWidget(
        _host(
          BankBalancePanel(
            snapshot: _snapshot(),
            repository: repo,
            enabled: true,
            onChanged: () async {},
          ),
        ),
      );
      await tester.tap(
        find.widgetWithText(
          TextButton,
          planActL10n(tester.element(find.byType(BankBalancePanel)))
              .bankBalanceReconcile,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('موجودی فعلی دفتر:').evaluate().single.widget,
        isA<Text>(),
      );
      expect(find.textContaining('۷۰۰'), findsOneWidget);
      expect(find.textContaining('۶۰۰'), findsOneWidget);
      expect(
        find.textContaining('اثر خالص ۱ ثبت پس از گزارش:'),
        findsOneWidget,
      );
      expect(find.textContaining('۳۰۰'), findsOneWidget);
      expect(find.textContaining('لزوماً'), findsOneWidget);
      final l10n = planActL10n(tester.element(find.byType(AlertDialog)));
      await tester.tap(find.text(l10n.commonCancel));
      await tester.pumpAndSettle();
      expect(repo.writes, 0);
      expect(tester.takeException(), isNull);
    },
  );

  for (final active in [false, true]) {
    testWidgets(
      'link diagnostic and history/recovery remain accessible active=$active',
      (tester) async {
        final repo = _Repository();
        final semantics = tester.ensureSemantics();

        await tester.pumpWidget(
          _host(
            BankBalancePanel(
              snapshot: _snapshot(active: active, invalid: true),
              repository: repo,
              enabled: true,
              onChanged: () async {},
            ),
          ),
        );
        final l10n = planActL10n(tester.element(find.byType(BankBalancePanel)));
        expect(find.text(l10n.bankReportReviewRequired), findsOneWidget);
        expect(find.textContaining(l10n.bankLinkAfterReport), findsOneWidget);
        expect(
          find.widgetWithText(TextButton, l10n.bankRecoveryReview),
          findsOneWidget,
        );
        await tester.tap(
          find.widgetWithText(TextButton, l10n.bankBalanceReconcile),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.widgetWithText(TextButton, l10n.bankBalanceHistory),
        );
        await tester.tap(
          find.widgetWithText(TextButton, l10n.bankBalanceHistory),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('bank-report:synthetic-report')),
          findsOneWidget,
        );
        await tester.tap(find.byType(CloseButton));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.commonCancel));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.widgetWithText(TextButton, l10n.bankBalanceReconcile),
        );
        await tester.tap(
          find.widgetWithText(TextButton, l10n.bankBalanceReconcile),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, l10n.bankBalanceConfirm),
              )
              .onPressed,
          isNull,
        );
        expect(repo.writes, 0);
        semantics.dispose();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'successful commit plus failed refresh retries reads only even when parent retains old snapshot',
    (tester) async {
      final repo = _Repository();
      var refreshes = 0;
      await tester.pumpWidget(
        _host(
          BankBalancePanel(
            snapshot: _snapshot(),
            repository: repo,
            enabled: true,
            onChanged: () async {
              refreshes++;
              if (refreshes == 1) throw StateError('synthetic refresh failure');
            },
          ),
        ),
      );
      await _approve(tester);
      expect(repo.writes, 1);
      expect(refreshes, 1);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await tester.ensureVisible(
        find.byKey(const ValueKey('bank-refresh-only')),
      );
      await tester.tap(find.byKey(const ValueKey('bank-refresh-only')));
      await tester.pumpAndSettle();
      expect(refreshes, 2);
      expect(repo.writes, 1);
      final l10n = planActL10n(tester.element(find.byType(BankBalancePanel)));
      await tester.ensureVisible(
        find.widgetWithText(TextButton, l10n.bankBalanceReconcile),
      );
      await tester.tap(
        find.widgetWithText(TextButton, l10n.bankBalanceReconcile),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, l10n.bankBalanceConfirm),
            )
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'typed report review error offers history without a successful write',
    (tester) async {
      final repo = _Repository()..typedFailure = true;
      await tester.pumpWidget(
        _host(
          BankBalancePanel(
            snapshot: _snapshot(),
            repository: repo,
            enabled: true,
            onChanged: () async {},
          ),
        ),
      );
      await _approve(tester);
      final l10n = planActL10n(tester.element(find.byType(BankBalancePanel)));
      expect(find.text(l10n.bankReportReviewRequired), findsOneWidget);
      expect(
        find.widgetWithText(SnackBarAction, l10n.bankBalanceHistory),
        findsOneWidget,
      );
      expect(repo.writes, 0);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    },
  );

  for (final scenario in [0, 1, 2]) {
    final cancel = scenario == 0;
    final changedMinute = scenario == 2;
    testWidgets(
      'unchanged time picker preserves seconds and microseconds; cancel=$cancel changedMinute=$changedMinute',
      (tester) async {
        final repo = _Repository();
        await tester.pumpWidget(
          _host(
            Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<bool>(
                  context: context,
                  builder: (_) => BankObservationReview(
                    observation: _report,
                    repository: repo,
                    accounts: [
                      FinancialAccount(
                        id: StableId.parse(
                          '01900000-0000-7000-8000-000000000001',
                        ),
                        name: 'حساب آزمایشی',
                        currency: 'IRR',
                        type: FinancialAccountType.bank,
                      ),
                    ],
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        final l10n = planActL10n(
          tester.element(find.byType(BankObservationReview)),
        );
        await tester.ensureVisible(find.text(l10n.bankEvidenceDate));
        await tester.tap(find.text(l10n.bankEvidenceDate));
        await tester.pumpAndSettle();
        final pickerContext = tester.element(
          find.byType(PlanActJalaliDatePicker),
        );
        Navigator.of(pickerContext).pop(DateTime(2026, 12, 2));
        await tester.pumpAndSettle();
        final timeContext = tester.element(find.byType(TimePickerDialog));
        Navigator.of(timeContext).pop(
          cancel
              ? null
              : changedMinute
              ? const TimeOfDay(hour: 12, minute: 35)
              : TimeOfDay.fromDateTime(_reportTime),
        );
        await tester.pumpAndSettle();
        expect(repo.reviews, 0);
        await tester.tap(
          find.widgetWithText(FilledButton, l10n.bankEvidenceConfirm),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(FilledButton, l10n.bankEvidenceConfirm).last,
        );
        await tester.pumpAndSettle();
        expect(repo.reviews, 1);
        expect(
          repo.reviewedTime,
          cancel
              ? _reportTime
              : changedMinute
              ? DateTime(2026, 12, 2, 12, 35)
              : DateTime(2026, 12, 2, 12, 34, 56, 789, 123),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
