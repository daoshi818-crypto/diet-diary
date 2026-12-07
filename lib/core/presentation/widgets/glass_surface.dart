import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/dimens.dart';

/// Blur and translucency presets for [GlassSurface].
enum GlassIntensity {
  /// Top pinned bars.
  subtle,

  /// Floating navigation bars, trays, and quick actions.
  regular,

  /// Modal sheets and panels.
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
  final bool showBorder;

  const GlassSurface({
    super.key,
    required this.child,
    this.intensity = GlassIntensity.regular,
    this.borderRadius = Dimens.borderRadiusL,
    this.padding,
    this.showShadow = true,
    this.showTopHighlight = true,
    this.showBorder = true,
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

    final (sigma, topAlpha, bottomAlpha) = switch (intensity) {
      GlassIntensity.subtle => isDark ? (16.0, 0.56, 0.70) : (16.0, 0.58, 0.72),
      GlassIntensity.regular =>
        isDark ? (22.0, 0.56, 0.74) : (22.0, 0.60, 0.76),
      GlassIntensity.sheet => isDark ? (28.0, 0.74, 0.88) : (28.0, 0.78, 0.90),
    };
    final tint = palette.glassFill(opacity: 1);
    final topTint = Color.lerp(tint, Colors.white, isDark ? 0.09 : 0.36)!;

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
          filter: ImageFilter.blur(
            sigmaX: sigma,
            sigmaY: sigma,
            tileMode: TileMode.clamp,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  topTint.withValues(alpha: topAlpha),
                  tint.withValues(alpha: bottomAlpha),
                ],
              ),
              borderRadius: borderRadius,
              border: showBorder
                  ? Border.all(
                      color: palette.glassBorder,
                      width: Dimens.hairline,
                    )
                  : null,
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
    const strokeWidth = 1.25;
    final rrect = borderRadius
        .toRRect(Offset.zero & size)
        .deflate(strokeWidth / 2);
    if (rrect.width <= 0 || rrect.height <= 0) return;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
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
