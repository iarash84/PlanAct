import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/classification/application/tag_repository.dart';
import 'package:planact/features/classification/data/drift_tag_repository.dart';
import 'package:planact/features/classification/presentation/tag_controls.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/quick_add/presentation/quick_add_sheet.dart';

Widget host(Widget child, {bool dark = false}) => MaterialApp(
  theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
  builder: (context, child) =>
      Directionality(textDirection: TextDirection.rtl, child: child!),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  testWidgets('ordinary record editor has no primary selector', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final tags = DriftTagRepository(db);
    final chosen = await tags.getOrCreate('chosen');
    final finance = DriftFinanceRepository(db);
    final account = FinancialAccount(
      id: StableId.generate(),
      name: 'wallet',
      currency: 'IRR',
      type: FinancialAccountType.cash,
    );
    await finance.saveAccount(account);
    final entry = await FinanceUseCases(finance).record(
      account: account,
      type: AccountEntryType.expense,
      amount: const Money(minorUnits: 100, currency: 'IRR'),
      occurredAt: DateTime.utc(2026, 12),
      tags: {'chosen', 'supplement'},
      primaryReportTagId: chosen.id,
    );
    await tester.pumpWidget(
      host(
        RecordTagEditor(
          repository: tags,
          recordId: entry.id.value,
          type: TaggableType.accountEntry,
          onChanged: () async {},
        ),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('primary-report-tag-none')), findsNothing);
    expect(
      (await tags.primaryReportTags.loadMany([
        entry.id.value,
      ]))[entry.id.value]!.tagId,
      chosen.id,
    );
    expect(
      await tags.tagsFor(entry.id.value, TaggableType.accountEntry),
      hasLength(2),
    );
    expect(tester.takeException(), isNull);
  });

  for (final income in [false, true]) {
    testWidgets(
      'quick creation has no primary selector and retains tags on retry $income',
      (tester) async {
        final tags = InMemoryTagRepository();
        await tags.getOrCreate('chosen');
        final account = FinancialAccount(
          id: StableId.generate(),
          name: 'wallet',
          currency: 'IRR',
          type: FinancialAccountType.cash,
        );
        QuickFinancialEntry? saved;
        var attempts = 0;
        await tester.pumpWidget(
          host(
            QuickFinancialEntrySheet(
              accounts: [account],
              income: income,
              tagRepository: tags,
              onSave: (entry) async {
                saved = entry;
                if (++attempts == 1) throw StateError('injected');
              },
            ),
            dark: income,
          ),
        );
        await tester.pumpAndSettle();
        final picker = tester.widget<DraftTagPicker>(
          find.byType(DraftTagPicker),
        );
        picker.onChanged({'chosen', 'supplement'});
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('primary-report-tag-none')),
          findsNothing,
        );
        await tester.enterText(
          find.byKey(const ValueKey('quick-financial-amount')),
          '100',
        );
        final save = find.byKey(const ValueKey('quick-financial-save'));
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(saved!.primaryReportTagId, isNull);
        expect(saved!.tags, {'chosen', 'supplement'});
        expect(
          tester.widget<DraftTagPicker>(find.byType(DraftTagPicker)).selected,
          {'chosen', 'supplement'},
        );
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(attempts, 2);
        expect(saved!.tags, {'chosen', 'supplement'});
        expect(await tags.list(), hasLength(1));
      },
    );
  }
}
