import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/domain/account_identifiers.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';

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
  test('manual counterparts require resolved positive equal canonical amounts, not time or account hints', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final commands = InboxUseCases(DriftInboxRepository(db));
    var index = 0;
    Future<InboxSuggestion> stage(String text) => commands.stageSms(
      rawText: text,
      sourceKey: 'manual:${index++}',
      currency: 'IRR',
      importedAt: DateTime.utc(2026, 12, 8),
    );
    final source = await stage('برداشت مبلغ ۲۵۰۰ rial');
    final equal = await stage('واریز مبلغ ۲۵۰ تومان');
    final different = await stage('واریز مبلغ ۳۰۰۰ rial');
    final unresolved = await stage('واریز مبلغ ۲۵۰۰');
    final sameNumberWrongUnit = await stage('واریز مبلغ ۲۵۰۰ تومان');
    expect(SmsTransferPairing.manualCounterparts(source, equal), isTrue);
    expect(SmsTransferPairing.manualCounterparts(equal, source), isTrue);
    expect(SmsTransferPairing.manualCounterparts(source, different), isFalse);
    expect(SmsTransferPairing.manualCounterparts(source, unresolved), isFalse);
    expect(SmsTransferPairing.manualCounterparts(unresolved, source), isFalse);
    expect(
      SmsTransferPairing.manualCounterparts(source, sameNumberWrongUnit),
      isFalse,
    );
    expect(SmsTransferPairing.manualCounterparts(source, source), isFalse);
    final before = SmsTransferPairing.snapshot(unresolved);
    for (final pair in [(source, unresolved), (unresolved, source)]) {
      expect(
        SmsTransferPairing.manualCounterparts(
          pair.$1,
          pair.$2,
          defaultUnit: SmsMoneyUnit.rial,
        ),
        isTrue,
      );
      expect(
        SmsTransferPairing.manualCounterparts(
          pair.$1,
          pair.$2,
          defaultUnit: SmsMoneyUnit.toman,
        ),
        isFalse,
      );
    }
    final unresolvedOut = await stage('برداشت مبلغ ۲۵۰۰');
    for (final unit in SmsMoneyUnit.values) {
      expect(
        SmsTransferPairing.manualCounterparts(
          unresolvedOut,
          unresolved,
          defaultUnit: unit,
        ),
        isTrue,
      );
      expect(
        SmsTransferPairing.manualCounterparts(source, equal, defaultUnit: unit),
        isTrue,
      );
    }
    final legacy = unresolved.withDraft(
      TransactionDraft.fromReviewJson({
        ...unresolved.draft.toReviewJson(),
        'currencyEvidence': null,
      }),
    );
    expect(
      SmsTransferPairing.manualCounterparts(
        source,
        legacy,
        defaultUnit: SmsMoneyUnit.rial,
      ),
      isFalse,
    );
    expect(SmsTransferPairing.snapshot(unresolved), before);
    expect(
      SmsTransferPairing.automatic(
        suggestions: [unresolvedOut, unresolved],
        accounts: [],
        dismissed: {},
      ),
      isEmpty,
    );
    InboxSuggestion zero(InboxSuggestion item) => item.withDraft(
      TransactionDraft.fromReviewJson({
        ...item.draft.toReviewJson(),
        'minorUnits': 0,
      }),
    );
    final zeroOut = zero(source);
    final zeroIn = zero(equal);
    expect(SmsTransferPairing.manualCounterparts(zeroOut, zeroIn), isFalse);
    final missingTime = withHint(equal, '1234', missingTime: true);
    expect(SmsTransferPairing.manualCounterparts(source, missingTime), isTrue);
  });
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
    final maskedUnknownTimeOutgoing = withHint(
      a,
      '****7890',
      missingTime: true,
    );
    final maskedUnknownTimeIncoming = withHint(
      b,
      '••••3210',
      missingTime: true,
    );
    expect(project([maskedUnknownTimeOutgoing, b]), isEmpty);
    expect(
      project([maskedUnknownTimeOutgoing, maskedUnknownTimeIncoming]),
      isEmpty,
    );
    expect(
      SmsTransferPairing.manualCounterparts(
        maskedUnknownTimeOutgoing,
        maskedUnknownTimeIncoming,
      ),
      isTrue,
    );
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
