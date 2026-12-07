import 'package:flutter/material.dart';

/// Coordinates drag-to-delete state between [HomePage] and [MainScreen] so
/// the floating bottom navigation bar morphs in place into a red Liquid Glass
/// delete dock instead of occluding the drop target behind it.
class HomeDragDeleteController extends ChangeNotifier {
  Object? _draggedItem;
  Future<void> Function(Object item)? _onAccept;

  bool get isDragging => _draggedItem != null;
  Object? get draggedItem => _draggedItem;

  void startDrag(Object item, Future<void> Function(Object item) onAccept) {
    _draggedItem = item;
    _onAccept = onAccept;
    notifyListeners();
  }

  void endDrag() {
    if (_draggedItem == null && _onAccept == null) return;
    _draggedItem = null;
    _onAccept = null;
    notifyListeners();
  }

  Future<void> acceptDrop(Object item) async {
    final handler = _onAccept;
    endDrag();
    if (handler != null) {
      await handler(item);
    }
  }
}

class HomeDragDeleteHost extends InheritedNotifier<HomeDragDeleteController> {
  const HomeDragDeleteHost({
    super.key,
    required HomeDragDeleteController controller,
    required super.child,
  }) : super(notifier: controller);

  static HomeDragDeleteController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<HomeDragDeleteHost>()
      ?.notifier;
}
