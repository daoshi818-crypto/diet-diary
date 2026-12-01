import 'package:opennutritracker/features/add_meal/domain/entity/meal_portion_entity.dart';
import 'package:opennutritracker/features/add_meal/presentation/log_tray.dart';
import 'package:opennutritracker/features/meal_detail/presentation/widgets/meal_detail_macro_nutrients.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/presentation/widgets/add_item_bottom_sheet.dart';
import 'package:opennutritracker/core/presentation/widgets/food_quantity_dialog.dart';
import 'package:opennutritracker/core/presentation/widgets/intake_details_dialog.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/app_theme.dart';
import 'package:opennutritracker/core/utils/energy_unit_provider.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_nutriments_entity.dart';
import 'package:opennutritracker/generated/l10n.dart';

final _meal = MealEntity(
  code: 'layout-food',
  name: '测试食物',
  url: null,
  mealQuantity: '100',
  mealUnit: 'g',
  servingQuantity: 30,
  servingUnit: 'g',
  servingSize: '30 g',
  nutriments: const MealNutrimentsEntity(
    energyKcal100: 200,
    carbohydrates100: 20,
    fat100: 10,
    proteins100: 5,
    sugars100: null,
    saturatedFat100: null,
    fiber100: null,
  ),
  source: MealSourceEntity.custom,
);

