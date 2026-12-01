import 'package:flutter/material.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';

/// Paints a soft accent glow behind the screen and its translucent chrome.
class AmbientCanvas extends StatelessWidget {
  final Widget child;

  const AmbientCanvas({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final palette = isDark ? AppPalette.dark : AppPalette.light;
    if (MediaQuery.highContrastOf(context)) {
      return ColoredBox(color: palette.canvas, child: child);
    }

    final accent = theme.colorScheme.primary;
    return ColoredBox(
      color: palette.canvas,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -1.08),
            radius: 1.15,
            colors: [
              accent.withValues(alpha: isDark ? 0.19 : 0.13),
              accent.withValues(alpha: isDark ? 0.05 : 0.03),
              Colors.transparent,
            ],
          ),
        ),
        child: child,
      ),
    );
  }
}
