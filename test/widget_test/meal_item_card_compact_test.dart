import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/app_theme.dart';
import 'package:opennutritracker/core/utils/energy_unit_provider.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_nutriments_entity.dart';
import 'package:opennutritracker/features/add_meal/presentation/add_meal_type.dart';
import 'package:opennutritracker/features/add_meal/presentation/widgets/meal_item_card.dart';
import 'package:opennutritracker/generated/l10n.dart';

void main() {
  testWidgets(
    'compact MealItemCard renders full name, brand, package quantity, energy and weight basis without overflow at 260px and 1.5x scale',
    (tester) async {
      const meal = MealEntity(
        code: 'oat-500g',
        name: '西麦高纤即食燕麦片家庭装（生）',
        brands: 'Seamild 西麦官方旗舰款',
        url: null,
        mealQuantity: '500',
        mealUnit: 'g',
        servingQuantity: 40,
        servingUnit: 'g',
        servingSize: '40 g',
        nutriments: MealNutrimentsEntity(
          energyKcal100: 368,
          carbohydrates100: 61,
          fat100: 7,
          proteins100: 12,
          sugars100: null,
          saturatedFat100: null,
          fiber100: null,
        ),
        source: MealSourceEntity.off,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => EnergyUnitProvider(usesKilojoules: false),
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: const [
              S.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: S.supportedLocales,
            theme: buildAppTheme(AppPalette.light),
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
              child: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 260,
                    child: MealItemCard(
                      day: DateTime(2026, 11, 30),
                      mealEntity: meal,
                      addMealType: AddMealType.breakfastType,
                      usesImperialUnits: false,
                      compact: true,
                      onQuickAdd: () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('西麦高纤即食燕麦片家庭装（生）'), findsOneWidget);
      expect(find.text('Seamild 西麦官方旗舰款'), findsOneWidget);
      expect(find.textContaining('500'), findsOneWidget);
      expect(find.textContaining('368'), findsOneWidget);
      expect(find.textContaining('/ 100'), findsOneWidget);
      final s = S.of(tester.element(find.byType(MealItemCard)));
      expect(find.text(s.foodWeightBasisRaw), findsOneWidget);
      expect(find.bySemanticsIdentifier('meal-item-add'), findsOneWidget);
    },
  );
}