void main() {
  testWidgets('hub shows six entrances with an independent close control', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: const [
          S.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: S.supportedLocales,
        theme: buildAppTheme(AppPalette.dark),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => AddItemBottomSheet(day: DateTime(2026, 11, 20)),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    Finder id(String value) => find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.identifier == value,
    );
    for (final value in [
      'logging-record-meal',
      'logging-record-water',
      'logging-food-library',
      'logging-ai-photo',
      'logging-ai-describe',
      'logging-nutrition-label',
      'logging-hub-close',
    ]) {
      expect(id(value).hitTestable(), findsOneWidget);
    }
    expect(
      tester.getRect(id('logging-record-water')).top,
      tester.getRect(id('logging-record-meal')).top,
    );
    expect(
      tester.getRect(id('logging-ai-photo')).top,
      tester.getRect(id('logging-ai-describe')).top,
    );
    expect(
      tester.getSize(find.byType(AddItemBottomSheet)).height,
      lessThanOrEqualTo(640),
    );
    final card = find.byKey(const ValueKey('logging-hub-panel'));
    final close = id('logging-hub-close');
    expect(
      tester.getRect(close).top,
      greaterThanOrEqualTo(tester.getRect(card).top),
    );
    expect(tester.getSize(close), const Size(48, 48));
    expect(tester.takeException(), isNull);
  });

  testWidgets('quantity switches units and scales a selected egg portion', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => EnergyUnitProvider(),
        child: MaterialApp(
          localizationsDelegates: const [S.delegate],
          supportedLocales: S.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  final item = await showFoodQuantitySheet(
                    context: context,
                    meal: _meal.withPortions(const [
                      MealPortionEntity(
                        label: 'Small egg',
                        gramWeight: 42,
                        localized: true,
                      ),
                      MealPortionEntity(
                        label: 'Medium egg',
                        gramWeight: 50,
                        localized: true,
                      ),
                      MealPortionEntity(
                        label: 'Large egg',
                        gramWeight: 60,
                        localized: true,
                      ),
                    ]),
                    day: DateTime(2026, 11, 21),
                    type: IntakeTypeEntity.lunch,
                    usesImperialUnits: false,
                  );
                  if (context.mounted && item != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('weight=${item.amount}')),
                    );
                  }
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final field = find.byType(TextFormField);
    expect(tester.widget<TextFormField>(field).controller!.text, '100');
    Finder unit(String value) => find.descendant(
      of: find.bySemanticsIdentifier('meal-detail-unit'),
      matching: find.text(value),
    );
    bool isUnitSelected(String value) {
      final semantics = tester.widget<Semantics>(
        find
            .ancestor(
              of: unit(value),
              matching: find.byWidgetPredicate(
                (w) => w is Semantics && w.properties.selected != null,
              ),
            )
            .first,
      );
      return semantics.properties.selected == true;
    }

    expect(isUnitSelected('Weight'), isTrue);
    expect(find.bySemanticsIdentifier('meal-detail-preset-50'), findsOneWidget);
    expect(
      find.bySemanticsIdentifier('meal-detail-preset-100'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsIdentifier('meal-detail-preset-200'),
      findsOneWidget,
    );
    expect(find.bySemanticsIdentifier('meal-detail-preset-30'), findsNothing);
    expect(find.textContaining('Equivalent to'), findsNothing);
    await tester.tap(unit('Volume'));
    await tester.pumpAndSettle();
    expect(isUnitSelected('Volume'), isTrue);
    expect(find.textContaining('Equivalent to'), findsNothing);
    await tester.tap(unit('Portion'));
    await tester.pumpAndSettle();
    expect(isUnitSelected('Portion'), isTrue);
    expect(find.textContaining('Equivalent to'), findsOneWidget);
    final specification = find.bySemanticsIdentifier('meal-detail-portion');
    await tester.ensureVisible(specification);
    await tester.tap(specification);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Large egg').last);
    await tester.pumpAndSettle();
    final quantity = find.descendant(
      of: find.bySemanticsIdentifier('meal-detail-quantity'),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(quantity, '2');
    await tester.pumpAndSettle();
    expect(find.text('240 kcal'), findsOneWidget);
    final macros = tester.widgetList<MealDetailMacroNutrients>(
      find.byType(MealDetailMacroNutrients),
    );
    expect(macros.map((macro) => macro.value), [24, 12, 6]);
    final confirm = find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.identifier == 'meal-detail-add',
    );
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.text('weight=120.0'), findsOneWidget);
  });

  testWidgets(
    'quick sheet with detailLogTray shows full-details button and hides equivalent pill in gram mode',
    (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => EnergyUnitProvider(),
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: const [
              S.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            supportedLocales: S.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showFoodQuantitySheet(
                    context: context,
                    meal: _meal,
                    day: DateTime(2026, 11, 21),
                    type: IntakeTypeEntity.lunch,
                    usesImperialUnits: false,
                    detailLogTray: LogTray(
                      defaultIntakeType: IntakeTypeEntity.lunch,
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsIdentifier('food-quantity-full-details'),
        findsOneWidget,
      );
      expect(find.textContaining('折合'), findsNothing);
      expect(
        find.bySemanticsIdentifier('meal-detail-preset-50'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsIdentifier('meal-detail-preset-100'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsIdentifier('meal-detail-preset-200'),
        findsOneWidget,
      );
    },
  );

  for (final size in [const Size(375, 667), const Size(812, 375)]) {
    for (final dark in [false, true]) {
      for (final surface in ['hub', 'details', 'quantity']) {
        testWidgets('$surface fits $size, dark=$dark, large text', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetViewInsets);
          await tester.pumpWidget(
            ChangeNotifierProvider(
              create: (_) => EnergyUnitProvider(),
              child: MaterialApp(
                locale: const Locale('zh'),
                localizationsDelegates: const [
                  S.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                ],
                supportedLocales: S.supportedLocales,
                theme: buildAppTheme(dark ? AppPalette.dark : AppPalette.light),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(2),
                    disableAnimations: true,
                  ),
                  child: child!,
                ),
                home: Scaffold(
                  body: Builder(
                    builder: (context) => TextButton(
                      onPressed: () {
                        final day = DateTime(2026, 11, 20);
                        if (surface == 'hub') {
                          showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) => AddItemBottomSheet(day: day),
                          );
                        } else if (surface == 'quantity') {
                          showFoodQuantitySheet(
                            context: context,
                            meal: _meal,
                            day: day,
                            type: IntakeTypeEntity.lunch,
                            usesImperialUnits: false,
                          );
                        } else {
                          showDialog<void>(
                            context: context,
                            builder: (_) => surface == 'details'
                                ? IntakeDetailsDialog(
                                    intake: IntakeEntity(
                                      id: 'intake',
                                      unit: 'g',
                                      amount: 150,
                                      type: IntakeTypeEntity.lunch,
                                      meal: _meal,
                                      dateTime: day,
                                    ),
                                    usesImperialUnits: false,
                                    onEditAmount: () {},
                                  )
                                : FoodQuantityDialog(
                                    meal: _meal,
                                    day: day,
                                    type: IntakeTypeEntity.lunch,
                                    usesImperialUnits: false,
                                  ),
                          );
                        }
                      },
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          if (surface == 'details') {
            // The dialog must show this intake's 150g, not per-100g values.
            expect(find.text('300 卡路里'), findsOneWidget);
            expect(find.text('30.0 g'), findsOneWidget);
            expect(find.text('15.0 g'), findsOneWidget);
            expect(find.text('7.5 g'), findsOneWidget);
          }
          if (surface == 'quantity') {
            final keyboard = size.height > 400 ? 260.0 : 140.0;
            tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
            await tester.pumpAndSettle();
            await tester.ensureVisible(
              find.bySemanticsIdentifier('meal-detail-add'),
            );
            await tester.pumpAndSettle();
            expect(
              tester
                  .getRect(find.bySemanticsIdentifier('meal-detail-add'))
                  .bottom,
              lessThanOrEqualTo(size.height - keyboard),
            );
            expect(tester.takeException(), isNull);
          }
          final close = find.byTooltip('关闭');
          await tester.ensureVisible(close);
          await tester.tap(close);
          await tester.pumpAndSettle();
          expect(close, findsNothing);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
