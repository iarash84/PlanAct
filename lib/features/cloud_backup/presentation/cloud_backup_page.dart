import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/presentation/planact_state_message.dart';

import '../application/cloud_backup_contracts.dart';
import '../application/foreground_cloud_backup.dart';
import '../domain/cloud_format.dart';

class CloudBackupPage extends StatefulWidget {
  const CloudBackupPage({super.key, required this.runtime});
  final ForegroundCloudBackup runtime;
  @override
  State<CloudBackupPage> createState() => _CloudBackupPageState();
}

class _CloudBackupPageState extends State<CloudBackupPage>
    with WidgetsBindingObserver {
  final _key = TextEditingController();
  CloudForegroundConsent? _consent;
  List<CloudRemoteObject> _objects = const [];
  bool _pending = false;
  bool _loaded = false;
  bool _failed = false;
  String? _feedback;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _key.clear();
  }

  CloudForegroundConsent _newConsent({bool connecting = false}) {
    final runtime = widget.runtime;
    final epoch = runtime.foregroundEpoch;
    final consent = CloudForegroundConsent();
    // Native account selection may pause this activity; it never grants restore consent.
    consent.foreground = () =>
        runtime.foreground && (connecting || runtime.foregroundEpoch == epoch);
    _consent = consent;
    return consent;
  }

  Future<void> _run(
    Future<void> Function(CloudForegroundConsent) command, {
    bool connecting = false,
  }) async {
    if (_pending) return;
    setState(() {
      _pending = true;
      _failed = false;
      _feedback = null;
    });
    final consent = _newConsent(connecting: connecting);
    try {
      await command(consent);
    } catch (error) {
      if (mounted) {
        final l = planActL10n(context);
        setState(() {
          _failed = true;
          _feedback =
              error is CloudBackupFailure && error.kind == CloudFailure.stale
              ? l.cloudForegroundStale
              : l.cloudForegroundFailed;
        });
      }
    } finally {
      consent.retire();
      if (mounted) setState(() => _pending = false);
    }
  }

  Future<bool> _attest() async {
    var accepted = false;
    return await showDialog<bool>(
          context: context,
          builder: (context) => StatefulBuilder(
            builder: (context, update) {
              final l = planActL10n(context);
              return AlertDialog(
                title: Text(l.cloudForegroundTitle),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l.cloudForegroundConnectExplanation),
                      CheckboxListTile(
                        value: accepted,
                        title: Text(l.cloudForegroundAttestation),
                        onChanged: (value) =>
                            update(() => accepted = value == true),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(l.commonCancel),
                  ),
                  FilledButton(
                    onPressed: accepted
                        ? () => Navigator.pop(context, true)
                        : null,
                    child: Text(l.cloudForegroundConnect),
                  ),
                ],
              );
            },
          ),
        ) ??
        false;
  }

  Future<void> _refresh(CloudForegroundConsent consent) async {
    final objects = await widget.runtime.refresh(consent);
    if (!mounted) return;
    setState(() {
      _objects = objects;
      _loaded = true;
    });
  }

  Future<void> _restore(
    CloudRemoteObject object,
    CloudForegroundConsent consent,
  ) async {
    Uint8List? key;
    try {
      final encoded = _key.text.trim();
      _key.clear();
      key = cloudDecode(encoded, maxBytes: 32, exactBytes: 32);
      final restored = await widget.runtime.restoreSelected(
        consent: consent,
        object: object,
        recoveryKey: key,
        confirmReplacement: (_) async {
          if (!mounted || !consent.valid) return false;
          _key.clear();
          final l = planActL10n(context);
          return await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(l.cloudForegroundRestore),
                  content: Text(l.cloudForegroundReplaceWarning),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(l.commonCancel),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(l.cloudForegroundReplace),
                    ),
                  ],
                ),
              ) ??
              false;
        },
      );
      if (mounted && restored) {
        setState(
          () => _feedback = planActL10n(context).cloudForegroundRestored,
        );
      }
    } finally {
      key?.fillRange(0, key.length, 0);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _consent?.retire();
    _key.clear();
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = planActL10n(context);
    final connected = widget.runtime.account != null;
    return PopScope(
      canPop: !_pending,
      child: Scaffold(
        appBar: AppBar(title: Text(l.cloudForegroundTitle)),
        body: ListView(
          padding: const EdgeInsets.all(PlanActSpacing.page),
          children: [
            PlanActStateMessage(message: l.cloudForegroundUnavailable),
            Text(
              connected
                  ? l.cloudForegroundConnected
                  : l.cloudForegroundDisconnected,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: PlanActSpacing.lg),
            if (!connected)
              FilledButton(
                onPressed: _pending
                    ? null
                    : () => _run((consent) async {
                        final result = await widget.runtime.connect(
                          consent,
                          _attest,
                        );
                        if (mounted && result) {
                          setState(
                            () => _feedback = l.cloudForegroundConnected,
                          );
                        }
                      }, connecting: true),
                child: Text(l.cloudForegroundConnect),
              ),
            if (connected) ...[
              Wrap(
                spacing: PlanActSpacing.sm,
                runSpacing: PlanActSpacing.sm,
                children: [
                  OutlinedButton(
                    onPressed: _pending ? null : () => _run(_refresh),
                    child: Text(l.cloudForegroundBrowse),
                  ),
                  TextButton(
                    onPressed: _pending
                        ? null
                        : () => _run((consent) async {
                            final accepted = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: Text(l.cloudForegroundDisconnect),
                                content: Text(
                                  l.cloudForegroundDisconnectExplanation,
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: Text(l.commonCancel),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    child: Text(l.cloudForegroundDisconnect),
                                  ),
                                ],
                              ),
                            );
                            if (accepted != true || !consent.valid) return;
                            await widget.runtime.disconnect(consent);
                            if (mounted) {
                              setState(() {
                                _objects = const [];
                                _loaded = false;
                              });
                            }
                          }),
                    child: Text(l.cloudForegroundDisconnect),
                  ),
                ],
              ),
              const SizedBox(height: PlanActSpacing.lg),
              Text(l.cloudForegroundUntrustedList),
              const SizedBox(height: PlanActSpacing.lg),
              TextField(
                controller: _key,
                enabled: !_pending,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: l.cloudForegroundRecoveryKey,
                ),
              ),
              if (_loaded && _objects.isEmpty)
                PlanActStateMessage(
                  message: l.cloudForegroundEmpty,
                  kind: PlanActMessageKind.empty,
                ),
              ..._objects.map(
                (object) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(PlanActSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(l.cloudForegroundCandidate),
                        SelectableText(
                          object.backupId,
                          textDirection: TextDirection.ltr,
                        ),
                        Text(l.cloudForegroundCollection),
                        SelectableText(
                          object.collectionId,
                          textDirection: TextDirection.ltr,
                        ),
                        const SizedBox(height: PlanActSpacing.sm),
                        OutlinedButton(
                          onPressed: _pending
                              ? null
                              : () => _run(
                                  (consent) => _restore(object, consent),
                                ),
                          child: Text(l.cloudForegroundRestore),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            if (_pending) const Center(child: CircularProgressIndicator()),
            if (_feedback != null)
              PlanActStateMessage(message: _feedback!, isError: _failed),
          ],
        ),
      ),
    );
  }
}
