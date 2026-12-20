import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/settings/presentation/theme_preset_settings.dart';

class ThemePresetPage extends StatelessWidget {
  const ThemePresetPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(planActL10n(context).settingsPaletteTitle)),
    body: ListView(
      padding: const EdgeInsets.all(PlanActSpacing.page),
      children: const [Card(child: ThemePresetSettings())],
    ),
  );
}
