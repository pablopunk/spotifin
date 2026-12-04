import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'glass.dart';

abstract final class GlassSheetMetrics {
  static const margin = 8.0;
  static const radius = 32.0;
}

Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  BoxConstraints constraints = const BoxConstraints(maxWidth: 640),
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: constraints,
  backgroundColor: Colors.transparent,
  elevation: 0,
  builder: (context) => SafeArea(
    minimum: const EdgeInsets.all(GlassSheetMetrics.margin),
    child: GlassSurface(
      radius: GlassSheetMetrics.radius,
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: builder(context),
        ),
      ),
    ),
  ),
);

class GlassAlertDialog extends StatelessWidget {
  const GlassAlertDialog({this.title, this.content, this.actions, super.key});

  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) => _GlassDialogFrame(
    child: AlertDialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.zero,
      title: title,
      content: content,
      actions: actions,
    ),
  );
}

class GlassSimpleDialog extends StatelessWidget {
  const GlassSimpleDialog({this.title, this.children, super.key});

  final Widget? title;
  final List<Widget>? children;

  @override
  Widget build(BuildContext context) => _GlassDialogFrame(
    child: SimpleDialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.zero,
      title: title,
      children: children,
    ),
  );
}

class _GlassDialogFrame extends StatelessWidget {
  const _GlassDialogFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
    child: GlassSurface(
      radius: SpotifinRadii.glass,
      child: MediaQuery.removeViewInsets(
        context: context,
        removeBottom: true,
        child: child,
      ),
    ),
  );
}
