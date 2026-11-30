import 'package:planact/core/presentation/planact_sheet_drag_handle.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/presentation/planact_sheet_dismiss_guard.dart';

/// Shared shell for small create/edit forms presented as bottom sheets.
class PlanActFormSheet extends StatelessWidget {
  const PlanActFormSheet({
    super.key,
    required this.title,
    required this.child,
    this.formKey,
    this.onPrimary,
    this.primaryLabel = PersianCopy.commonSave,
    this.secondaryLabel = PersianCopy.commonCancel,
    this.onSecondary,
    this.isLoading = false,
    this.error,
    this.showDragHandle = true,
    this.primaryKey,
  });

  final String title;
  final Widget child;
  final GlobalKey<FormState>? formKey;
  final VoidCallback? onPrimary;
  final String primaryLabel;
  final String secondaryLabel;
  final VoidCallback? onSecondary;
  final bool isLoading;
  final String? error;
  final bool showDragHandle;
  final Key? primaryKey;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return PlanActSheetDismissGuard(
      busy: isLoading,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              PlanActSpacing.lg,
              PlanActSpacing.sm,
              PlanActSpacing.lg,
              bottomInset + PlanActSpacing.lg,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 720),
              child: Form(
                key: formKey,
                child: LayoutBuilder(
                  builder: (context, constraints) => Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (showDragHandle &&
                          constraints.maxHeight >=
                              PlanActSpacing.touchTarget * 4)
                        const PlanActSheetDragHandle(),
                      Flexible(
                        child: SingleChildScrollView(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                title,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              if (error != null) ...[
                                const SizedBox(height: PlanActSpacing.sm),
                                Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    error!,
                                    key: const ValueKey('planact-form-error'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .error,
                                        ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: PlanActSpacing.md),
                              child,
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: PlanActSpacing.md),
                      // Keep actions pinned normally, but scroll them when the
                      // keyboard or large labels leave too little vertical room.
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight:
                              constraints.maxHeight -
                              (constraints.maxHeight / 2).clamp(
                                0.0,
                                kMinInteractiveDimension,
                              ),
                        ),
                        child: SingleChildScrollView(
                          child: OverflowBar(
                            spacing: PlanActSpacing.sm,
                            overflowSpacing: PlanActSpacing.sm,
                            alignment: MainAxisAlignment.end,
                            children: [
                              SizedBox(
                                child: OutlinedButton(
                                  onPressed: isLoading
                                      ? null
                                      : (onSecondary ??
                                            () => Navigator.of(context).pop()),
                                  child: Text(secondaryLabel),
                                ),
                              ),
                              SizedBox(
                                child: FilledButton(
                                  key: primaryKey,
                                  onPressed: isLoading ? null : onPrimary,
                                  child: AnimatedSize(
                                    duration: PlanActMotion.duration(
                                      context,
                                      PlanActMotion.short,
                                    ),
                                    curve: PlanActMotion.curve,
                                    child: isLoading
                                        ? SizedBox(
                                            height: 24,
                                            width: 48,
                                            child: Center(
                                              child: SizedBox(
                                                width: 20,
                                                height: 20,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Theme.of(context)
                                                          .colorScheme
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ),
                                          )
                                        : Text(primaryLabel),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<T?> showPlanActFormSheet<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  GlobalKey<FormState>? formKey,
  VoidCallback? onPrimary,
  String primaryLabel = PersianCopy.commonSave,
  String secondaryLabel = PersianCopy.commonCancel,
  VoidCallback? onSecondary,
  bool isLoading = false,
  String? error,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    builder: (sheetContext) => PlanActFormSheet(
      title: title,
      formKey: formKey,
      onPrimary: onPrimary,
      primaryLabel: primaryLabel,
      secondaryLabel: secondaryLabel,
      onSecondary: onSecondary,
      isLoading: isLoading,
      error: error,
      child: builder(sheetContext),
    ),
  );
}
