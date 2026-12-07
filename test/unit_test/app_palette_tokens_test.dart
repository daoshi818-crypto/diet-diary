import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/app_theme.dart';

void main() {
  group('AppPalette Phase 0 tokens', () {
    test(
      'light and dark palettes expose calibrated surfaceSubtle and waterColor',
      () {
        expect(AppPalette.light.surfaceSubtle, const Color(0xFFF3EFE7));
        expect(AppPalette.light.waterColor, const Color(0xFF1466BA));
        expect(AppPalette.light.water, AppPalette.light.waterColor);

        expect(AppPalette.dark.surfaceSubtle, const Color(0xFF2B2925));
        expect(AppPalette.dark.waterColor, const Color(0xFF64B5F6));
        expect(AppPalette.dark.water, AppPalette.dark.waterColor);
      },
    );

    test('withAccent preserves surfaceSubtle and waterColor', () {
      const custom = Color(0xFF1E88E5);
      for (final base in [AppPalette.light, AppPalette.dark]) {
        final updated = base.withAccent(custom);
        expect(updated.accent, custom);
        expect(updated.surfaceSubtle, base.surfaceSubtle);
        expect(updated.waterColor, base.waterColor);
      }
    });

    test('glass tokens and colorScheme surface ladder match spec', () {
      expect(AppPalette.light.glassBorder, const Color(0x18403A2E));
      expect(AppPalette.light.glassTopHighlight, const Color(0xEBFFFFFF));
      expect(AppPalette.dark.glassBorder, const Color(0x22FFFFFF));
      expect(AppPalette.dark.glassTopHighlight, const Color(0x2EFFFFFF));

      for (final palette in [AppPalette.light, AppPalette.dark]) {
        final scheme = palette.colorScheme;
        expect(scheme.surfaceContainerLowest, palette.canvas);
        expect(scheme.surfaceContainerLow, palette.surfaceSubtle);
        expect(scheme.surfaceContainer, palette.surfaceSubtle);
        expect(scheme.surfaceContainerHigh, palette.surfaceMuted);
        expect(scheme.surfaceContainerHighest, palette.surfaceMuted);
      }
    });
  });

  group('appTextTheme and kTabularFigures', () {
    test('kTabularFigures provides tabular figures font feature', () {
      expect(kTabularFigures, const [FontFeature.tabularFigures()]);
    });

    test('body styles set height 1.32 while titles remain unconstrained', () {
      final textTheme = appTextTheme(AppPalette.light);
      expect(textTheme.bodyLarge?.height, 1.32);
      expect(textTheme.bodyMedium?.height, 1.32);
      expect(textTheme.bodySmall?.height, 1.32);
      expect(textTheme.titleLarge?.height, isNull);
      expect(textTheme.titleMedium?.height, isNull);
      expect(textTheme.titleSmall?.height, isNull);
      expect(textTheme.headlineSmall?.height, isNull);
    });
  });
}
