import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/dimens.dart';

Widget _wrap(Widget child, {Brightness brightness = Brightness.light}) =>
    MaterialApp(
      theme: brightness == Brightness.dark
          ? ThemeData.dark()
          : ThemeData.light(),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  group('AppCard', () {
    testWidgets(
      'clipping Material spans the whole card, not the padded content box '
      '(regression: padding on the Container shrank the Material while the '
      'clip kept the full corner radius, so the arc curved in over the '
      'content and sliced the first glyph of text in a card corner — the '
      'home macro totals rendered "89/79 g" as "39/79 g")',
      (tester) async {
        const radius = 20.0;
        const padding = EdgeInsets.all(16);

        await tester.pumpWidget(
          _wrap(
            const AppCard(
              borderRadius: radius,
              padding: padding,
              child: SizedBox(width: 100, height: 40),
            ),
          ),
        );

        final cardSize = tester.getSize(find.byType(AppCard));
        final clipMaterial = find.descendant(
          of: find.byType(AppCard),
          matching: find.byWidgetPredicate(
            (w) => w is Material && w.clipBehavior == Clip.antiAlias,
          ),
        );

        expect(clipMaterial, findsOneWidget);
        // The Material fills the card short of its hairline border. If it were
        // inside the padding instead it would measure the content box (100x40)
        // rather than 132x72, and the corner arc would eat into the child.
        expect(
          tester.getSize(clipMaterial),
          Size(
            cardSize.width - 2 * Dimens.hairline,
            cardSize.height - 2 * Dimens.hairline,
          ),
        );
      },
    );

    testWidgets('padding still spaces the child away from the card edge', (
      tester,
    ) async {
      const padding = EdgeInsets.all(16);
      const childKey = Key('app-card-test-child');

      await tester.pumpWidget(
        _wrap(
          const AppCard(
            padding: padding,
            child: SizedBox(key: childKey, width: 100, height: 40),
          ),
        ),
      );

      final card = tester.getRect(find.byType(AppCard));
      final child = tester.getRect(find.byKey(childKey));
      const inset = Dimens.hairline; // the bordered decoration

      expect(child.left - card.left, padding.left + inset);
      expect(child.top - card.top, padding.top + inset);
      expect(card.right - child.right, padding.right + inset);
      expect(card.bottom - child.bottom, padding.bottom + inset);
    });

    testWidgets('elevated variant uses hairline border and soft shadow', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const AppCard(
            variant: AppCardVariant.elevated,
            child: SizedBox(width: 80, height: 40),
          ),
        ),
      );

      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(AppCard),
          matching: find.byType(Container),
        ),
      );
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.color, AppPalette.light.surface);
      expect(
        (decoration.border as Border?)?.top.color,
        AppPalette.light.border,
      );
      expect(decoration.boxShadow, hasLength(1));
      expect(decoration.boxShadow!.single.blurRadius, 14);
      expect(decoration.boxShadow!.single.offset, const Offset(0, 4));
    });

    testWidgets('outlined variant uses hairline border and no shadow', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const AppCard(
            variant: AppCardVariant.outlined,
            child: SizedBox(width: 80, height: 40),
          ),
        ),
      );

      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(AppCard),
          matching: find.byType(Container),
        ),
      );
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.color, AppPalette.light.surface);
      expect(
        (decoration.border as Border?)?.top.color,
        AppPalette.light.border,
      );
      expect(decoration.boxShadow, isNull);
    });

    testWidgets('filled variant uses surfaceSubtle without border or shadow', (
      tester,
    ) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        final expectedPalette = brightness == Brightness.dark
            ? AppPalette.dark
            : AppPalette.light;
        await tester.pumpWidget(
          _wrap(
            const AppCard(
              variant: AppCardVariant.filled,
              child: SizedBox(width: 80, height: 40),
            ),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();

        final container = tester.widget<Container>(
          find.descendant(
            of: find.byType(AppCard),
            matching: find.byType(Container),
          ),
        );
        final decoration = container.decoration! as BoxDecoration;
        expect(decoration.color, expectedPalette.surfaceSubtle);
        expect(decoration.border, isNull);
        expect(decoration.boxShadow, isNull);
      }
    });
  });
}
