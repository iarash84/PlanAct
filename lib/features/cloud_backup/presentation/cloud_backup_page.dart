import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_radius.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/presentation/planact_state_message.dart';
import 'package:planact/core/time/jalali_date.dart';

import '../application/cloud_backup_contracts.dart';
import '../application/foreground_cloud_backup.dart';
import '../domain/cloud_format.dart';

class CloudBackupPage extends StatefulWidget {
  const CloudBackupPage({super.key, required this.runtime});
  final ForegroundCloudBackup runtime;
  @override
  State<CloudBackupPage> createState() => _CloudBackupPageState();
}

class _SendingSetup {
  const _SendingSetup({required this.schedule, required this.unmeteredOnly});
  final CloudSchedule schedule;
  final bool unmeteredOnly;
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
  CloudProtectedSurface? _surface;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _discardKey();
  }

  /// The recovery draft and the protected key surface never survive
  /// backgrounding; the surface closes even when the route is leaving.
  Future<void> _discardKey() async {
    _key.clear();
    final surface = _surface;
    _surface = null;
    await surface?.close();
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

  /// Explicit sending setup: schedule and network choice first, then the
  /// protected key journey, then durable activation. Cancellation at any step
  /// before activation writes no consent or schedule.
  Future<void> _activate(CloudForegroundConsent consent) async {
    final setup = await _setupDialog();
    if (setup == null || !consent.valid) return;
    final keySetup = await widget.runtime.prepareKey(consent);
    final acknowledged = await _keyDialog(keySetup);
    if (acknowledged != true || !consent.valid) return;
    await widget.runtime.activate(
      consent,
      keyId: keySetup.keyId,
      schedule: setup.schedule,
      unmeteredOnly: setup.unmeteredOnly,
      separateStorageAcknowledged: true,
    );
    if (mounted) {
      setState(() => _feedback = planActL10n(context).cloudForegroundActivated);
    }
  }

  Future<_SendingSetup?> _setupDialog() async {
    CloudSchedule? schedule;
    var unmeteredOnly = true;
    var acknowledged = false;
    return showDialog<_SendingSetup>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          final l = planActL10n(context);
          return AlertDialog(
            title: Text(l.cloudForegroundActivate),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.cloudForegroundActivateExplanation),
                  const SizedBox(height: PlanActSpacing.sm),
                  RadioGroup<CloudSchedule>(
                    groupValue: schedule,
                    onChanged: (value) => update(() => schedule = value),
                    child: Column(
                      children: [
                        RadioListTile<CloudSchedule>(
                          value: CloudSchedule.daily,
                          // Shared recurrence choices: identical copy.
                          title: Text(l.recurrenceDaily),
                        ),
                        RadioListTile<CloudSchedule>(
                          value: CloudSchedule.weekly,
                          title: Text(l.recurrenceWeekly),
                        ),
                      ],
                    ),
                  ),
                  SwitchListTile(
                    value: unmeteredOnly,
                    title: Text(l.cloudForegroundUnmeteredOnly),
                    subtitle: Text(l.cloudForegroundUnmeteredHint),
                    onChanged: (value) => update(() => unmeteredOnly = value),
                  ),
                  CheckboxListTile(
                    value: acknowledged,
                    title: Text(l.cloudForegroundSeparateStorage),
                    subtitle: Text(l.cloudForegroundSeparateStorageHint),
                    onChanged: (value) =>
                        update(() => acknowledged = value == true),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l.commonCancel),
              ),
              FilledButton(
                onPressed: schedule == null || !acknowledged
                    ? null
                    : () => Navigator.pop(
                        context,
                        _SendingSetup(
                          schedule: schedule!,
                          unmeteredOnly: unmeteredOnly,
                        ),
                      ),
                child: Text(l.cloudForegroundContinue),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Protected key surface: screenshots and recents are blocked while open,
  /// the text is discarded on backgrounding and copy is a separate journey.
  Future<bool?> _keyDialog(CloudKeySetup setup) async {
    var copied = false;
    final surface = await widget.runtime.keys.openProtectedSurface();
    if (!mounted) {
      await surface.close();
      return null;
    }
    _surface = surface;
    try {
      return await showDialog<bool>(
        context: context,
        builder: (context) => PopScope(
          canPop: false,
          child: StatefulBuilder(
            builder: (context, update) {
              final l = planActL10n(context);
              return AlertDialog(
                title: Text(
                  setup.created
                      ? l.cloudForegroundKeyCreated
                      : l.cloudForegroundKeyExisting,
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l.cloudForegroundKeyWarning),
                      const SizedBox(height: PlanActSpacing.sm),
                      SelectableText(
                        setup.text,
                        textDirection: TextDirection.ltr,
                      ),
                      const SizedBox(height: PlanActSpacing.sm),
                      OutlinedButton.icon(
                        onPressed: copied
                            ? null
                            : () async {
                                final consent = _newConsent();
                                try {
                                  await widget.runtime.copyKey(
                                    consent,
                                    setup.keyId,
                                  );
                                  copied = true;
                                  update(() {});
                                } catch (_) {
                                  copied = false;
                                } finally {
                                  consent.retire();
                                }
                              },
                        icon: const Icon(Icons.copy_outlined),
                        // Shared copy-key copy: the same protected action as
                        // the manual recovery-key dialog.
                        label: Text(
                          l.recoveryKeyDialogsConfirmRecoveryKeyLabel,
                        ),
                      ),
                      if (copied) Text(l.cloudForegroundKeyCopied),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(l.commonCancel),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(l.cloudForegroundKeyStored),
                  ),
                ],
              );
            },
          ),
        ),
      );
    } finally {
      await _discardKey();
    }
  }

  String _timestamp(String never, DateTime? utc) {
    if (utc == null) return never;
    final local = utc.toLocal();
    final jalali = JalaliDate.fromDateTime(local);
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${PersianDateFormatter.shortDate(jalali)} — '
        '${PersianNumbers.format(hour)}:${PersianNumbers.format(minute)}';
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
    final surface = _surface;
    _surface = null;
    surface?.close();
    _key.clear();
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = planActL10n(context);
    final connected = widget.runtime.account != null;
    final configuration = widget.runtime.configuration;
    final enabled = configuration.enabled;
    return PopScope(
      canPop: !_pending,
      child: Scaffold(
        appBar: AppBar(title: Text(l.cloudForegroundTitle)),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: PlanActSpacing.contentWidth,
            ),
            child: ListView(
              padding: const EdgeInsets.all(PlanActSpacing.page),
              children: [
                PlanActStateMessage(message: l.cloudForegroundScope),
                const SizedBox(height: PlanActSpacing.lg),
                _CloudSectionCard(
                  icon: connected
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_off_outlined,
                  title: connected
                      ? l.cloudForegroundConnected
                      : l.cloudForegroundDisconnected,
                  child: connected
                      ? null
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            PlanActStateMessage(
                              message: l.cloudForegroundRequiresConnection,
                            ),
                            const SizedBox(height: PlanActSpacing.lg),
                            FilledButton.icon(
                              onPressed: _pending
                                  ? null
                                  : () => _run((consent) async {
                                      final result = await widget.runtime
                                          .connect(consent, _attest);
                                      if (mounted && result) {
                                        setState(
                                          () => _feedback =
                                              l.cloudForegroundConnected,
                                        );
                                      }
                                    }, connecting: true),
                              icon: const Icon(Icons.link_outlined),
                              label: Text(l.cloudForegroundConnect),
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: PlanActSpacing.lg),
                _CloudSectionCard(
                  icon: Icons.schedule_outlined,
                  title: l.cloudForegroundBackupSection,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        enabled
                            ? l.cloudForegroundScheduleEnabled(
                                configuration.schedule == CloudSchedule.daily
                                    ? l.recurrenceDaily
                                    : l.recurrenceWeekly,
                              )
                            : l.cloudForegroundScheduleDisabled,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: PlanActSpacing.sm),
                      Text(
                        l.cloudForegroundLastSuccess(
                          _timestamp(
                            l.cloudForegroundNeverRun,
                            configuration.lastSuccess,
                          ),
                        ),
                      ),
                      Text(
                        l.cloudForegroundLastAttempt(
                          _timestamp(
                            l.cloudForegroundNeverRun,
                            configuration.lastAttempt,
                          ),
                        ),
                      ),
                      const SizedBox(height: PlanActSpacing.lg),
                      Wrap(
                        spacing: PlanActSpacing.sm,
                        runSpacing: PlanActSpacing.sm,
                        children: [
                          if (enabled)
                            OutlinedButton.icon(
                              onPressed: connected && !_pending
                                  ? () => _run(widget.runtime.stop)
                                  : null,
                              icon: const Icon(Icons.stop_circle_outlined),
                              label: Text(l.cloudForegroundStop),
                            )
                          else
                            FilledButton.icon(
                              onPressed: connected && !_pending
                                  ? () => _run(_activate)
                                  : null,
                              icon: const Icon(Icons.play_circle_outline),
                              label: Text(l.cloudForegroundActivate),
                            ),
                          OutlinedButton.icon(
                            onPressed: connected && enabled && !_pending
                                ? () => _run(widget.runtime.runNow)
                                : null,
                            icon: const Icon(Icons.cloud_upload_outlined),
                            label: Text(l.cloudForegroundRunNow),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: PlanActSpacing.lg),
                _CloudSectionCard(
                  icon: Icons.key_outlined,
                  title: l.cloudForegroundKeySection,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      onPressed: connected && !_pending
                          ? () => _run((consent) async {
                              final setup = await widget.runtime.prepareKey(
                                consent,
                              );
                              await _keyDialog(setup);
                            })
                          : null,
                      icon: const Icon(Icons.visibility_outlined),
                      label: Text(l.cloudForegroundShowKey),
                    ),
                  ),
                ),
                const SizedBox(height: PlanActSpacing.lg),
                _CloudSectionCard(
                  icon: Icons.restore_outlined,
                  title: l.cloudForegroundVersionsSection,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l.cloudForegroundUntrustedList),
                      const SizedBox(height: PlanActSpacing.lg),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: OutlinedButton.icon(
                          onPressed: connected && !_pending
                              ? () => _run(_refresh)
                              : null,
                          icon: const Icon(Icons.cloud_download_outlined),
                          label: Text(l.cloudForegroundBrowse),
                        ),
                      ),
                      const SizedBox(height: PlanActSpacing.lg),
                      TextField(
                        controller: _key,
                        enabled: connected && !_pending,
                        obscureText: true,
                        autocorrect: false,
                        enableSuggestions: false,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: l.cloudForegroundRecoveryKey,
                          prefixIcon: const Icon(Icons.password_outlined),
                        ),
                      ),
                      if (_loaded && _objects.isEmpty) ...[
                        const SizedBox(height: PlanActSpacing.lg),
                        PlanActStateMessage(
                          message: l.cloudForegroundEmpty,
                          kind: PlanActMessageKind.empty,
                        ),
                      ],
                      ..._objects.map(
                        (object) => Padding(
                          padding: const EdgeInsets.only(
                            top: PlanActSpacing.lg,
                          ),
                          child: _CloudBackupCandidate(
                            title: l.cloudForegroundCandidate,
                            backupId: object.backupId,
                            collectionLabel: l.cloudForegroundCollection,
                            collectionId: object.collectionId,
                            restoreLabel: l.cloudForegroundRestore,
                            onRestore: connected && !_pending
                                ? () => _run(
                                    (consent) => _restore(object, consent),
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (connected) ...[
                  const SizedBox(height: PlanActSpacing.lg),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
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
                      icon: const Icon(Icons.link_off_outlined),
                      label: Text(l.cloudForegroundDisconnect),
                    ),
                  ),
                ],
                if (_pending) ...[
                  const SizedBox(height: PlanActSpacing.lg),
                  const Center(child: CircularProgressIndicator()),
                ],
                if (_feedback != null) ...[
                  const SizedBox(height: PlanActSpacing.lg),
                  PlanActStateMessage(message: _feedback!, isError: _failed),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CloudSectionCard extends StatelessWidget {
  const _CloudSectionCard({
    required this.icon,
    required this.title,
    this.child,
  });

  final IconData icon;
  final String title;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(PlanActSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: PlanActSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          if (child != null) ...[
            const SizedBox(height: PlanActSpacing.lg),
            child!,
          ],
        ],
      ),
    ),
  );
}

class _CloudBackupCandidate extends StatelessWidget {
  const _CloudBackupCandidate({
    required this.title,
    required this.backupId,
    required this.collectionLabel,
    required this.collectionId,
    required this.restoreLabel,
    required this.onRestore,
  });

  final String title;
  final String backupId;
  final String collectionLabel;
  final String collectionId;
  final String restoreLabel;
  final VoidCallback? onRestore;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: PlanActRadius.input,
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Padding(
      padding: const EdgeInsets.all(PlanActSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: PlanActSpacing.md),
          SelectableText(backupId, textDirection: TextDirection.ltr),
          const SizedBox(height: PlanActSpacing.sm),
          Text(collectionLabel, style: Theme.of(context).textTheme.labelLarge),
          SelectableText(collectionId, textDirection: TextDirection.ltr),
          const SizedBox(height: PlanActSpacing.lg),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: OutlinedButton.icon(
              onPressed: onRestore,
              icon: const Icon(Icons.restore_outlined),
              label: Text(restoreLabel),
            ),
          ),
        ],
      ),
    ),
  );
}
