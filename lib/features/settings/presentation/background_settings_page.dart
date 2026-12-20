import 'package:flutter/material.dart';
import 'package:planact/app/app_settings.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/settings/presentation/background_settings_card.dart';

class BackgroundSettingsPage extends StatelessWidget {
  const BackgroundSettingsPage({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final AppBackground value;
  final Future<void> Function(AppBackground background) onChanged;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(planActL10n(context).settingsBackground)),
    body: ListView(
      padding: const EdgeInsets.all(PlanActSpacing.page),
      children: [BackgroundSettingsCard(value: value, onChanged: onChanged)],
    ),
  );
}
