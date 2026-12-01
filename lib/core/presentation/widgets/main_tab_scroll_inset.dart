import 'package:flutter/widgets.dart';

/// Passes the shell's top clearance to each tab's scrollable padding so its
/// content can continue scrolling beneath the app bar.
class MainTabScrollInset extends InheritedWidget {
  final double? top;

  const MainTabScrollInset({
    super.key,
    required this.top,
    required super.child,
  });

  static double topOf(BuildContext context, {double fallback = 0}) =>
      context.dependOnInheritedWidgetOfExactType<MainTabScrollInset>()?.top ??
      fallback;

  @override
  bool updateShouldNotify(MainTabScrollInset oldWidget) => top != oldWidget.top;
}
