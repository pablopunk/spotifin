import 'package:flutter/widgets.dart';

class DestinationNavigatorScope extends InheritedWidget {
  const DestinationNavigatorScope({
    required this.navigatorKey,
    required super.child,
    super.key,
  });

  final GlobalKey<NavigatorState> navigatorKey;

  static NavigatorState? _activeDestinationNavigator(BuildContext context) =>
      context
          .getInheritedWidgetOfExactType<DestinationNavigatorScope>()
          ?.navigatorKey
          .currentState;

  @override
  bool updateShouldNotify(DestinationNavigatorScope oldWidget) =>
      navigatorKey != oldWidget.navigatorKey;
}

NavigatorState subviewNavigatorOf(BuildContext context) =>
    DestinationNavigatorScope._activeDestinationNavigator(context) ??
    Navigator.of(context);
