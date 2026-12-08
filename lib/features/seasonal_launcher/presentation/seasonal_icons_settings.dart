import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/presentation/planact_state_message.dart';
import 'package:planact/features/seasonal_launcher/presentation/seasonal_icons_controller.dart';

class SeasonalIconsSettings extends StatelessWidget {
  const SeasonalIconsSettings({super.key, required this.controller});

  final SeasonalIconsController controller;

  @override
  Widget build(BuildContext context) {
    if (!controller.supported) return const SizedBox.shrink();
    final l10n = planActL10n(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (controller.enabled case final enabled?)
              SwitchListTile(
                key: const ValueKey('seasonal-icons-toggle'),
                secondary: const Icon(Icons.auto_awesome_outlined),
                title: Text(l10n.settingsSeasonalIconsTitle),
                subtitle: Text(l10n.settingsSeasonalIconsDescription),
                value: enabled,
                onChanged: controller.busy ? null : controller.setEnabled,
              )
            else
              ListTile(
                leading: const Icon(Icons.auto_awesome_outlined),
                title: Text(l10n.settingsSeasonalIconsTitle),
                subtitle: Text(l10n.settingsSeasonalIconsDescription),
              ),
            if (controller.busy) const LinearProgressIndicator(),
            if (controller.failure case final failure?)
              Padding(
                padding: const EdgeInsets.all(PlanActSpacing.lg),
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PlanActStateMessage(
                        message: switch (failure) {
                          SeasonalIconsFailure.load =>
                            l10n.settingsSeasonalIconsLoadError,
                          SeasonalIconsFailure.save =>
                            l10n.settingsSeasonalIconsSaveError,
                          SeasonalIconsFailure.apply =>
                            l10n.settingsSeasonalIconsApplyError,
                        },
                        kind: PlanActMessageKind.error,
                      ),
                      TextButton(
                        key: const ValueKey('seasonal-icons-retry'),
                        onPressed: controller.busy ? null : controller.retry,
                        child: Text(l10n.commonRetry),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
