import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'glass.dart';

const _anchorGap = 8.0;
const _screenMargin = 8.0;

/// Opens [builder] on glass right above the widget of [anchorContext], or
/// above [anchorPoint] when given (below either when there is no room above),
/// so the anchor stays visible.
Future<T?> showGlassAnchoredMenu<T>({
  required BuildContext anchorContext,
  required WidgetBuilder builder,
  Offset? anchorPoint,
  BoxConstraints constraints = const BoxConstraints(
    minWidth: 260,
    maxWidth: 320,
  ),
}) {
  final navigator = Navigator.of(anchorContext, rootNavigator: true);
  return navigator.push(
    _GlassAnchoredMenuRoute<T>(
      anchor: anchorPoint == null
          ? _anchorRectIn(anchorContext, navigator)
          : _pointRectIn(anchorPoint, navigator),
      constraints: constraints,
      builder: builder,
      barrierLabel: MaterialLocalizations.of(anchorContext)
          .modalBarrierDismissLabel,
    ),
  );
}

Rect _anchorRectIn(BuildContext anchorContext, NavigatorState navigator) {
  final anchor = anchorContext.findRenderObject()! as RenderBox;
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  final topLeft = anchor.localToGlobal(Offset.zero, ancestor: overlay);
  return topLeft & anchor.size;
}

Rect _pointRectIn(Offset globalPoint, NavigatorState navigator) {
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  return overlay.globalToLocal(globalPoint) & Size.zero;
}

class _GlassAnchoredMenuRoute<T> extends PopupRoute<T> {
  _GlassAnchoredMenuRoute({
    required this.anchor,
    required this.constraints,
    required this.builder,
    required this.barrierLabel,
  });

  final Rect anchor;
  final BoxConstraints constraints;
  final WidgetBuilder builder;

  @override
  final String barrierLabel;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 160);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => CustomSingleChildLayout(
    delegate: _AboveAnchorLayout(anchor, MediaQuery.paddingOf(context)),
    child: ConstrainedBox(
      constraints: constraints,
      child: GlassSurface.overContent(
        radius: SpotifinRadii.panel,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: builder(context),
          ),
        ),
      ),
    ),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOut);
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween(begin: .96, end: 1.0).animate(curved),
        alignment: Alignment.bottomCenter,
        child: child,
      ),
    );
  }
}

class _AboveAnchorLayout extends SingleChildLayoutDelegate {
  _AboveAnchorLayout(this.anchor, this.safeArea);

  final Rect anchor;
  final EdgeInsets safeArea;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.deflate(const EdgeInsets.all(_screenMargin)).loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final left = (anchor.center.dx - childSize.width / 2).clamp(
      _screenMargin,
      size.width - childSize.width - _screenMargin,
    );
    final above = anchor.top - _anchorGap - childSize.height;
    final fitsAbove = above >= safeArea.top + _screenMargin;
    final top = fitsAbove
        ? above
        : (anchor.bottom + _anchorGap).clamp(
            _screenMargin,
            size.height - childSize.height - _screenMargin,
          );
    return Offset(left, top);
  }

  @override
  bool shouldRelayout(_AboveAnchorLayout oldDelegate) =>
      anchor != oldDelegate.anchor || safeArea != oldDelegate.safeArea;
}
