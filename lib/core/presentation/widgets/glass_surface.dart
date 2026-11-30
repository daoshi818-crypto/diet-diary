import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/dimens.dart';

/// Blur and translucency presets for [GlassSurface].
enum GlassIntensity {
  /// Top pinned bars: sigma 14, opacity 0.80.
  subtle,

  /// Floating navigation bar, tray footer, quick circular actions: sigma 18,
  /// opacity 0.78.
  regular,

  /// Modal sheets and panels: sigma 24, opacity 0.86.
  sheet,
}

/// Frosted glass container for floating chrome (navigation bars, trays, quick
/// actions, and modal sheets) with accent-tinted translucent fill, top-edge
/// highlight, and automatic solid-surface fallback under high contrast.
class GlassSurface extends StatelessWidget {
  final Widget child;
  final GlassIntensity intensity;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final bool showShadow;
  final bool showTopHighlight;

  const GlassSurface({
    super.key,
    required this.child,
    this.intensity = GlassIntensity.regular,
    this.borderRadius = Dimens.borderRadiusL,
    this.padding,
    this.showShadow = true,
    this.showTopHighlight = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final palette = (isDark ? AppPalette.dark : AppPalette.light).withAccent(
      theme.colorScheme.primary,
    );
    final highContrast = MediaQuery.highContrastOf(context);

    final shadows = showShadow
        ? [
            BoxShadow(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.42)
                  : const Color(0xFF2B2A27).withValues(alpha: 0.11),
              blurRadius: isDark ? 28 : 26,
              offset: Offset(0, isDark ? 12 : 10),
            ),
          ]
        : null;

    final innerChild = Material(
      color: Colors.transparent,
      borderRadius: borderRadius,
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
    );

    if (highContrast) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: borderRadius,
          border: Border.all(color: palette.border, width: Dimens.hairline),
          boxShadow: shadows,
        ),
        child: innerChild,
      );
    }

    final (sigma, opacity) = switch (intensity) {
      GlassIntensity.subtle => (14.0, 0.80),
      GlassIntensity.regular => (18.0, 0.78),
      GlassIntensity.sheet => (24.0, 0.86),
    };

    final surfaceContent = showTopHighlight
        ? CustomPaint(
            foregroundPainter: _GlassTopHighlightPainter(
              color: palette.glassTopHighlight,
              borderRadius: borderRadius,
            ),
            child: innerChild,
          )
        : innerChild;

    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: borderRadius, boxShadow: shadows),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.glassFill(opacity: opacity),
              borderRadius: borderRadius,
              border: Border.all(
                color: palette.glassBorder,
                width: Dimens.hairline,
              ),
            ),
            child: surfaceContent,
          ),
        ),
      ),
    );
  }
}

class _GlassTopHighlightPainter extends CustomPainter {
  final Color color;
  final BorderRadius borderRadius;

  const _GlassTopHighlightPainter({
    required this.color,
    required this.borderRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rrect = borderRadius
        .toRRect(Offset.zero & size)
        .deflate(Dimens.hairline);
    if (rrect.width <= 0 || rrect.height <= 0) return;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = Dimens.hairline
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color, color.withValues(alpha: 0)],
        stops: const [0.0, 0.35],
      ).createShader(Offset.zero & size);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_GlassTopHighlightPainter oldDelegate) =>
      color != oldDelegate.color || borderRadius != oldDelegate.borderRadius;
}
