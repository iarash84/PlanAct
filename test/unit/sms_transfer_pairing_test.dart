import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/domain/account_identifiers.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';

import '../repository/sms_transfer_pair_test.dart' show stagePair;

InboxSuggestion withHint(
  InboxSuggestion item,
  String hint, {
  DateTime? time,
  bool missingTime = false,
}) {
  final json = item.draft.toReviewJson()..['accountHint'] = hint;
  final draft = TransactionDraft.fromReviewJson(json);
  return InboxSuggestion(
    id: item.id,
    stagedImportId: item.stagedImportId,
    status: item.status,
    revision: item.revision,
    draft: draft,
    extractedEvidence: SmsExtractionEvidence(
      draft: draft,
      occurredAt: missingTime
          ? null
          : time ?? item.extractedEvidence!.occurredAt,
    ),
  );
}

void main() {
  test('automatic proposals require full unique accounts, actual times, and no ambiguity', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final request = await stagePair(database);
    final a = withHint(request.outgoing, '1234567890');
    final b = withHint(request.incoming, '9876543210');
    final accounts = [
      FinancialAccount(
        id: request.fromAccountId,
        name: 'مبدأ',
        currency: 'IRR',
        type: FinancialAccountType.bank,
        identifiers: AccountIdentifiers(accountNumber: '1234567890'),
      ),
      FinancialAccount(
        id: request.toAccountId,
        name: 'مقصد',
        currency: 'IRR',
        type: FinancialAccountType.bank,
        identifiers: AccountIdentifiers(accountNumber: '9876543210'),
      ),
    ];
    List<(InboxSuggestion, InboxSuggestion)> project(
      List<InboxSuggestion> items, {
      Set<String> dismissed = const {},
    }) => SmsTransferPairing.automatic(
      suggestions: items,
      accounts: accounts,
      dismissed: dismissed,
    );
    expect(project([a, b]), hasLength(1));
    expect(project([a, b], dismissed: {SmsTransferPairing.key(a, b)}), isEmpty);
    expect(project([withHint(a, '7890'), b]), isEmpty);
    expect(project([a, withHint(b, '9876543210', missingTime: true)]), isEmpty);
    final delayed = withHint(
      b,
      '9876543210',
      time: a.extractedEvidence!.occurredAt!.add(const Duration(hours: 2)),
    );
    expect(project([a, delayed]), isEmpty);
    expect(SmsTransferPairing.counterparts(a, delayed), isTrue);
    final duplicate = InboxSuggestion(
      id: StableId.generate(),
      stagedImportId: StableId.generate(),
      status: b.status,
      draft: b.draft,
      extractedEvidence: b.extractedEvidence,
    );
    expect(project([a, b, duplicate]), isEmpty);
    expect(
      SmsTransferPairing.exactAccount(a, [
        ...accounts,
        FinancialAccount(
          id: StableId.generate(),
          name: 'مشترک',
          currency: 'IRR',
          type: FinancialAccountType.bank,
          identifiers: AccountIdentifiers(accountNumber: '1234567890'),
        ),
      ]),
      isNull,
    );
  });
}
