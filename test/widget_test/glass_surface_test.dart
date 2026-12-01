import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/presentation/widgets/ambient_canvas.dart';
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
    themeAnimationDuration: Duration.zero,
    theme: ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: palette.colorScheme,
    ),
    home: MediaQuery(
      data: MediaQueryData(highContrast: highContrast),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  testWidgets(
    'AmbientCanvas shows the accent glow unless high contrast is on',
    (tester) async {
      const accent = Color(0xFF1E88E5);
      for (final palette in [AppPalette.light, AppPalette.dark]) {
        for (final highContrast in [false, true]) {
          await tester.pumpWidget(
            _buildTestApp(
              brightness: palette.brightness,
              accent: accent,
              highContrast: highContrast,
              child: const AmbientCanvas(
                child: SizedBox(width: 120, height: 48),
              ),
            ),
          );

          final canvas = find.byType(AmbientCanvas);
          final decorated = find.descendant(
            of: canvas,
            matching: find.byType(DecoratedBox),
          );
          final solid = tester.widget<ColoredBox>(
            find.descendant(of: canvas, matching: find.byType(ColoredBox)),
          );
          expect(solid.color, palette.canvas);
          if (highContrast) {
            expect(decorated, findsNothing);
          } else {
            final decoration =
                tester.widget<DecoratedBox>(decorated).decoration
                    as BoxDecoration;
            final glow = decoration.gradient! as RadialGradient;
            final isDark = palette.brightness == Brightness.dark;
            expect(glow.center, const Alignment(0, -1.08));
            expect(glow.radius, 1.15);
            expect(glow.colors, [
              accent.withValues(alpha: isDark ? 0.19 : 0.13),
              accent.withValues(alpha: isDark ? 0.05 : 0.03),
              Colors.transparent,
            ]);
          }
        }
      }
    },
  );

  group('GlassSurface', () {
    testWidgets(
      'uses the requested blur and gradient per intensity and brightness',
      (tester) async {
        const cases = [
          (GlassIntensity.subtle, 16.0, (0.58, 0.72), (0.56, 0.70)),
          (GlassIntensity.regular, 22.0, (0.60, 0.76), (0.56, 0.74)),
          (GlassIntensity.sheet, 28.0, (0.78, 0.90), (0.74, 0.88)),
        ];

        for (final (intensity, expectedSigma, light, dark) in cases) {
          for (final brightness in Brightness.values) {
            await tester.pumpWidget(
              _buildTestApp(
                brightness: brightness,
                child: GlassSurface(
                  intensity: intensity,
                  child: const SizedBox(width: 120, height: 48),
                ),
              ),
            );

            final filterFinder = find.byType(BackdropFilter);
            expect(filterFinder, findsOneWidget);
            final backdrop = tester.widget<BackdropFilter>(filterFinder);
            expect(
              backdrop.filter,
              ImageFilter.blur(
                sigmaX: expectedSigma,
                sigmaY: expectedSigma,
                tileMode: TileMode.clamp,
              ),
            );
            final gradient = _glassGradient(tester);
            final expected = brightness == Brightness.dark ? dark : light;
            expect(gradient.begin, Alignment.topCenter);
            expect(gradient.end, Alignment.bottomCenter);
            expect(gradient.colors.map((color) => color.a), [
              expected.$1,
              expected.$2,
            ]);
          }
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
          expect(decoration.gradient, isNull);
          expect((decoration.border as Border?)?.top.width, 1);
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

      final tint = AppPalette.light
          .withAccent(customAccent)
          .glassFill(opacity: 1);
      expect(_glassGradient(tester).colors, [
        Color.lerp(tint, Colors.white, 0.36)!.withValues(alpha: 0.60),
        tint.withValues(alpha: 0.76),
      ]);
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

LinearGradient _glassGradient(WidgetTester tester) {
  final innerBox = tester.widget<DecoratedBox>(
    find.descendant(
      of: find.byType(BackdropFilter),
      matching: find.byType(DecoratedBox),
    ),
  );
  final decoration = innerBox.decoration as BoxDecoration;
  expect(decoration.color, isNull);
  expect(decoration.gradient, isA<LinearGradient>());
  return decoration.gradient! as LinearGradient;
}
