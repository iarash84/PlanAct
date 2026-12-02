import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/classification/application/tag_repository.dart';
import 'package:planact/features/finance/application/finance_page_reader.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/presentation/finance_page.dart';

class _Reader extends InMemoryFinanceRepository implements FinancePageReader {
  final requests = <FinancePageRequest>[];
  late List<AccountEntry> fixture;
  late FinancialAccount account;
  @override
  Future<List<AccountEntry>> listEntries() =>
      throw StateError('UI must not read the ledger when a reader exists');
  @override
  Future<FinancePageSnapshot> readFinancePage(
    FinancePageRequest request,
  ) async {
    requests.add(request);
    return projectFinancePage(
      request: request,
      accounts: [account],
      entries: fixture,
    );
  }
}

class _Tags extends InMemoryTagRepository {
  final batches = <Set<String>>[];
  @override
  Future<Set<StableId>> tagsFor(String recordId, TaggableType type) =>
      throw StateError('Use batch tags');
  @override
  Future<Map<String, Set<StableId>>> tagsForMany(
    Iterable<String> ids,
    TaggableType type,
  ) {
    batches.add(ids.toSet());
    return super.tagsForMany(ids, type);
  }
}

void main() {
  testWidgets('reader route loads page-only batch tags and reloads next page', (
    tester,
  ) async {
    final reader = _Reader();
    final tags = _Tags();
    reader.account = FinancialAccount(
      id: StableId.generate(),
      name: 'نقدی',
      currency: 'IRR',
      type: FinancialAccountType.cash,
    );
    reader.fixture = List.generate(
      45,
      (i) => AccountEntry(
        id: StableId.generate(),
        accountId: reader.account.id,
        type: AccountEntryType.expense,
        amount: const Money(minorUnits: 100, currency: 'IRR'),
        occurredAt: DateTime(2026, 11, 1).subtract(Duration(minutes: i)),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: PlanActTheme.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: FinancePage(repository: reader, tagRepository: tags),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(reader.requests, hasLength(1));
    expect(
      tags.batches.single,
      reader.fixture.take(20).map((e) => e.id.value).toSet(),
    );
    await tester.scrollUntilVisible(
      find.text('آخرین تراکنش‌ها'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final next = find.widgetWithText(OutlinedButton, 'صفحهٔ بعد').first;
    await tester.ensureVisible(next);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(reader.requests.last.page, 1);
    expect(tags.batches, hasLength(2));
    expect(
      tags.batches.last,
      reader.fixture.skip(20).take(20).map((e) => e.id.value).toSet(),
    );
    expect(tester.takeException(), isNull);
  });
}
