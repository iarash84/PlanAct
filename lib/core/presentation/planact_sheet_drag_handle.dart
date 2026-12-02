import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';

/// A non-button drag affordance with a full-width, standard-height drag surface.
/// Keep it inside [PlanActSheetDismissGuard] for command-bearing sheets.
class PlanActSheetDragHandle extends StatelessWidget {
  const PlanActSheetDragHandle({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: PlanActSpacing.touchTarget,
      width: double.infinity,
      child: Center(
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.outlineVariant,
            borderRadius: BorderRadius.circular(99),
          ),
        ),
      ),
    ),
  );
}
