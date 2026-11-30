import 'package:flutter/material.dart';

/// Keeps the sheet's drag surface inside the same admission as Back navigation.
/// Hosts must not place a framework drag handle outside this widget.
class PlanActSheetDismissGuard extends StatelessWidget {
  const PlanActSheetDismissGuard({
    super.key,
    required this.busy,
    required this.child,
  });

  final bool busy;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: NotificationListener<DraggableScrollableNotification>(
      // A nested draggable list must not close its modal during a command.
      onNotification: (_) => busy,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // Modal drag calls Navigator.pop directly, bypassing PopScope. Claim
        // vertical gestures before the host while a command is in flight.
        onVerticalDragStart: busy ? (_) {} : null,
        child: child,
      ),
    ),
  );
}
