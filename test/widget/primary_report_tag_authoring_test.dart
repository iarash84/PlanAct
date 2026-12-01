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
  for (final dark in [false, true]) {
    testWidgets(
      'draft primary is explicit, existing, single and clearable $dark',
      (tester) async {
        final tags = InMemoryTagRepository();
        final first = await tags.getOrCreate('first');
        final second = await tags.getOrCreate('second');
        StableId? primary;
        Set<String> selected = {'first', 'second', 'new draft'};
        await tester.pumpWidget(
          host(
            StatefulBuilder(
              builder: (context, update) => DraftTagPicker(
                repository: tags,
                selected: selected,
                primaryReportTagId: primary,
                onPrimaryReportTagChanged: (id) => update(() => primary = id),
                onChanged: (value) => update(() => selected = value),
              ),
            ),
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();
        expect(primary, isNull);
        expect(
          find.byKey(const ValueKey('primary-report-tag-none')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(ValueKey('primary-report-tag-${first.id.value}')),
        );
        await tester.pumpAndSettle();
        expect(primary, first.id);
        await tester.tap(
          find.byKey(ValueKey('primary-report-tag-${second.id.value}')),
        );
        await tester.pumpAndSettle();
        expect(primary, second.id);
        expect(selected, {'first', 'second', 'new draft'});
        await tester.tap(find.byKey(const ValueKey('primary-report-tag-none')));
        await tester.pumpAndSettle();
        expect(primary, isNull);
        await tester.tap(
          find.byKey(ValueKey('primary-report-tag-${first.id.value}')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('tag-selection-open')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(CheckboxListTile, '#first'));
        await tester.pumpAndSettle();
        expect(primary, isNull);
        expect(selected, {'second', 'new draft'});
        expect(await tags.list(), hasLength(2));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'record editor reloads designation and clear preserves memberships',
    (tester) async {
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
      var refreshes = 0;
      await tester.pumpWidget(
        host(
          RecordTagEditor(
            repository: tags,
            recordId: entry.id.value,
            type: TaggableType.accountEntry,
            allowPrimaryReportTag: true,
            onChanged: () async {
              refreshes++;
            },
          ),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      final none = find.byKey(const ValueKey('primary-report-tag-none'));
      expect(none, findsOneWidget);
      await tester.ensureVisible(none);
      await tester.tap(none);
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(
        (await tags.primaryReportTags.loadMany([
          entry.id.value,
        ]))[entry.id.value]!.tagId,
        isNull,
      );
      expect(
        await tags.tagsFor(entry.id.value, TaggableType.accountEntry),
        hasLength(2),
      );
      expect(refreshes, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'quick creation forwards primary with final draft and retains it after failure',
    (tester) async {
      final tags = InMemoryTagRepository();
      final chosen = await tags.getOrCreate('chosen');
      final account = FinancialAccount(
        id: StableId.generate(),
        name: 'wallet',
        currency: 'IRR',
        type: FinancialAccountType.cash,
      );
      QuickFinancialEntry? saved;
      await tester.pumpWidget(
        host(
          QuickFinancialEntrySheet(
            accounts: [account],
            income: true,
            tagRepository: tags,
            onSave: (entry) async {
              saved = entry;
              throw StateError('injected');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Select a direct membership through the same shared draft control used by the route.
      final picker = tester.widget<DraftTagPicker>(find.byType(DraftTagPicker));
      picker.onChanged({'chosen', 'supplement'});
      await tester.pumpAndSettle();
      final primary = find.byKey(
        ValueKey('primary-report-tag-${chosen.id.value}'),
      );
      await tester.ensureVisible(primary);
      await tester.tap(primary);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('quick-financial-amount')),
        '100',
      );
      final save = find.byKey(const ValueKey('quick-financial-save'));
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(saved!.primaryReportTagId, chosen.id);
      expect(saved!.tags, {'chosen', 'supplement'});
      expect(
        tester
            .widget<DraftTagPicker>(find.byType(DraftTagPicker))
            .primaryReportTagId,
        chosen.id,
      );
      expect(await tags.list(), hasLength(1));
    },
  );
}
