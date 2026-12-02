import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';

/// Explicit user commands; durable admission remains the repository's contract.
class SmsTransferUseCases {
  const SmsTransferUseCases(this.repository);
  final SmsTransferRepository repository;

  Future<List<AccountEntry>> confirm(SmsTransferRequest request) {
    SmsTransferPairing.validate(request);
    return repository.confirmTransferPair(request);
  }

  Future<void> dismiss(InboxSuggestion outgoing, InboxSuggestion incoming) =>
      repository.dismissTransferPair(outgoing, incoming);
}
