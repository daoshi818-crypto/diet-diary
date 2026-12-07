import 'package:flutter/material.dart';
import 'package:opennutritracker/core/styles/dimens.dart';

class SwipeActionItem {
  final String identifier;
  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onTap;

  const SwipeActionItem({
    required this.identifier,
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
  });
}

/// Smooth iOS-style horizontal swipe-to-reveal action row.
///
/// Keeps vertical scrolling undisturbed while revealing trailing action buttons
/// (e.g. Move meal / Delete) on a leftward drag.
class SwipeActionRow extends StatefulWidget {
  final Widget child;
  final List<SwipeActionItem> actions;
  final Color surfaceColor;

  const SwipeActionRow({
    super.key,
    required this.child,
    required this.actions,
    required this.surfaceColor,
  });

  @override
  State<SwipeActionRow> createState() => _SwipeActionRowState();
}

class _SwipeActionRowState extends State<SwipeActionRow> {
  static const double _actionWidth = 68;
  double _offset = 0;

  double get _maxExtent => widget.actions.length * _actionWidth;

  void _close() {
    if (_offset != 0) {
      setState(() => _offset = 0);
    }
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (widget.actions.isEmpty) return;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final delta = rtl ? details.delta.dx : -details.delta.dx;
    setState(() {
      _offset = (_offset + delta).clamp(0.0, _maxExtent);
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    if (widget.actions.isEmpty) return;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final primary = details.primaryVelocity ?? 0;
    final velocity = rtl ? primary : -primary;
    final open =
        velocity > 240 || (_offset >= _maxExtent * 0.45 && velocity >= -240);
    setState(() => _offset = open ? _maxExtent : 0);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.actions.isEmpty) return widget.child;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final duration = disableAnimations
        ? Duration.zero
        : AppMotion.durationShort;
    final dx = rtl ? _offset : -_offset;

    return ClipRect(
      child: Stack(
        children: [
          if (_offset > 0)
            Positioned.fill(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: SizedBox(
                  width: _maxExtent,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final action in widget.actions)
                        Expanded(
                          child: Semantics(
                            identifier: action.identifier,
                            container: true,
                            child: Material(
                              color: action.backgroundColor,
                              child: InkWell(
                                onTap: () {
                                  _close();
                                  action.onTap();
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        action.icon,
                                        size: 20,
                                        color: action.foregroundColor,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        action.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: action.foregroundColor,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragUpdate: _handleDragUpdate,
            onHorizontalDragEnd: _handleDragEnd,
            onTap: _offset > 0 ? _close : null,
            child: AnimatedContainer(
              duration: duration,
              curve: AppMotion.emphasized,
              transform: Matrix4.translationValues(dx, 0, 0),
              color: widget.surfaceColor,
              child: AbsorbPointer(absorbing: _offset > 0, child: widget.child),
            ),
          ),
        ],
      ),
    );
  }
}
