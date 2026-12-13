import 'package:flutter/material.dart';
import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/finance/domain/bank_comparison_period.dart';

Future<bool> showBankComparisonPeriod(
  BuildContext context,
  BankComparisonPeriodRepository repository,
  String accountId,
) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _PeriodDialog(repository: repository, accountId: accountId),
    ) ??
    false;

class _PeriodDialog extends StatefulWidget {
  const _PeriodDialog({required this.repository, required this.accountId});
  final BankComparisonPeriodRepository repository;
  final String accountId;
  @override
  State<_PeriodDialog> createState() => _PeriodDialogState();
}

class _PeriodDialogState extends State<_PeriodDialog> {
  BankComparisonPeriodPreview? _preview;
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _preview = null;
      _error = null;
    });
    try {
      final preview = await widget.repository.previewBankComparisonPeriod(
        widget.accountId,
      );
      if (mounted) setState(() => _preview = preview);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is AppError
              ? error.message
              : planActL10n(context).bankBalanceFailure,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final preview = _preview;
    if (_busy || preview == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.startBankComparisonPeriod(preview);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      // Any failure requires a new explicit preview, never automatic confirmation.
      if (mounted) {
        setState(() {
          _preview = null;
          _error = error is AppError
              ? error.message
              : planActL10n(context).bankBalanceFailure;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = planActL10n(context);
    final preview = _preview;
    final through = preview?.period.through;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(l10n.bankPeriodStart),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (preview != null) Text(preview.accountName),
              Text(l10n.bankPeriodDisclosure),
              Text(l10n.bankPeriodRetainedEffects),
              Text(l10n.bankPeriodExcluded),
              if (through != null)
                Text(
                  '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(through.toLocal()))} · ${PersianDateFormatter.date(JalaliDate.fromDateTime(through.toLocal()))}',
                ),
              if (_error != null) Text(_error!),
              if (_busy) const LinearProgressIndicator(),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context, false),
            child: Text(l10n.commonCancel),
          ),
          if (preview == null)
            TextButton(
              onPressed: _busy ? null : _load,
              child: Text(l10n.commonRetry),
            ),
          FilledButton(
            onPressed: _busy || preview == null ? null : _save,
            child: Text(l10n.bankPeriodConfirm),
          ),
        ],
      ),
    );
  }
}
