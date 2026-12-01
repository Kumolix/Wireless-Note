import 'package:flutter/material.dart';

import 'constants.dart';

/// Fast fade transition (180 ms, easeOutCubic) used for all screens.
Route<T> wnRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: WnMotion.transition,
      reverseTransitionDuration: WnMotion.transition,
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, animation, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: WnMotion.curve),
        child: child,
      ),
    );

/// Shows a popup menu at a global [position] (right click / long press point).
Future<T?> showMenuAt<T>(
  BuildContext context,
  Offset position,
  List<PopupMenuEntry<T>> items,
) {
  final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
  return showMenu<T>(
    context: context,
    position: RelativeRect.fromRect(
      position & const Size(1, 1),
      Offset.zero & overlay.size,
    ),
    items: items,
  );
}
