import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/presentation/widgets/glass_surface.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';

Widget _buildTestApp({
  required Widget child,
  Brightness brightness = Brightness.light,
  Color? accent,
  bool highContrast = false,
}) {
  final palette =
      (brightness == Brightness.dark ? AppPalette.dark : AppPalette.light)
          .withAccent(
            accent ??
                (brightness == Brightness.dark
                    ? AppPalette.dark.accent
                    : AppPalette.light.accent),
          );
  return MaterialApp(
    theme: ThemeData(useMaterial3: true, colorScheme: palette.colorScheme),
    home: MediaQuery(
      data: MediaQueryData(highContrast: highContrast),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  group('GlassSurface', () {
    testWidgets(
      'renders BackdropFilter with expected blur sigma per intensity',
      (tester) async {
        final cases = <(GlassIntensity, double)>[
          (GlassIntensity.subtle, 14.0),
          (GlassIntensity.regular, 18.0),
          (GlassIntensity.sheet, 24.0),
        ];

        for (final (intensity, expectedSigma) in cases) {
          await tester.pumpWidget(
            _buildTestApp(
              child: GlassSurface(
                intensity: intensity,
                child: const SizedBox(
                  width: 120,
                  height: 48,
                  child: Text('Glass'),
                ),
              ),
            ),
          );

          final filterFinder = find.byType(BackdropFilter);
          expect(filterFinder, findsOneWidget);
          final backdrop = tester.widget<BackdropFilter>(filterFinder);
          expect(
            backdrop.filter,
            ImageFilter.blur(sigmaX: expectedSigma, sigmaY: expectedSigma),
          );
        }
      },
    );

    testWidgets(
      'falls back to solid surface without BackdropFilter in high contrast',
      (tester) async {
        for (final brightness in [Brightness.light, Brightness.dark]) {
          final expectedPalette = brightness == Brightness.dark
              ? AppPalette.dark
              : AppPalette.light;
          await tester.pumpWidget(
            _buildTestApp(
              brightness: brightness,
              highContrast: true,
              child: const GlassSurface(
                child: SizedBox(
                  width: 120,
                  height: 48,
                  child: Text('High contrast'),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(BackdropFilter), findsNothing);
          final box = tester.widget<DecoratedBox>(
            find
                .descendant(
                  of: find.byType(GlassSurface),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          );
          final decoration = box.decoration as BoxDecoration;
          expect(decoration.color, expectedPalette.surface);
          expect(
            (decoration.border as Border?)?.top.color,
            expectedPalette.border,
          );
        }
      },
    );

    testWidgets('tints translucent fill from Theme colorScheme.primary', (
      tester,
    ) async {
      const customAccent = Color(0xFF1E88E5);
      await tester.pumpWidget(
        _buildTestApp(
          brightness: Brightness.light,
          accent: customAccent,
          child: const GlassSurface(
            intensity: GlassIntensity.regular,
            child: SizedBox(width: 120, height: 48),
          ),
        ),
      );

      final expectedFill = AppPalette.light
          .withAccent(customAccent)
          .glassFill(opacity: 0.78);
      final innerBox = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(BackdropFilter),
          matching: find.byType(DecoratedBox),
        ),
      );
      final decoration = innerBox.decoration as BoxDecoration;
      expect(decoration.color, expectedFill);
    });

    testWidgets('applies padding and delivers taps to InkWell inside', (
      tester,
    ) async {
      var tapped = false;
      const padding = EdgeInsets.symmetric(horizontal: 16, vertical: 10);
      const childKey = Key('glass-inner-child');

      await tester.pumpWidget(
        _buildTestApp(
          child: GlassSurface(
            padding: padding,
            child: InkWell(
              onTap: () => tapped = true,
              child: const SizedBox(key: childKey, width: 80, height: 32),
            ),
          ),
        ),
      );

      final surfaceRect = tester.getRect(find.byType(GlassSurface));
      final childRect = tester.getRect(find.byKey(childKey));
      expect(childRect.left - surfaceRect.left, padding.left);
      expect(childRect.top - surfaceRect.top, padding.top);
      expect(surfaceRect.right - childRect.right, padding.right);
      expect(surfaceRect.bottom - childRect.bottom, padding.bottom);

      await tester.tap(find.byType(InkWell));
      await tester.pump();
      expect(tapped, isTrue);
    });
  });
}
